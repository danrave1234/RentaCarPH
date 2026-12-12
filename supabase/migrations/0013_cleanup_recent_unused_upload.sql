begin;
create schema if not exists private;
create or replace function private.upload_unused(b text, p text)
returns boolean language sql stable security definer set search_path = '' as $$
  select case b
    when 'vehicle-images' then not exists (
      select from public.vehicles v, unnest(v.images) u
      where u = p or strpos(u, '/' || p) > 0)
    when 'avatars' then not exists (
      select from public.profiles where avatar_url = p or strpos(avatar_url, '/' || p) > 0
      union all select from public.vendors where logo_url = p or strpos(logo_url, '/' || p) > 0)
    when 'kyc-documents' then not exists (
      select from public.verification_documents where file_path = p or strpos(file_path, '/' || p) > 0)
    when 'incident-evidence' then not exists (
      select from public.incident_reports i, unnest(i.evidence_urls) u
      where u = p or strpos(u, '/' || p) > 0)
    when 'chat-attachments' then not exists (
      select from public.messages where attachment_url = p or strpos(attachment_url, '/' || p) > 0)
    when 'handover-photos' then not exists (
      select from public.booking_handovers h, unnest(h.photo_urls) u
      where u = p or strpos(u, '/' || p) > 0)
    else false end
$$;
revoke all on function private.upload_unused(text,text) from public, anon;
grant execute on function private.upload_unused(text,text) to authenticated;
create policy cleanup_recent_unused_upload on storage.objects for delete to authenticated
using (
  owner_id = (select auth.uid())::text
  and split_part(name, '/', 1) = (select auth.uid())::text
  and created_at >= now() - interval '1 hour'
  and private.upload_unused(bucket_id, name)
);
commit;
