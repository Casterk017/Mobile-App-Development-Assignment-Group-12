-- ============================================================================
-- Migration 202612300001: Dynamic Departments, Admin Pending Approval Sign-Up,
--                         Safe Category/Department Delete & Admin Ranking Fix
-- Campus Safety & Incident Reporting System (UTS Campus)
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. Dynamic Departments Table (replaces hardcoded 4-department CHECK lists)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.departments (
  department_key TEXT PRIMARY KEY CHECK (department_key ~ '^[a-z0-9_]+$'),
  display_label TEXT NOT NULL CHECK (char_length(trim(display_label)) BETWEEN 1 AND 60),
  is_active BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

INSERT INTO public.departments (department_key, display_label, is_active)
VALUES
  ('facilities', 'Facilities', true),
  ('cleaner', 'Cleaner', true),
  ('parking', 'Parking', true),
  ('security', 'Security', true)
ON CONFLICT (department_key) DO NOTHING;

ALTER TABLE public.departments ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS departments_select_authenticated ON public.departments;
CREATE POLICY departments_select_authenticated ON public.departments
  FOR SELECT TO authenticated
  USING (is_active = true OR public.current_user_role() = 'super_admin');

-- Allow anon (unauthenticated /login Admin Sign-Up form) to read active department list
DROP POLICY IF EXISTS departments_select_anon_active ON public.departments;
CREATE POLICY departments_select_anon_active ON public.departments
  FOR SELECT TO anon
  USING (is_active = true);

DROP POLICY IF EXISTS departments_insert_super_admin ON public.departments;
CREATE POLICY departments_insert_super_admin ON public.departments
  FOR INSERT TO authenticated
  WITH CHECK (public.current_user_role() = 'super_admin');

DROP POLICY IF EXISTS departments_update_super_admin ON public.departments;
CREATE POLICY departments_update_super_admin ON public.departments
  FOR UPDATE TO authenticated
  USING (public.current_user_role() = 'super_admin')
  WITH CHECK (public.current_user_role() = 'super_admin');

DROP POLICY IF EXISTS departments_delete_super_admin ON public.departments;
CREATE POLICY departments_delete_super_admin ON public.departments
  FOR DELETE TO authenticated
  USING (public.current_user_role() = 'super_admin');

-- Allow Super Admin to safely delete unused report categories
-- (reports.category_key ON DELETE RESTRICT protects categories with existing reports)
DROP POLICY IF EXISTS category_map_delete_super_admin ON public.category_department_map;
CREATE POLICY category_map_delete_super_admin ON public.category_department_map
  FOR DELETE TO authenticated
  USING (public.current_user_role() = 'super_admin');

-- ----------------------------------------------------------------------------
-- 2. Replace hardcoded department CHECK constraints with Foreign Keys
--    and relax profiles to allow pending admins (role = 'admin', department NULL)
-- ----------------------------------------------------------------------------
DO $$
DECLARE
  r RECORD;
BEGIN
  -- Drop any existing CHECK constraints referencing the hardcoded department list
  FOR r IN
    SELECT conrelid::regclass AS tbl, conname
      FROM pg_constraint
     WHERE contype = 'c'
       AND conrelid IN (
         'public.profiles'::regclass,
         'public.category_department_map'::regclass,
         'public.chat_channels'::regclass
       )
       AND pg_get_constraintdef(oid) ILIKE '%facilities%'
       AND pg_get_constraintdef(oid) ILIKE '%cleaner%'
  LOOP
    EXECUTE format('ALTER TABLE %s DROP CONSTRAINT IF EXISTS %I', r.tbl, r.conname);
  END LOOP;
END;
$$;

ALTER TABLE public.profiles
  DROP CONSTRAINT IF EXISTS chk_profiles_role_department;

-- 'user' and 'super_admin' must have department IS NULL;
-- 'admin' may have department IS NULL (pending Super Admin assignment) or an assigned FK.
ALTER TABLE public.profiles
  ADD CONSTRAINT chk_profiles_role_department CHECK (
    (role = 'admin')
    OR (role IN ('user', 'super_admin') AND department IS NULL)
  );

-- Optional requested_department hint filled during Admin Sign-Up on /login
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS requested_department TEXT;

-- Add Foreign Keys to public.departments (ON UPDATE CASCADE, ON DELETE RESTRICT)
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint WHERE conname = 'fk_profiles_department'
  ) THEN
    ALTER TABLE public.profiles
      ADD CONSTRAINT fk_profiles_department
      FOREIGN KEY (department) REFERENCES public.departments(department_key)
      ON UPDATE CASCADE ON DELETE RESTRICT;
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint WHERE conname = 'fk_category_map_department'
  ) THEN
    ALTER TABLE public.category_department_map
      ADD CONSTRAINT fk_category_map_department
      FOREIGN KEY (department) REFERENCES public.departments(department_key)
      ON UPDATE CASCADE ON DELETE RESTRICT;
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint WHERE conname = 'fk_chat_channels_department'
  ) THEN
    ALTER TABLE public.chat_channels
      ADD CONSTRAINT fk_chat_channels_department
      FOREIGN KEY (department) REFERENCES public.departments(department_key)
      ON UPDATE CASCADE ON DELETE RESTRICT;
  END IF;
