-- DRAFT ONLY: review field feedback. Apply to a test database first.
-- Existing listings, notification triggers, and public marketplace policies are unchanged.
begin;

create table public.listing_review_feedback (
  id uuid primary key default gen_random_uuid(),
  listing_id uuid not null references public.listings(id) on delete cascade,
  fields text[] not null,
  note text,
  created_at timestamptz not null default now(),
  constraint listing_review_fields_valid check (
    cardinality(fields) between 1 and 20
    and array_position(fields, null::text) is null
    and fields <@ array['brand','model','ram','storage','price','currency','city','color','sim','region_code','photos','stock_quantity','device_condition','warranty','battery_health','cycles','cleanliness','box_included','charger_included','notes']::text[]
  ),
  constraint listing_review_note_length check (char_length(note) <= 500)
);
create index listing_review_feedback_listing_time_idx on public.listing_review_feedback(listing_id, created_at desc);
alter table public.listing_review_feedback enable row level security;
revoke all on table public.listing_review_feedback from public, anon, authenticated;
grant select, insert on table public.listing_review_feedback to authenticated;

create policy listing_review_read_own_or_admin
on public.listing_review_feedback for select to authenticated
using ((select private.is_admin()) or exists (
  select 1 from public.listings l
  where l.id = listing_id and l.seller_id = (select auth.uid())
));

create policy listing_review_insert_admin
on public.listing_review_feedback for insert to authenticated
with check ((select private.is_admin()) and exists (
  select 1 from public.listings l where l.id = listing_id and l.status = 'rejected'
));

create function public.reject_listing_with_fields(p_listing uuid, p_fields text[], p_note text default null)
returns uuid
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_listing uuid;
begin
  if auth.uid() is null or not public.am_i_admin() then
    raise exception 'Administrator required' using errcode = '42501';
  end if;
  if p_fields is null or cardinality(p_fields) not between 1 and 20
     or array_position(p_fields, null::text) is not null
     or not (p_fields <@ array['brand','model','ram','storage','price','currency','city','color','sim','region_code','photos','stock_quantity','device_condition','warranty','battery_health','cycles','cleanliness','box_included','charger_included','notes']::text[])
     or cardinality(p_fields) <> (select count(distinct k) from unnest(p_fields) as u(k))
     or char_length(p_note) > 500 then
    raise exception 'Select at least one valid, unique review field' using errcode = '22023';
  end if;
  update public.listings
    set status = 'rejected'
    where id = p_listing and status = 'pending'
    returning id into v_listing;
  if v_listing is null then
    raise exception 'Post is not pending' using errcode = 'P0001';
  end if;
  -- The existing status trigger generates the seller's notification with now().
  -- Both rows use the same transaction timestamp. Failure rolls both writes back.
  insert into public.listing_review_feedback(listing_id,fields,note)
    values (v_listing,p_fields,nullif(btrim(p_note),''));
  return v_listing;
end;
$$;

revoke all on function public.reject_listing_with_fields(uuid,text[],text) from public, anon, authenticated;
grant execute on function public.reject_listing_with_fields(uuid,text[],text) to authenticated;

notify pgrst, 'reload schema';
commit;
