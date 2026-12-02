alter table public.recipes
  drop constraint recipes_category_check,
  drop constraint recipes_difficulty_check,
  add constraint recipes_category_check check (category in ('Dinner','Lunch','Breakfast','Sides','Baking','Dessert','Italian-inspired')),
  add constraint recipes_difficulty_check check (difficulty in ('Easy','Beginner','Intermediate','Project')),
  add column details jsonb not null default '{}' check (jsonb_typeof(details) = 'object');

alter table public.recipe_ingredients
  add column price text not null default '' check (char_length(price) <= 40);

create or replace function public.save_table_recipe(recipe_id uuid, expected_version integer, payload jsonb)
returns public.recipes language plpgsql security invoker set search_path = ''
as $$
declare
  existing public.recipes;
  saved public.recipes;
  new_status text := payload->>'status';
  new_date timestamptz;
  publish_day date;
  cover jsonb := payload->'cover';
begin
  if not public.is_table_admin() then
    raise exception using errcode = '42501', message = 'Administrator access required.';
  end if;

  select * into existing from public.recipes r where r.id = recipe_id for update;
  if (existing.id is null and expected_version <> 0)
    or (existing.id is not null and existing.version is distinct from expected_version) then
    raise exception using errcode = '40001', message = 'This recipe changed. Reload before saving again.';
  end if;

  if new_status = 'published' then
    if jsonb_typeof(cover) is distinct from 'object' or btrim(cover->>'alt') = ''
      or btrim(payload->>'intro') = ''
      or jsonb_array_length(payload->'ingredients') = 0 or jsonb_array_length(payload->'steps') = 0 then
      raise exception using errcode = '22023', message = 'Add the introduction, cover, ingredients and steps before publishing.';
    end if;
    new_date := case when existing.published_at <= now() then existing.published_at else now() end;
  elsif new_status = 'scheduled' then
    if jsonb_typeof(cover) is distinct from 'object' or btrim(cover->>'alt') = ''
      or btrim(payload->>'intro') = ''
      or jsonb_array_length(payload->'ingredients') = 0 or jsonb_array_length(payload->'steps') = 0 then
      raise exception using errcode = '22023', message = 'Add the introduction, cover, ingredients and steps before scheduling.';
    end if;
    publish_day := (payload->>'scheduleDate')::date;
    new_date := publish_day::timestamp at time zone 'America/Los_Angeles';
    if new_date is null or extract(isodow from publish_day) <> 2 or new_date <= now() then
      raise exception using errcode = '22023', message = 'Choose a future Tuesday in Pacific time.';
    end if;
  end if;

  if existing.id is null then
    insert into public.recipes (id, slug, title, intro, category, difficulty, prep, cook, servings, notes, substitutions, status, published_at, details)
    values (recipe_id, payload->>'slug', payload->>'title', payload->>'intro', payload->>'category', payload->>'difficulty',
      (payload->>'prep')::int, (payload->>'cook')::int, (payload->>'servings')::int, payload->>'notes', payload->>'substitutions',
      new_status, new_date, coalesce(payload->'details', '{}'::jsonb))
    returning * into saved;
  else
    update public.recipes r set slug = payload->>'slug', title = payload->>'title', intro = payload->>'intro',
      category = payload->>'category', difficulty = payload->>'difficulty', prep = (payload->>'prep')::int,
      cook = (payload->>'cook')::int, servings = (payload->>'servings')::int, notes = payload->>'notes',
      substitutions = payload->>'substitutions', details = coalesce(payload->'details', r.details), status = new_status, published_at = new_date,
      version = existing.version + 1, updated_at = now()
    where r.id = recipe_id returning * into saved;
  end if;

  delete from public.recipe_ingredients i where i.recipe_id = saved.id;
  delete from public.recipe_instructions i where i.recipe_id = saved.id;
  delete from public.recipe_images i where i.recipe_id = saved.id;
  delete from public.participant_submissions s where s.recipe_id = saved.id;

  insert into public.recipe_ingredients (recipe_id, position, amount, unit, name, note, price)
    select saved.id, i.position, (i.item->>'amount')::numeric, i.item->>'unit', i.item->>'name', i.item->>'note', coalesce(i.item->>'price', '')
    from jsonb_array_elements(payload->'ingredients') with ordinality as i(item, position);
  insert into public.recipe_instructions
    select saved.id, s.position, s.item->>'title', s.item->>'body'
    from jsonb_array_elements(payload->'steps') with ordinality as s(item, position);
  insert into public.recipe_images
    select saved.id, 0, cover->>'path', cover->>'alt', cover->>'caption' where jsonb_typeof(cover) = 'object'
    union all
    select saved.id, s.position, s.item->'photo'->>'path', s.item->'photo'->>'alt', s.item->'photo'->>'caption'
    from jsonb_array_elements(payload->'steps') with ordinality as s(item, position)
    where jsonb_typeof(s.item->'photo') = 'object';
  insert into public.participant_submissions
    select saved.id, s.item->>'kitchen', s.item->>'comment', (s.item->>'cookedOn')::date
    from jsonb_array_elements(payload->'submissions') as s(item);
  insert into public.submission_photographs
    select saved.id, s.item->>'kitchen', p.position, p.item->>'path', p.item->>'alt', p.item->>'caption'
    from jsonb_array_elements(payload->'submissions') as s(item)
    cross join lateral jsonb_array_elements(s.item->'photos') with ordinality as p(item, position);

  if exists (
    select 1
    from (
      select p.object_path from public.recipe_images p where p.recipe_id = saved.id
      union
      select p.object_path from public.submission_photographs p where p.recipe_id = saved.id
    ) as paths
    where not exists (
      select 1 from storage.objects o where o.bucket_id = 'recipe-photos' and o.name = paths.object_path
    )
  ) then
    raise exception using errcode = '22023', message = 'A photo is missing. Upload it again before saving.';
  end if;

  return saved;
end $$;
