insert into storage.buckets (id, name, public)
values ('product-images', 'product-images', true)
on conflict (id) do update set public = true;

do $$
begin
  if not exists (
    select 1 from pg_policies
    where schemaname = 'storage'
      and tablename = 'objects'
      and policyname = 'Seller images are publicly readable'
  ) then
    create policy "Seller images are publicly readable"
      on storage.objects for select
      to anon, authenticated
      using (bucket_id = 'product-images');
  end if;

  if not exists (
    select 1 from pg_policies
    where schemaname = 'storage'
      and tablename = 'objects'
      and policyname = 'Sellers upload images to their own folder'
  ) then
    create policy "Sellers upload images to their own folder"
      on storage.objects for insert
      to authenticated
      with check (
        bucket_id = 'product-images'
        and (storage.foldername(name))[1] = auth.uid()::text
      );
  end if;

  if not exists (
    select 1 from pg_policies
    where schemaname = 'storage'
      and tablename = 'objects'
      and policyname = 'Sellers update images in their own folder'
  ) then
    create policy "Sellers update images in their own folder"
      on storage.objects for update
      to authenticated
      using (
        bucket_id = 'product-images'
        and (storage.foldername(name))[1] = auth.uid()::text
      )
      with check (
        bucket_id = 'product-images'
        and (storage.foldername(name))[1] = auth.uid()::text
      );
  end if;

  if not exists (
    select 1 from pg_policies
    where schemaname = 'storage'
      and tablename = 'objects'
      and policyname = 'Sellers delete images in their own folder'
  ) then
    create policy "Sellers delete images in their own folder"
      on storage.objects for delete
      to authenticated
      using (
        bucket_id = 'product-images'
        and (storage.foldername(name))[1] = auth.uid()::text
      );
  end if;
end
$$;
