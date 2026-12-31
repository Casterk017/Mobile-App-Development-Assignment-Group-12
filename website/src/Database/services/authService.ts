import type { AuthChangeEvent, Session } from '@supabase/supabase-js';
import { getSupabaseClient } from '../client';
import { DatabaseException, throwMappedDatabaseError } from '../errors';
import type { AdminDepartment, Profile, UserRole } from '../types';

const PROFILE_AVATARS_BUCKET = 'profile-avatars';
const MAX_AVATAR_BYTES = 5 * 1024 * 1024;
const ALLOWED_AVATAR_MIME_TYPES = new Set(['image/jpeg', 'image/png', 'image/webp']);

function mapProfile(row: Record<string, unknown>): Profile {
  return {
    id: String(row.id),
    email: String(row.email),
    displayName: String(row.display_name),
    publicAlias: String(row.public_alias),
    role: row.role as UserRole,
    department: (row.department as AdminDepartment | null) ?? null,
    requestedDepartment: row.requested_department ? String(row.requested_department) : null,
    avatarUrl: row.avatar_url ? String(row.avatar_url) : null,
    createdAt: String(row.created_at),
    updatedAt: String(row.updated_at),
  };
}

/**
 * Signs in an administrator (`admin` or `super_admin`) to the Web Admin Portal.
 * Regular mobile students (`role = 'user'`) are immediately signed out and rejected.
 */
export async function signInAdmin(email: string, password: string): Promise<Profile> {
  try {
    const supabase = getSupabaseClient();
    const { data, error } = await supabase.auth.signInWithPassword({
      email: email.trim().toLowerCase(),
      password,
    });
    if (error || !data.user) {
      throw error ?? new DatabaseException('auth_error', 'Sign-in failed.');
    }

    const profile = await getCurrentProfile();
    if (!profile) {
      await supabase.auth.signOut();
      throw new DatabaseException('profile_not_found', 'Account profile not found.');
    }

    if (profile.role !== 'admin' && profile.role !== 'super_admin') {
      await supabase.auth.signOut();
      throw new DatabaseException(
        'forbidden_portal_access',
        'Student accounts cannot access the Admin Web Portal.',
      );
    }

    return profile;
  } catch (err) {
    throwMappedDatabaseError(err, 'signin_failed');
  }
}

export async function signOut(): Promise<void> {
  try {
    const { error } = await getSupabaseClient().auth.signOut();
    if (error) throw error;
  } catch (err) {
    throwMappedDatabaseError(err, 'signout_failed');
  }
}

export async function getCurrentProfile(): Promise<Profile | null> {
  try {
    const supabase = getSupabaseClient();
    const {
      data: { user },
      error: authError,
    } = await supabase.auth.getUser();
    if (authError || !user) return null;

    const { data, error } = await supabase
      .from('profiles')
      .select('*')
      .eq('id', user.id)
      .maybeSingle();

    if (error) throw error;
    return data ? mapProfile(data as Record<string, unknown>) : null;
  } catch (err) {
    throwMappedDatabaseError(err, 'fetch_profile_failed');
  }
}

/**
 * Forces a Supabase Auth session refresh so updated `app_metadata` claims
 * (such as a newly assigned admin department) take effect immediately in RLS,
 * then returns the latest profile.
 */
export async function refreshSessionAndProfile(): Promise<Profile | null> {
  try {
    const supabase = getSupabaseClient();
    await supabase.auth.refreshSession().catch(() => undefined);
    return await getCurrentProfile();
  } catch (err) {
    throwMappedDatabaseError(err, 'refresh_profile_failed');
  }
}

export async function requestPasswordReset(
  email: string,
  redirectTo?: string,
): Promise<void> {
  try {
    const { error } = await getSupabaseClient().auth.resetPasswordForEmail(
      email.trim().toLowerCase(),
      redirectTo ? { redirectTo } : undefined,
    );
    if (error) throw error;
  } catch (err) {
    throwMappedDatabaseError(err, 'password_reset_failed');
  }
}

export function onAuthStateChange(
  callback: (event: AuthChangeEvent, session: Session | null) => void,
): () => void {
  const {
    data: { subscription },
  } = getSupabaseClient().auth.onAuthStateChange(callback);
  return () => subscription.unsubscribe();
}

