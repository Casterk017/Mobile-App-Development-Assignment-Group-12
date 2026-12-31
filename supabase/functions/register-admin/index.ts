// Supabase Edge Function: register-admin
// Public endpoint allowing new campus staff to register a PENDING admin account
// on the Web Portal /login page. Strictly hardcodes role = 'admin' and
// department = null so nobody can self-assign a department or create a super_admin.
//
// Deploy with:
//   npx supabase functions deploy register-admin --no-verify-jwt

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.49.1';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

function jsonResponse(body: Record<string, unknown>, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, 'Content-Type': 'application/json' },
  });
}

Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }

  if (req.method !== 'POST') {
    return jsonResponse({ error: 'method_not_allowed', message: 'Use POST.' }, 405);
  }

  const supabaseUrl = Deno.env.get('SUPABASE_URL');
  const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');

  if (!supabaseUrl || !serviceRoleKey) {
    return jsonResponse(
      { error: 'server_misconfigured', message: 'Missing Supabase environment variables.' },
      500,
    );
  }

  let payload: Record<string, unknown>;
  try {
    payload = await req.json();
  } catch {
    return jsonResponse({ error: 'invalid_json', message: 'Request body must be valid JSON.' }, 400);
  }

  const email = String(payload.email ?? '').trim().toLowerCase();
  const password = String(payload.password ?? '');
  const displayName = String(payload.displayName ?? '').trim();
  const publicAlias = String(payload.publicAlias ?? displayName).trim();
  const requestedDepartment = String(payload.requestedDepartment ?? '').trim().toLowerCase() || null;

  if (!email || !email.includes('@')) {
    return jsonResponse({ error: 'validation_error', message: 'Please enter a valid email address.' }, 400);
  }
  if (!password || password.length < 8) {
    return jsonResponse(
      { error: 'validation_error', message: 'Password must be at least 8 characters long.' },
      400,
    );
  }
  if (!displayName || displayName.length > 60) {
    return jsonResponse(
      { error: 'validation_error', message: 'Display name must be between 1 and 60 characters.' },
      400,
    );
  }

  const adminClient = createClient(supabaseUrl, serviceRoleKey, {
    auth: { autoRefreshToken: false, persistSession: false },
  });

  try {
    // Validate optional requestedDepartment against active departments
    if (requestedDepartment) {
      const { data: dept, error: deptError } = await adminClient
        .from('departments')
        .select('department_key')
        .eq('department_key', requestedDepartment)
        .eq('is_active', true)
        .maybeSingle();

      if (deptError) throw deptError;
      if (!dept) {
        return jsonResponse(
          { error: 'validation_error', message: 'Selected department is not valid or active.' },
          400,
        );
      }
    }

    // Hardcode role = 'admin' and department = null (pending Super Admin assignment).
    const { data: created, error: createError } = await adminClient.auth.admin.createUser({
      email,
      password,
      email_confirm: true,
      app_metadata: { role: 'admin', department: null },
      user_metadata: {
        display_name: displayName,
        public_alias: publicAlias || displayName,
        ...(requestedDepartment ? { requested_department: requestedDepartment } : {}),
      },
    });

    if (createError || !created.user) {
      return jsonResponse(
        { error: 'signup_failed', message: createError?.message ?? 'Could not create admin account.' },
        400,
      );
    }

    const { data: profile, error: fetchError } = await adminClient
      .from('profiles')
      .select('id, email, display_name, public_alias, role, department, requested_department, avatar_url, created_at, updated_at')
      .eq('id', created.user.id)
      .single();

    if (fetchError) throw fetchError;
    return jsonResponse({ account: profile }, 201);
  } catch (err) {
    const message = err instanceof Error ? err.message : 'Unexpected server error.';
    return jsonResponse({ error: 'internal_error', message }, 500);
  }
});
