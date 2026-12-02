alter table public.profiles
  add column if not exists id_photo_path text,
  add column if not exists id_photo_submitted_at timestamptz;

drop policy if exists id_photo_insert_own on storage.objects;
create policy id_photo_insert_own on storage.objects
  for insert to anon, authenticated
  with check (
    bucket_id = 'selfies'
    and public.wallet_uid() is not null
    and split_part(name, '/', 1) = public.wallet_uid()
    and split_part(name, '/', 2) = 'id'
    and name = public.wallet_uid() || '/id/' || split_part(name, '/', 3)
    and split_part(name, '/', 3) ~ '^[0-9]+[.]jpg$'
  );

notify pgrst, 'reload schema';