export interface UpdateMyProfileInput {
  displayName?: string;
  publicAlias?: string;
  avatarUrl?: string | null;
}

/**
 * Updates the signed-in user's own `displayName`, `publicAlias`, and/or `avatarUrl`.
 */
export async function updateMyProfile(input: UpdateMyProfileInput): Promise<Profile> {
  try {
    const supabase = getSupabaseClient();
    const {
      data: { user },
      error: authError,
    } = await supabase.auth.getUser();
    if (authError || !user) {
      throw new DatabaseException('unauthenticated', 'You must be signed in to update your profile.');
    }

    const patch: Record<string, string | null> = {};
    if (input.displayName !== undefined) {
      const trimmed = input.displayName.trim();
      if (!trimmed || trimmed.length > 60) {
        throw new DatabaseException(
          'invalid_display_name',
          'Display name must be between 1 and 60 characters.',
        );
      }
      patch.display_name = trimmed;
    }
    if (input.publicAlias !== undefined) {
      const trimmed = input.publicAlias.trim();
      if (!trimmed || trimmed.length > 60) {
        throw new DatabaseException(
          'invalid_public_alias',
          'Public alias must be between 1 and 60 characters.',
        );
      }
      patch.public_alias = trimmed;
    }
    if (input.avatarUrl !== undefined) {
      if (input.avatarUrl === null || input.avatarUrl.trim() === '') {
        patch.avatar_url = null;
      } else {
        const trimmed = input.avatarUrl.trim();
        if (trimmed.length > 500) {
          throw new DatabaseException(
            'invalid_avatar_url',
            'Avatar URL must be 500 characters or fewer.',
          );
        }
        patch.avatar_url = trimmed;
      }
    }

    if (Object.keys(patch).length === 0) {
      const current = await getCurrentProfile();
      if (!current) {
        throw new DatabaseException('profile_not_found', 'Account profile not found.');
      }
      return current;
    }

    const { data, error } = await supabase
      .from('profiles')
      .update(patch)
      .eq('id', user.id)
      .select('*')
      .single();

    if (error) throw error;
    return mapProfile(data as Record<string, unknown>);
  } catch (err) {
    throwMappedDatabaseError(err, 'update_profile_failed');
  }
}

async function cleanupUserAvatarFiles(userId: string, keepObjectName?: string): Promise<void> {
  try {
    const supabase = getSupabaseClient();
    const { data: files } = await supabase.storage.from(PROFILE_AVATARS_BUCKET).list(userId);
    const toRemove = (files ?? [])
      .map((f) => f.name)
      .filter((name) => Boolean(name) && name !== keepObjectName)
      .map((name) => `${userId}/${name}`);
    if (toRemove.length > 0) {
      await supabase.storage.from(PROFILE_AVATARS_BUCKET).remove(toRemove);
    }
  } catch {
    // Best-effort storage cleanup; never fail a completed profile update.
  }
}

/**
 * Uploads a profile avatar to `profile-avatars/{userId}/avatar_{ts}.{ext}`,
 * updates `profiles.avatar_url`, and removes older avatar files for this user.
 */
export async function uploadMyAvatar(file: File): Promise<Profile> {
  try {
    const supabase = getSupabaseClient();
    const {
      data: { user },
      error: authError,
    } = await supabase.auth.getUser();
    if (authError || !user) {
      throw new DatabaseException('unauthenticated', 'You must be signed in to upload a profile image.');
    }

    const mime = (file.type || '').trim().toLowerCase();
    if (file.size <= 0) {
      throw new DatabaseException('invalid_avatar_file', 'Profile image cannot be empty.');
    }
    if (file.size > MAX_AVATAR_BYTES) {
      throw new DatabaseException('avatar_too_large', 'Profile image must be 5 MB or smaller.');
    }
    if (!ALLOWED_AVATAR_MIME_TYPES.has(mime)) {
      throw new DatabaseException(
        'unsupported_avatar_type',
        'Profile image must be a JPEG, PNG, or WebP file.',
      );
    }

    const ext = mime === 'image/png' ? 'png' : mime === 'image/webp' ? 'webp' : 'jpg';
    const objectName = `avatar_${Date.now()}.${ext}`;
    const storagePath = `${user.id}/${objectName}`;

    const { error: uploadError } = await supabase.storage
      .from(PROFILE_AVATARS_BUCKET)
      .upload(storagePath, file, { contentType: mime, upsert: false });

    if (uploadError) throw uploadError;

    const { data: urlData } = supabase.storage
      .from(PROFILE_AVATARS_BUCKET)
      .getPublicUrl(storagePath);

    const { data: updated, error: updateError } = await supabase
      .from('profiles')
      .update({ avatar_url: urlData.publicUrl })
      .eq('id', user.id)
      .select('*')
      .single();

    if (updateError) {
      await supabase.storage.from(PROFILE_AVATARS_BUCKET).remove([storagePath]).catch(() => undefined);
      throw updateError;
    }

    await cleanupUserAvatarFiles(user.id, objectName);
    return mapProfile(updated as Record<string, unknown>);
  } catch (err) {
    throwMappedDatabaseError(err, 'upload_avatar_failed');
  }
}

