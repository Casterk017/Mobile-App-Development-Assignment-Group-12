import { getSupabaseClient } from '../client';
import { DatabaseException, throwMappedDatabaseError } from '../errors';
import type { AdminDepartment, Profile, UserRole } from '../types';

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

async function parseEdgeError(error: unknown, fallbackMessage: string): Promise<DatabaseException> {
  if (error instanceof DatabaseException) return error;

  if (typeof error === 'object' && error !== null && 'context' in error) {
    const ctx = (error as { context?: unknown }).context;
    if (ctx && typeof (ctx as Response).json === 'function') {
      try {
        const body = (await (ctx as Response).clone().json()) as Record<string, unknown>;
        if (body && typeof body === 'object') {
          const code = typeof body.error === 'string' ? body.error : 'edge_function_error';
          const message = typeof body.message === 'string' ? body.message : fallbackMessage;
          return new DatabaseException(code, message, body);
        }
      } catch {
        // Ignore non-JSON error responses and fall back to error.message
      }
    }
  }

  const msg =
    typeof error === 'object' && error !== null && 'message' in error
      ? String((error as { message?: unknown }).message ?? fallbackMessage)
      : fallbackMessage;
  return new DatabaseException('edge_function_error', msg, error);
}

async function invokeFunction<T>(
  functionName: string,
  body: Record<string, unknown>,
  fallbackMessage: string,
): Promise<T> {
  const { data, error } = await getSupabaseClient().functions.invoke(functionName, {
    body,
  });

  if (error) {
    throw await parseEdgeError(error, fallbackMessage);
  }
  if (data && typeof data === 'object' && 'error' in data) {
    const rec = data as Record<string, unknown>;
    throw new DatabaseException(
      String(rec.error),
      String(rec.message ?? fallbackMessage),
      data,
    );
  }
  return data as T;
}

export interface CreateAdminAccountInput {
  email: string;
  password: string;
  displayName: string;
  publicAlias?: string;
  department?: AdminDepartment | null;
}

export interface RegisterAdminAccountInput {
  email: string;
  password: string;
  displayName: string;
  publicAlias?: string;
  requestedDepartment?: string;
}

export interface ProfileChangeEvent {
  eventType: 'INSERT' | 'UPDATE' | 'DELETE';
  profile: Profile | null;
  oldId: string | null;
}

/**
 * Super Admin: Lists all student, admin, and super_admin accounts via `admin-accounts` Edge Function.
 */
export async function listAllAccounts(): Promise<Profile[]> {
  try {
    const res = await invokeFunction<{ accounts: Record<string, unknown>[] }>(
      'admin-accounts',
      { action: 'list_accounts' },
      'Failed to load accounts.',
    );
    return (res.accounts ?? []).map(mapProfile);
  } catch (err) {
    throwMappedDatabaseError(err, 'list_accounts_failed');
  }
}

/**
 * Super Admin: Creates a new regular department admin account.
 */
export async function createAdminAccount(
  input: CreateAdminAccountInput,
): Promise<Profile> {
  try {
    const res = await invokeFunction<{ account: Record<string, unknown> }>(
      'admin-accounts',
      {
        action: 'create_admin',
        email: input.email.trim().toLowerCase(),
        password: input.password,
        displayName: input.displayName.trim(),
        publicAlias: (input.publicAlias ?? input.displayName).trim(),
        department: input.department ?? null,
      },
      'Failed to create admin account.',
    );
    return mapProfile(res.account);
  } catch (err) {
    throwMappedDatabaseError(err, 'create_admin_failed');
  }
}

/**
 * Super Admin: Assigns, reassigns, or unassigns (`null`) a department on a regular `role = 'admin'` account.
 * Roles themselves are permanently fixed and cannot be promoted or demoted.
 */
export async function assignAdminDepartment(
  userId: string,
  department: AdminDepartment | null,
): Promise<Profile> {
  try {
    const res = await invokeFunction<{ account: Record<string, unknown> }>(
      'admin-accounts',
      {
        action: 'assign_department',
        userId,
        department,
      },
      'Failed to assign department.',
    );
    return mapProfile(res.account);
  } catch (err) {
    throwMappedDatabaseError(err, 'assign_department_failed');
  }
}

/**
 * Public Admin Self-Registration on `/login` (calls the `register-admin` Edge Function).
 * Always creates `role = 'admin'` with `department = null` (pending Super Admin assignment).
 */
export async function registerAdminAccount(
  input: RegisterAdminAccountInput,
): Promise<Profile> {
  try {
    const res = await invokeFunction<{ account: Record<string, unknown> }>(
      'register-admin',
      {
        email: input.email.trim().toLowerCase(),
        password: input.password,
        displayName: input.displayName.trim(),
        publicAlias: (input.publicAlias ?? input.displayName).trim(),
        ...(input.requestedDepartment ? { requestedDepartment: input.requestedDepartment } : {}),
      },
      'Admin sign-up failed.',
    );
    return mapProfile(res.account);
  } catch (err) {
    throwMappedDatabaseError(err, 'register_admin_failed');
  }
}

/**
 * Super Admin: Hard-deletes a user or admin account via `auth.admin.deleteUser` (server-side).
 * Historical reports & chat messages remain intact via `ON DELETE SET NULL`.
 */
export async function deleteAccount(userId: string): Promise<string> {
  try {
    const res = await invokeFunction<{ deletedUserId: string }>(
      'admin-accounts',
      {
        action: 'delete_account',
        userId,
      },
      'Failed to delete account.',
    );
    return res.deletedUserId;
  } catch (err) {
    throwMappedDatabaseError(err, 'delete_account_failed');
  }
}

/**
 * Super Admin: Sends a privacy-preserving password recovery email without ever viewing or exposing passwords.
 */
export async function sendAccountRecoveryEmail(
  email: string,
  redirectTo?: string,
): Promise<string> {
  try {
    const res = await invokeFunction<{ sentTo: string }>(
      'admin-accounts',
      {
        action: 'send_recovery_email',
        email: email.trim().toLowerCase(),
        ...(redirectTo ? { redirectTo } : {}),
      },
      'Failed to send recovery email.',
    );
    return res.sentTo;
  } catch (err) {
    throwMappedDatabaseError(err, 'send_recovery_email_failed');
  }
}

/**
 * Super Admin: Subscribes to live profile changes (e.g., new unassigned admin registrations).
 */
export function subscribeToProfiles(
  onChange: (event: ProfileChangeEvent) => void,
): () => void {
  const supabase = getSupabaseClient();
  const channel = supabase
    .channel(`profiles-feed-${Date.now()}`)
    .on(
      'postgres_changes',
      { event: '*', schema: 'public', table: 'profiles' },
      (payload) => {
        const eventType = payload.eventType as 'INSERT' | 'UPDATE' | 'DELETE';
        const rawNew = payload.new as Record<string, unknown> | undefined;
        const rawOld = payload.old as Record<string, unknown> | undefined;
        const hasNew = rawNew && Object.keys(rawNew).length > 0 && typeof rawNew.id === 'string';
        onChange({
          eventType,
          profile: hasNew ? mapProfile(rawNew) : null,
          oldId: rawOld && typeof rawOld.id === 'string' ? rawOld.id : null,
        });
      },
    )
    .subscribe();

  return () => {
    void supabase.removeChannel(channel);
  };
}
