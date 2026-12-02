create table public.participant_accounts (
  user_id uuid primary key references auth.users(id) on delete cascade,
  participant_id text not null unique references public.participants(id) on delete cascade
);
alter table public.participant_accounts enable row level security;
revoke all on public.participant_accounts from anon, authenticated;

create function public.table_kitchen()
returns text language sql stable security definer set search_path = ''
as $$
  select a.participant_id from public.participant_accounts a where a.user_id = (select auth.uid());
$$;
revoke all on function public.table_kitchen() from public, anon;
grant execute on function public.table_kitchen() to authenticated;

create policy kitchen_photo_upload on storage.objects for insert to authenticated with check (
  bucket_id = 'recipe-photos' and owner_id = (select auth.uid())::text
  and (select public.table_kitchen()) is not null
  and name ~ '^[0-9a-f-]{36}/[0-9a-f-]{36}\.webp$'
  and exists (select 1 from public.recipes r where r.id::text = split_part(name, '/', 1)
    and r.status in ('published', 'scheduled') and r.published_at <= now())
);

create policy kitchen_photo_preview on storage.objects for select to authenticated using (
  bucket_id = 'recipe-photos' and owner_id = (select auth.uid())::text and (select public.table_kitchen()) is not null
);

create policy kitchen_photo_cleanup on storage.objects for delete to authenticated using (
  bucket_id = 'recipe-photos' and owner_id = (select auth.uid())::text
  and (select public.table_kitchen()) is not null
  and exists (select 1 from public.recipes r where r.id::text = split_part(name, '/', 1)
    and r.status in ('published', 'scheduled') and r.published_at <= now())
  and not exists (select 1 from public.recipe_images p where p.object_path = objects.name)
  and not exists (select 1 from public.submission_photographs p where p.object_path = objects.name)
);

create function public.save_table_submission(recipe_id uuid, expected_version integer, payload jsonb)
returns integer language plpgsql security definer set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  kitchen text := coalesce(public.table_kitchen(), case when public.is_table_admin() then 'owner' end);
  current_recipe public.recipes;
  entry_comment text := btrim(coalesce(payload->>'comment', ''));
  cook_date date := (payload->>'cookedOn')::date;
  photos jsonb := payload->'photos';
  photo jsonb;
  photo_path text;
begin
  if actor is null or kitchen is null or kitchen is distinct from payload->>'kitchen' then
    raise exception using errcode = '42501', message = 'This kitchen belongs to a different account.';
  end if;

  select * into current_recipe from public.recipes r where r.id = $1
    and r.status in ('published', 'scheduled') and r.published_at <= now() for update;
  if current_recipe.id is null then
    raise exception using errcode = '22023', message = 'This recipe is unavailable for kitchen entries.';
  end if;
  if current_recipe.version is distinct from expected_version then
    raise exception using errcode = '40001', message = 'The recipe changed. Reload before saving again.';
  end if;
  if char_length(entry_comment) > 4000 or jsonb_typeof(photos) is distinct from 'array' then
    raise exception using errcode = '22023', message = 'Check the comment and photographs.';
  end if;
  if jsonb_array_length(photos) > 16 then
    raise exception using errcode = '22023', message = 'A kitchen entry can have up to 16 photographs.';
  end if;

  for photo in select value from jsonb_array_elements(photos) loop
    photo_path := photo->>'path';
    if photo_path is null or photo_path !~ ('^' || $1::text || '/[0-9a-f-]{36}\.webp$')
      or char_length(btrim(coalesce(photo->>'alt', ''))) not between 1 and 240
      or char_length(coalesce(photo->>'caption', '')) > 300 then
      raise exception using errcode = '22023', message = 'Check the photograph and its description.';
    end if;
    perform 1 from storage.objects o where o.bucket_id = 'recipe-photos' and o.name = photo_path
      and (o.owner_id = actor::text or exists (
        select 1 from public.submission_photographs p
        where p.recipe_id = $1 and p.participant_id = kitchen and p.object_path = photo_path
      )) for share of o;
    if not found then
      raise exception using errcode = '22023', message = 'A photograph is missing or belongs to a different kitchen.';
    end if;
  end loop;

  delete from public.participant_submissions s where s.recipe_id = $1 and s.participant_id = kitchen;
  if entry_comment <> '' or cook_date is not null or jsonb_array_length(photos) > 0 then
    insert into public.participant_submissions (recipe_id, participant_id, comment, cooked_on)
      values ($1, kitchen, entry_comment, cook_date);
    insert into public.submission_photographs (recipe_id, participant_id, position, object_path, alt, caption)
      select $1, kitchen, p.position, p.item->>'path', btrim(p.item->>'alt'), coalesce(p.item->>'caption', '')
      from jsonb_array_elements(photos) with ordinality as p(item, position);
  end if;

  update public.recipes r set version = r.version + 1, updated_at = now() where r.id = $1 returning version into current_recipe.version;
  return current_recipe.version;
end $$;

revoke all on function public.save_table_submission(uuid, integer, jsonb) from public, anon;
grant execute on function public.save_table_submission(uuid, integer, jsonb) to authenticated;