/**
 * Clears `profiles.avatar_url` and removes uploaded avatar files for the signed-in user.
 */
export async function removeMyAvatar(): Promise<Profile> {
  try {
    const supabase = getSupabaseClient();
    const {
      data: { user },
      error: authError,
    } = await supabase.auth.getUser();
    if (authError || !user) {
      throw new DatabaseException('unauthenticated', 'You must be signed in to remove your profile image.');
    }

    const { data, error } = await supabase
      .from('profiles')
      .update({ avatar_url: null })
      .eq('id', user.id)
      .select('*')
      .single();

    if (error) throw error;
    await cleanupUserAvatarFiles(user.id);
    return mapProfile(data as Record<string, unknown>);
  } catch (err) {
    throwMappedDatabaseError(err, 'remove_avatar_failed');
  }
}

/**
 * Changes the signed-in user's password via Supabase Auth.
 */
export async function changeMyPassword(newPassword: string): Promise<void> {
  try {
    if (!newPassword || newPassword.length < 6) {
      throw new DatabaseException(
        'invalid_password',
        'Password must be at least 6 characters long.',
      );
    }
    const { error } = await getSupabaseClient().auth.updateUser({
      password: newPassword,
    });
    if (error) throw error;
  } catch (err) {
    throwMappedDatabaseError(err, 'change_password_failed');
  }
}

/**
 * Fetches profiles by a list of UUIDs (scoped by RLS).
 */
export async function getProfilesByIds(ids: string[]): Promise<Profile[]> {
  try {
    const uniqueIds = [...new Set(ids.map((id) => id.trim()).filter(Boolean))];
    if (uniqueIds.length === 0) return [];

    const { data, error } = await getSupabaseClient()
      .from('profiles')
      .select('*')
      .in('id', uniqueIds);

    if (error) throw error;
    return (data ?? []).map((row) => mapProfile(row as Record<string, unknown>));
  } catch (err) {
    throwMappedDatabaseError(err, 'fetch_profiles_failed');
  }
}

/**
 * Lists all staff profiles (`admin` and `super_admin`) for staff directory & direct chat.
 */
export async function listStaffProfiles(): Promise<Profile[]> {
  try {
    const { data, error } = await getSupabaseClient()
      .from('profiles')
      .select('*')
      .in('role', ['admin', 'super_admin'])
      .order('display_name', { ascending: true });

    if (error) throw error;
    return (data ?? []).map((row) => mapProfile(row as Record<string, unknown>));
  } catch (err) {
    throwMappedDatabaseError(err, 'fetch_staff_failed');
  }
}

/**
 * Lists student profiles (`role = 'user'`) so staff can start a student support chat.
 * Uses `list_students_for_chat` RPC when deployed, falling back to RLS-scoped `profiles`.
 */
export async function listStudentProfiles(): Promise<Profile[]> {
  try {
    const supabase = getSupabaseClient();
    const rpcRes = await supabase.rpc('list_students_for_chat');
    if (!rpcRes.error) {
      return ((rpcRes.data ?? []) as Record<string, unknown>[]).map(mapProfile);
    }

    const { data, error } = await supabase
      .from('profiles')
      .select('*')
      .eq('role', 'user')
      .order('display_name', { ascending: true });

    if (error) throw error;
    return (data ?? []).map((row) => mapProfile(row as Record<string, unknown>));
  } catch (err) {
    throwMappedDatabaseError(err, 'fetch_students_failed');
  }
}
