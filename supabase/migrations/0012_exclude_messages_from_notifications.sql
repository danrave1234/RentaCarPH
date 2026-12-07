-- Migration 0012: Exclude chat messages from public.notifications
-- Unread chat messages are indicated solely by the dedicated Messages icon badge
-- and unread indicators on conversations, rather than duplicating into Notifications.

drop trigger if exists trg_notify_on_new_message on public.messages;
drop function if exists private.notify_on_new_message();
delete from public.notifications where category in ('message', 'messages', 'chat');
