-- Stage the December 1, 2026 recipe. Publish through the owner’s desk once the cover is attached.
begin;
lock table public.recipes in share row exclusive mode;

do $$
declare
  week_one_id constant uuid := '9a137600-9111-4dd9-99f8-d0e6e2ab501f';
  week_one_slug constant text := 'creamy-tuscan-chicken-orzo';
begin
  if exists (select 1 from public.recipes where issue = 1 and slug = week_one_slug) then
    raise notice 'Week 001 already exists.';
    return;
  end if;
  if exists (select 1 from public.recipes where issue = 1 or slug = week_one_slug) then
    raise exception 'Review the existing Week 001 or recipe slug before importing.';
  end if;

  insert into public.recipes (id, issue, slug, title, intro, category, difficulty, prep, cook, servings, details)
  overriding system value
  values (
    week_one_id, 1, week_one_slug, 'Creamy Tuscan Chicken Orzo',
    $intro$Welcome to the first official Tuesday Table.

We're starting with something relatively simple: creamy Tuscan chicken orzo. It's a one-pan recipe with chicken, garlic, sun-dried tomatoes, spinach and Parmesan.

No fancy equipment, no culinary experience required, and hopefully no reason to call the fire department.

The objective this week is to make dinner, take a picture, and report back. Presentation is encouraged but not legally required.$intro$,
    'Italian-inspired', 'Beginner', 10, 25, 4,
    jsonb_build_object(
      'subtitle', 'Three kitchens. One recipe. Varying degrees of competence.',
      'equipment', 'Large frying pan or pot with a lid, knife, cutting board and spoon.',
      'groceryBill', '$27.25',
      'ingredientsCost', '$15–18',
      'groceryNote', 'Prices are approximate Southern California grocery estimates and may vary by store. The grocery bill reflects purchasing full packages, not just the quantities used.',
      'tips', $tips$Any large frying pan or pot works.
Vegetable oil can replace olive oil.
Garlic powder can replace fresh garlic.
Small pasta can replace orzo, but cooking times may vary.
If the sauce is too thick, add a little water or broth.
If the sauce is too watery, cook uncovered for a few extra minutes.$tips$,
      'challenge', 'Make the recipe sometime this week, take a picture of the finished dish, and upload your kitchen entry with your thoughts, substitutions, successes or unfortunate incidents.'
    )
  );

  insert into public.recipe_ingredients (recipe_id, position, amount, unit, name, note, price) values
    (week_one_id,  1, 1,    'lb',         'boneless chicken breast',    '', '$5.00'),
    (week_one_id,  2, 1,    'cup',        'dry orzo pasta',              '', '$2.00'),
    (week_one_id,  3, 0.5,  'cup',        'sun-dried tomatoes in oil',   '', '$4.50'),
    (week_one_id,  4, 0.5,  'cup',        'heavy whipping cream',        '', '$3.50'),
    (week_one_id,  5, 2,    'cups',       'chicken broth',               '', '$2.50'),
    (week_one_id,  6, 2,    'cups',       'fresh baby spinach',          '', '$3.00'),
    (week_one_id,  7, 0.5,  'cup',        'grated Parmesan',             '', '$4.00'),
    (week_one_id,  8, 3,    'cloves',     'garlic',                      '', '$0.75'),
    (week_one_id,  9, 1,    'teaspoon',   'Italian seasoning',           '', '$2.00'),
    (week_one_id, 10, 1,    'tablespoon', 'olive oil',                   '', 'Pantry staple'),
    (week_one_id, 11, 0.5,  'teaspoon',   'salt',                        '', 'Pantry staple'),
    (week_one_id, 12, 0.25, 'teaspoon',   'black pepper',                '', 'Pantry staple');

  insert into public.recipe_instructions (recipe_id, position, title, body) values
    (week_one_id, 1, 'Prepare the chicken', 'Cut the chicken into bite-sized pieces and season with salt, pepper and Italian seasoning.'),
    (week_one_id, 2, 'Cook the chicken', 'Heat the olive oil in a large pan over medium-high heat. Cook for 6–8 minutes, stirring occasionally, until the chicken reaches 165°F internally. Transfer the chicken to a plate.'),
    (week_one_id, 3, 'Add the garlic and tomatoes', 'Reduce the heat to medium. Chop the garlic and sun-dried tomatoes, add them to the same pan and stir for one minute.'),
    (week_one_id, 4, 'Cook the orzo', 'Add the dry orzo and chicken broth. Bring to a gentle bubble and cook for 10–12 minutes, stirring frequently, until the pasta is soft. Add a splash of water if it gets too dry.'),
    (week_one_id, 5, 'Make it creamy', 'Reduce the heat to low. Add the heavy cream, Parmesan and spinach. Stir for 2–3 minutes until the spinach softens.'),
    (week_one_id, 6, 'Finish and serve', 'Add the cooked chicken back into the pan and stir until everything is hot. Taste and adjust the seasoning.');

  -- An explicit issue number does not advance the identity sequence on a fresh project.
  if (select last_value = 1 and not is_called from public.recipes_issue_seq) then
    perform setval('public.recipes_issue_seq', 1);
  end if;
end $$;

commit;
