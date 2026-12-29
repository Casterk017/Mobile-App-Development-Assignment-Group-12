-- ============================================================================
-- Migration 202612110001: Staff Student Directory & Start Student Chat RPCs
-- Campus Safety & Incident Reporting System (UTS Campus)
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. List students for staff chat picker (admin & super_admin only)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.list_students_for_chat()
RETURNS SETOF public.profiles
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_caller_role TEXT;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required.';
  END IF;

  SELECT role INTO v_caller_role FROM public.profiles WHERE id = auth.uid();

  IF COALESCE(v_caller_role, 'user') NOT IN ('admin', 'super_admin') THEN
    RAISE EXCEPTION 'Only campus staff can list students for chat.';
  END IF;

  RETURN QUERY
  SELECT p.*
    FROM public.profiles p
   WHERE p.role = 'user'
   ORDER BY p.display_name ASC, p.public_alias ASC;
END;
$$;

-- ----------------------------------------------------------------------------
-- 2. Staff (admin / super_admin): Open or create a user_admin department chat
--    with a specific student.
--    - Regular admin: p_department MUST match their own assigned department.
--    - Super admin: may open a thread under any of the 4 fixed departments.
-- ----------------------------------------------------------------------------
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
  v_channel public.chat_channels;
  v_label TEXT;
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

  IF p_department NOT IN ('facilities', 'cleaner', 'parking', 'security') THEN
    RAISE EXCEPTION 'Invalid department: %. Must be facilities, cleaner, parking, or security.', p_department;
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

  v_label := CASE p_department
    WHEN 'facilities' THEN 'Facilities Support'
    WHEN 'cleaner' THEN 'Cleaner Support'
    WHEN 'parking' THEN 'Parking Support'
    WHEN 'security' THEN 'Security Support'
  END;

  INSERT INTO public.chat_channels (type, name, department, student_id)
  VALUES ('user_admin', v_label || ' · ' || v_student.public_alias, p_department, p_student_id)
  ON CONFLICT (student_id, department) WHERE (type = 'user_admin' AND student_id IS NOT NULL)
  DO UPDATE SET name = EXCLUDED.name
  RETURNING * INTO v_channel;

  RETURN v_channel;
END;
$$;

GRANT EXECUTE ON FUNCTION public.list_students_for_chat() TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_or_create_student_chat(UUID, TEXT) TO authenticated;
