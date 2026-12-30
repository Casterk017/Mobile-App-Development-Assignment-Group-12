import { getSupabaseClient } from '../client';
import { DatabaseException, throwMappedDatabaseError } from '../errors';
import type { DepartmentRecord } from '../types';

function mapDepartment(row: Record<string, unknown>): DepartmentRecord {
  return {
    departmentKey: String(row.department_key),
    displayLabel: String(row.display_label),
    isActive: Boolean(row.is_active),
    createdAt: String(row.created_at),
  };
}

/**
 * Loads all admin departments (including inactive rows for Super Admin configuration).
 */
export async function getAllDepartments(): Promise<DepartmentRecord[]> {
  try {
    const { data, error } = await getSupabaseClient()
      .from('departments')
      .select('*')
      .order('display_label', { ascending: true });

    if (error) throw error;
    return (data ?? []).map((row) => mapDepartment(row as Record<string, unknown>));
  } catch (err) {
    throwMappedDatabaseError(err, 'fetch_departments_failed');
  }
}

/**
 * Loads only active admin departments (used by Admin Sign Up, assignment dropdowns, and mobile chat).
 */
export async function getActiveDepartments(): Promise<DepartmentRecord[]> {
  try {
    const { data, error } = await getSupabaseClient()
      .from('departments')
      .select('*')
      .eq('is_active', true)
      .order('display_label', { ascending: true });

    if (error) throw error;
    return (data ?? []).map((row) => mapDepartment(row as Record<string, unknown>));
  } catch (err) {
    throwMappedDatabaseError(err, 'fetch_active_departments_failed');
  }
}

/**
 * Super Admin: Creates a new dynamic admin department.
 */
export async function createDepartment(
  departmentKey: string,
  displayLabel: string,
): Promise<DepartmentRecord> {
  try {
    const normalizedKey = departmentKey.trim().toLowerCase().replace(/\s+/g, '_');
    const trimmedLabel = displayLabel.trim();

    if (!/^[a-z0-9_]+$/.test(normalizedKey)) {
      throw new DatabaseException(
        'invalid_department_key',
        'Department key must contain only lowercase letters, numbers, and underscores.',
      );
    }
    if (!trimmedLabel || trimmedLabel.length > 60) {
      throw new DatabaseException(
        'invalid_display_label',
        'Department name must be between 1 and 60 characters.',
      );
    }

    const { data, error } = await getSupabaseClient()
      .from('departments')
      .insert({
        department_key: normalizedKey,
        display_label: trimmedLabel,
        is_active: true,
      })
      .select()
      .single();

    if (error) {
      if ((error as { code?: string }).code === '23505') {
        throw new DatabaseException(
          'duplicate_department',
          `Department "${normalizedKey}" already exists.`,
          error,
        );
      }
      throw error;
    }
    return mapDepartment(data as Record<string, unknown>);
  } catch (err) {
    throwMappedDatabaseError(err, 'create_department_failed');
  }
}

export interface UpdateDepartmentInput {
  displayLabel?: string;
  isActive?: boolean;
}

/**
 * Super Admin: Renames or activates/deactivates a department.
 */
export async function updateDepartment(
  departmentKey: string,
  patch: UpdateDepartmentInput,
): Promise<DepartmentRecord> {
  try {
    const payload: Record<string, unknown> = {};
    if (patch.displayLabel !== undefined) {
      const trimmed = patch.displayLabel.trim();
      if (!trimmed || trimmed.length > 60) {
        throw new DatabaseException(
          'invalid_display_label',
          'Department name must be between 1 and 60 characters.',
        );
      }
      payload.display_label = trimmed;
    }
    if (patch.isActive !== undefined) {
      payload.is_active = patch.isActive;
    }

    const { data, error } = await getSupabaseClient()
      .from('departments')
      .update(payload)
      .eq('department_key', departmentKey.trim())
      .select()
      .single();

    if (error) throw error;
    return mapDepartment(data as Record<string, unknown>);
  } catch (err) {
    throwMappedDatabaseError(err, 'update_department_failed');
  }
}

/**
 * Super Admin: Safely deletes an unused department.
 * If referenced by admins, categories, or chats (`23503`), throws `department_in_use`.
 */
export async function deleteDepartment(departmentKey: string): Promise<void> {
  try {
    const { error } = await getSupabaseClient()
      .from('departments')
      .delete()
      .eq('department_key', departmentKey.trim());

    if (error) {
      if ((error as { code?: string }).code === '23503') {
        throw new DatabaseException(
          'department_in_use',
          'This department is still assigned to admins, categories, or chats. Reassign them or deactivate it instead.',
          error,
        );
      }
      throw error;
    }
  } catch (err) {
    throwMappedDatabaseError(err, 'delete_department_failed');
  }
}
