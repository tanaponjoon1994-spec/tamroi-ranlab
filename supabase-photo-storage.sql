-- TamRoi RanLab shared photos, private to signed-in app users.
alter table public.shops
  add column if not exists photos text[] not null default '{}';

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('tamroi-shop-photos', 'tamroi-shop-photos', false, 2097152, array['image/jpeg']::text[])
on conflict (id) do nothing;

-- Restrict reads to authenticated app sessions. Anonymous Supabase sign-ins use the authenticated role.
drop policy if exists "Authenticated users can read shop photos" on storage.objects;
create policy "Authenticated users can read shop photos"
on storage.objects for select to authenticated
using (bucket_id = 'tamroi-shop-photos');

-- A user may upload and clean up only files under their own auth UID folder.
drop policy if exists "Users upload shop photos to own folder" on storage.objects;
create policy "Users upload shop photos to own folder"
on storage.objects for insert to authenticated
with check (
  bucket_id = 'tamroi-shop-photos'
  and (storage.foldername(name))[1] = (select auth.uid())::text
  and lower(storage.extension(name)) = 'jpg'
);

drop policy if exists "Users delete own shop photos" on storage.objects;
create policy "Users delete own shop photos"
on storage.objects for delete to authenticated
using (
  bucket_id = 'tamroi-shop-photos'
  and (storage.foldername(name))[1] = (select auth.uid())::text
);