END;
$$;

-- ----------------------------------------------------------------------------
-- 3. Update triggers: dynamic departments + strictly immutable roles
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_role TEXT := 'user';
  v_department TEXT := NULL;
  v_requested_dept TEXT := NULL;
  v_display_name TEXT;
  v_public_alias TEXT;
BEGIN
  IF NEW.raw_app_meta_data ? 'role'
     AND (NEW.raw_app_meta_data->>'role') IN ('user', 'admin', 'super_admin') THEN
    v_role := NEW.raw_app_meta_data->>'role';
  END IF;

  IF v_role = 'admin' THEN
    v_department := NULLIF(trim(COALESCE(NEW.raw_app_meta_data->>'department', '')), '');
    IF v_department IS NOT NULL AND NOT EXISTS (
      SELECT 1 FROM public.departments d WHERE d.department_key = v_department
    ) THEN
      RAISE EXCEPTION 'Invalid department: %', v_department;
    END IF;
    v_requested_dept := NULLIF(trim(COALESCE(NEW.raw_user_meta_data->>'requested_department', '')), '');
  ELSE
    v_department := NULL;
    v_requested_dept := NULL;
  END IF;

  v_display_name := COALESCE(
    NULLIF(trim(NEW.raw_user_meta_data->>'display_name'), ''),
    split_part(COALESCE(NEW.email, 'Campus User'), '@', 1)
  );
  v_public_alias := COALESCE(
    NULLIF(trim(NEW.raw_user_meta_data->>'public_alias'), ''),
    v_display_name
  );

  INSERT INTO public.profiles (id, email, display_name, public_alias, role, department, requested_department)
  VALUES (
    NEW.id,
    COALESCE(NEW.email, NEW.id::text || '@unknown.local'),
    left(v_display_name, 60),
    left(v_public_alias, 60),
    v_role,
    v_department,
    v_requested_dept
  )
  ON CONFLICT (id) DO NOTHING;

  RETURN NEW;
END;
$$;

-- Roles are strictly fixed (user, admin, and super_admin never mix / no promotion or demotion).
CREATE OR REPLACE FUNCTION public.trg_profiles_before_update_fn()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_caller_role TEXT;
BEGIN
  NEW.updated_at := now();

  IF NEW.role IS DISTINCT FROM OLD.role THEN
    RAISE EXCEPTION 'Account role is fixed and cannot be changed.';
  END IF;

  IF auth.role() = 'service_role' THEN
    RETURN NEW;
  END IF;

  SELECT role INTO v_caller_role FROM public.profiles WHERE id = auth.uid();

  IF COALESCE(v_caller_role, 'user') <> 'super_admin' THEN
    IF NEW.department IS DISTINCT FROM OLD.department
       OR NEW.email IS DISTINCT FROM OLD.email
       OR NEW.requested_department IS DISTINCT FROM OLD.requested_department THEN
      RAISE EXCEPTION 'Insufficient privileges to modify department or email.';
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

-- ----------------------------------------------------------------------------
-- 4. Update chat & leaderboard RPCs for dynamic departments + admin rankings
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.get_or_create_department_chat(
  p_department TEXT
)
RETURNS public.chat_channels
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_caller RECORD;
  v_dept RECORD;
  v_channel public.chat_channels;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required.';
  END IF;

  SELECT id, role, public_alias INTO v_caller FROM public.profiles WHERE id = auth.uid();
  IF NOT FOUND OR v_caller.role <> 'user' THEN
    RAISE EXCEPTION 'Only students can open a department support chat.';
  END IF;

  SELECT department_key, display_label, is_active
    INTO v_dept
    FROM public.departments
   WHERE department_key = p_department
     AND is_active = true;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Invalid or inactive department: %.', p_department;
  END IF;

  SELECT *
    INTO v_channel
    FROM public.chat_channels
   WHERE type = 'user_admin'
     AND student_id = auth.uid()
     AND department = p_department;

  IF FOUND THEN
    RETURN v_channel;
  END IF;

  INSERT INTO public.chat_channels (type, name, department, student_id)
  VALUES ('user_admin', v_dept.display_label || ' Support · ' || v_caller.public_alias, p_department, auth.uid())
  ON CONFLICT (student_id, department) WHERE (type = 'user_admin' AND student_id IS NOT NULL)
  DO UPDATE SET name = EXCLUDED.name
  RETURNING * INTO v_channel;

  RETURN v_channel;
