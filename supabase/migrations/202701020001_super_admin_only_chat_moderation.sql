-- ============================================================================
-- Migration 202701020001: Restrict Chat Moderation to Super Admin Only
-- Campus Safety & Incident Reporting System (UTS Campus)
-- ============================================================================
-- Removes regular `admin` DELETE privilege on `chat_messages` and removes
-- regular `admin` moderation SELECT/UPDATE privileges on `chat_message_reports`.
-- Only `super_admin` can delete messages or review/dismiss message flags across
-- `community` and `user_admin` channels (`admin_super_admin` stays preserved).

DROP POLICY IF EXISTS chat_messages_delete_moderation ON public.chat_messages;
CREATE POLICY chat_messages_delete_moderation ON public.chat_messages
  FOR DELETE TO authenticated
  USING (
    public.current_user_role() = 'super_admin'
    AND EXISTS (
      SELECT 1
        FROM public.chat_channels c
       WHERE c.id = chat_messages.channel_id
         AND c.type IN ('community', 'user_admin')
    )
  );

DROP POLICY IF EXISTS chat_message_reports_select_policy ON public.chat_message_reports;
CREATE POLICY chat_message_reports_select_policy ON public.chat_message_reports
  FOR SELECT TO authenticated
  USING (
    reporter_id = auth.uid()
    OR public.current_user_role() = 'super_admin'
  );

DROP POLICY IF EXISTS chat_message_reports_update_moderation ON public.chat_message_reports;
CREATE POLICY chat_message_reports_update_moderation ON public.chat_message_reports
  FOR UPDATE TO authenticated
  USING (public.current_user_role() = 'super_admin')
  WITH CHECK (public.current_user_role() = 'super_admin');
