-- ============================================================================
-- Migration 202612310001: User Profile Images (Avatars)
-- Campus Safety & Incident Reporting System (UTS Campus)
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. Add nullable avatar_url column to public.profiles
--    Existing `profiles_update_self` RLS + `trg_profiles_before_update_fn`
--    already allow authenticated users to update their own `avatar_url` while
--    keeping `role`, `department`, `email`, and `requested_department` locked.
-- ----------------------------------------------------------------------------
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS avatar_url TEXT;

ALTER TABLE public.profiles
  DROP CONSTRAINT IF EXISTS chk_profiles_avatar_url_length;

ALTER TABLE public.profiles
  ADD CONSTRAINT chk_profiles_avatar_url_length CHECK (
    avatar_url IS NULL OR char_length(trim(avatar_url)) BETWEEN 1 AND 500
  );

-- ----------------------------------------------------------------------------
-- 2. Storage Bucket (`profile-avatars`) & Owner-Scoped Object Policies
--    Path convention: {auth.uid()}/avatar_{timestamp}.{ext}
--    Public read so avatars render directly across chat, leaderboards & portals;
--    writes/updates/deletes strictly scoped to each user's own folder (plus
--    Super Admin cleanup).
-- ----------------------------------------------------------------------------
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'profile-avatars',
  'profile-avatars',
  true,
  5242880,
  ARRAY['image/jpeg', 'image/png', 'image/webp']
)
ON CONFLICT (id) DO UPDATE
SET
  public = EXCLUDED.public,
  file_size_limit = EXCLUDED.file_size_limit,
  allowed_mime_types = EXCLUDED.allowed_mime_types;

DROP POLICY IF EXISTS profile_avatars_public_read ON storage.objects;
CREATE POLICY profile_avatars_public_read ON storage.objects
  FOR SELECT TO public
  USING (bucket_id = 'profile-avatars');

DROP POLICY IF EXISTS profile_avatars_insert_own ON storage.objects;
CREATE POLICY profile_avatars_insert_own ON storage.objects
  FOR INSERT TO authenticated
  WITH CHECK (
    bucket_id = 'profile-avatars'
    AND (storage.foldername(name))[1] = auth.uid()::text
  );

DROP POLICY IF EXISTS profile_avatars_update_own ON storage.objects;
CREATE POLICY profile_avatars_update_own ON storage.objects
  FOR UPDATE TO authenticated
  USING (
    bucket_id = 'profile-avatars'
    AND (storage.foldername(name))[1] = auth.uid()::text
  )
  WITH CHECK (
    bucket_id = 'profile-avatars'
    AND (storage.foldername(name))[1] = auth.uid()::text
  );

DROP POLICY IF EXISTS profile_avatars_delete_own_or_super_admin ON storage.objects;
CREATE POLICY profile_avatars_delete_own_or_super_admin ON storage.objects
  FOR DELETE TO authenticated
  USING (
    bucket_id = 'profile-avatars'
    AND (
      (storage.foldername(name))[1] = auth.uid()::text
      OR public.current_user_role() = 'super_admin'
    )
  );

-- ----------------------------------------------------------------------------
-- 3. Include avatar_url in Leaderboard RPCs (non-breaking additive column)
--    Preserves regular admin + super_admin visibility on Admin rankings.
-- ----------------------------------------------------------------------------
DROP FUNCTION IF EXISTS public.get_leaderboard(TEXT, TEXT, INTEGER);
CREATE FUNCTION public.get_leaderboard(
  p_role TEXT DEFAULT 'user',
  p_period TEXT DEFAULT 'monthly',
  p_limit INTEGER DEFAULT 20
)
RETURNS TABLE (
  profile_id UUID,
  rank BIGINT,
  public_alias TEXT,
  department TEXT,
  avatar_url TEXT,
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
      p.avatar_url,
      SUM(ce.points)::BIGINT AS points,
      COUNT(ce.id)::BIGINT AS verified_contributions
    FROM public.contribution_events ce
    JOIN public.profiles p ON p.id = ce.profile_id
    WHERE p.role = p_role
      AND (v_period_start IS NULL OR ce.created_at >= v_period_start)
    GROUP BY p.id, p.public_alias, p.department, p.avatar_url
  )
  SELECT
    s.profile_id,
    DENSE_RANK() OVER (ORDER BY s.points DESC, s.verified_contributions DESC, s.public_alias ASC) AS rank,
    s.public_alias,
    s.department,
    s.avatar_url,
    s.points,
    s.verified_contributions
  FROM scored s
  ORDER BY rank ASC, s.public_alias ASC
  LIMIT v_safe_limit;
END;
$$;

DROP FUNCTION IF EXISTS public.get_my_rank(TEXT);
CREATE FUNCTION public.get_my_rank(
  p_period TEXT DEFAULT 'monthly'
)
RETURNS TABLE (
  profile_id UUID,
  rank BIGINT,
  public_alias TEXT,
  department TEXT,
  avatar_url TEXT,
  points BIGINT,
  verified_contributions BIGINT
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_my_role TEXT;
  v_period_start TIMESTAMPTZ := NULL;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required.';
  END IF;

  IF p_period NOT IN ('monthly', 'all_time') THEN
    RAISE EXCEPTION 'Invalid leaderboard period: %', p_period;
  END IF;

  IF p_period = 'monthly' THEN
    v_period_start := date_trunc('month', now());
  END IF;

  SELECT role INTO v_my_role FROM public.profiles WHERE id = auth.uid();

  RETURN QUERY
  WITH scored AS (
    SELECT
      p.id AS profile_id,
      p.public_alias,
      p.department,
      p.avatar_url,
      SUM(ce.points)::BIGINT AS points,
      COUNT(ce.id)::BIGINT AS verified_contributions
    FROM public.contribution_events ce
    JOIN public.profiles p ON p.id = ce.profile_id
    WHERE p.role = COALESCE(v_my_role, 'user')
      AND (v_period_start IS NULL OR ce.created_at >= v_period_start)
    GROUP BY p.id, p.public_alias, p.department, p.avatar_url
  ),
  ranked AS (
    SELECT
      s.profile_id,
      DENSE_RANK() OVER (ORDER BY s.points DESC, s.verified_contributions DESC, s.public_alias ASC) AS rank,
      s.public_alias,
      s.department,
      s.avatar_url,
      s.points,
      s.verified_contributions
    FROM scored s
  )
  SELECT
    r.profile_id,
    r.rank,
    r.public_alias,
    r.department,
    r.avatar_url,
    r.points,
    r.verified_contributions
  FROM ranked r
  WHERE r.profile_id = auth.uid();
END;
$$;

GRANT EXECUTE ON FUNCTION public.get_leaderboard(TEXT, TEXT, INTEGER) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_my_rank(TEXT) TO authenticated;