END;
$$;

CREATE OR REPLACE FUNCTION public.get_or_create_student_chat(
  p_student_id UUID,
  p_department TEXT
)
RETURNS public.chat_channels
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_caller RECORD;
  v_student RECORD;
  v_dept RECORD;
  v_channel public.chat_channels;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required.';
  END IF;

  SELECT id, role, department INTO v_caller
    FROM public.profiles
   WHERE id = auth.uid();

  IF NOT FOUND OR v_caller.role NOT IN ('admin', 'super_admin') THEN
    RAISE EXCEPTION 'Only campus staff can start a student support chat.';
  END IF;

  SELECT department_key, display_label, is_active
    INTO v_dept
    FROM public.departments
   WHERE department_key = p_department;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Invalid department: %.', p_department;
  END IF;

  IF v_caller.role = 'admin' AND v_caller.department IS DISTINCT FROM p_department THEN
    RAISE EXCEPTION 'Admins can only start student chats for their own department (%).', v_caller.department;
  END IF;

  SELECT id, role, public_alias INTO v_student
    FROM public.profiles
   WHERE id = p_student_id;

  IF NOT FOUND OR v_student.role <> 'user' THEN
    RAISE EXCEPTION 'Target student account not found.';
  END IF;

  SELECT *
    INTO v_channel
    FROM public.chat_channels
   WHERE type = 'user_admin'
     AND student_id = p_student_id
     AND department = p_department;

  IF FOUND THEN
    RETURN v_channel;
  END IF;

  INSERT INTO public.chat_channels (type, name, department, student_id)
  VALUES ('user_admin', v_dept.display_label || ' Support · ' || v_student.public_alias, p_department, p_student_id)
  ON CONFLICT (student_id, department) WHERE (type = 'user_admin' AND student_id IS NOT NULL)
  DO UPDATE SET name = EXCLUDED.name
  RETURNING * INTO v_channel;

  RETURN v_channel;
END;
$$;

-- Allow BOTH regular department admins and Super Admin to view Admin rankings
-- (students remain blocked from viewing admin rankings).
CREATE OR REPLACE FUNCTION public.get_leaderboard(
  p_role TEXT DEFAULT 'user',
  p_period TEXT DEFAULT 'monthly',
  p_limit INTEGER DEFAULT 20
)
RETURNS TABLE (
  profile_id UUID,
  rank BIGINT,
  public_alias TEXT,
  department TEXT,
  points BIGINT,
  verified_contributions BIGINT
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_caller_role TEXT;
  v_period_start TIMESTAMPTZ := NULL;
  v_safe_limit INTEGER := GREATEST(1, LEAST(COALESCE(p_limit, 20), 100));
BEGIN
  SELECT role INTO v_caller_role FROM public.profiles WHERE id = auth.uid();

  IF p_role NOT IN ('user', 'admin') THEN
    RAISE EXCEPTION 'Invalid leaderboard role: %', p_role;
  END IF;

  IF p_role = 'admin' AND COALESCE(v_caller_role, 'user') NOT IN ('admin', 'super_admin') THEN
    RAISE EXCEPTION 'Only campus staff can view admin rankings.';
  END IF;

  IF p_period NOT IN ('monthly', 'all_time') THEN
    RAISE EXCEPTION 'Invalid leaderboard period: %', p_period;
  END IF;

  IF p_period = 'monthly' THEN
    v_period_start := date_trunc('month', now());
  END IF;

  RETURN QUERY
  WITH scored AS (
    SELECT
      p.id AS profile_id,
      p.public_alias,
      p.department,
      SUM(ce.points)::BIGINT AS points,
      COUNT(ce.id)::BIGINT AS verified_contributions
    FROM public.contribution_events ce
    JOIN public.profiles p ON p.id = ce.profile_id
    WHERE p.role = p_role
      AND (v_period_start IS NULL OR ce.created_at >= v_period_start)
    GROUP BY p.id, p.public_alias, p.department
  )
  SELECT
    s.profile_id,
    DENSE_RANK() OVER (ORDER BY s.points DESC, s.verified_contributions DESC, s.public_alias ASC) AS rank,
    s.public_alias,
    s.department,
    s.points,
    s.verified_contributions
  FROM scored s
  ORDER BY rank ASC, s.public_alias ASC
  LIMIT v_safe_limit;
END;
$$;

-- ----------------------------------------------------------------------------
-- 5. Enable Realtime on public.profiles for instant Super Admin pending alerts
-- ----------------------------------------------------------------------------
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_publication WHERE pubname = 'supabase_realtime') THEN
    BEGIN
      ALTER PUBLICATION supabase_realtime ADD TABLE public.profiles;
    EXCEPTION WHEN duplicate_object THEN NULL;
    END;
  END IF;
END;
$$;
