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


-- Seller correction: keep the same listing, shop, seller, contact details and photos
-- unless the relevant field was marked. The latest review ID prevents stale edits.
create function public.resubmit_listing_review(p_listing uuid, p_review uuid, p_changes jsonb)
returns uuid
language plpgsql
security invoker
set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  previous public.listings%rowtype;
  corrected public.listings%rowtype;
  review public.listing_review_feedback%rowtype;
  allowed text[];
  ov record;
  nv record;
begin
  if uid is null or coalesce(auth.jwt()->>'is_anonymous','false')='true' then
    raise exception 'Authentication required' using errcode='42501';
  end if;
  select * into previous from public.listings
    where id=p_listing and seller_id=uid and status='rejected' for update;
  if not found then raise exception 'Your returned listing was not found'; end if;
  if previous.kind='used' and previous.expires_at is not null and previous.expires_at<=now() then
    raise exception 'Listing has expired';
  end if;
  select * into review from public.listing_review_feedback
    where listing_id=p_listing order by created_at desc,id desc limit 1;
  if not found or review.id<>p_review then raise exception 'Review is no longer current'; end if;
  select array_agg(distinct case when k in ('brand','model','ram','storage') then 'variant_id' else k end)
    into allowed from unnest(review.fields) as f(k);
  if p_changes is null or jsonb_typeof(p_changes)<>'object'
     or exists(select 1 from jsonb_object_keys(p_changes) as a(k) where not(k=any(allowed)))
     or exists(select 1 from unnest(allowed) as a(k) where not(p_changes ? k)) then
    raise exception 'Only the marked fields may be submitted';
  end if;
  corrected := jsonb_populate_record(previous,p_changes);
  if corrected.variant_id is null or corrected.price is null or corrected.price<=0 or corrected.price>1000000000
     or corrected.currency is null or corrected.currency not in ('IQD','USD')
     or corrected.city is null or length(btrim(corrected.city)) not between 1 and 80
     or length(coalesce(corrected.color,''))>60 or length(coalesce(corrected.region_code,''))>60
     or length(coalesce(corrected.warranty,''))>120 or length(coalesce(corrected.notes,''))>1000 then
    raise exception 'Invalid corrected details';
  end if;
  if 'variant_id'=any(allowed) then
    select v.ram_gb,v.storage_gb,v.model_id,m.brand_id into ov
      from public.variants v join public.models m on m.id=v.model_id where v.id=previous.variant_id;
    select v.ram_gb,v.storage_gb,v.model_id,m.brand_id into nv
      from public.variants v join public.models m on m.id=v.model_id where v.id=corrected.variant_id;
    if not found then raise exception 'Invalid catalog variant'; end if;
    if not('brand'=any(review.fields)) and nv.brand_id is distinct from ov.brand_id then
      raise exception 'Brand was not marked';
    end if;
    if not(review.fields && array['brand','model']::text[]) then
      if nv.model_id is distinct from ov.model_id
         or (not('ram'=any(review.fields)) and nv.ram_gb is distinct from ov.ram_gb)
         or (not('storage'=any(review.fields)) and nv.storage_gb is distinct from ov.storage_gb) then
        raise exception 'Variant fields were not marked';
      end if;
    end if;
  end if;
  if previous.kind='new' then
    if corrected.stock_quantity is null or corrected.stock_quantity not between 1 and 100000
       or corrected.device_condition is null or corrected.device_condition not in ('No Active','CPO','Box')
       or not exists(select 1 from public.shops s where s.id=previous.shop_id and s.owner_id=uid and s.approved and (not('city'=any(allowed)) or s.city=corrected.city)) then
      raise exception 'Invalid shop stock or city';
    end if;
  elsif corrected.device_condition is distinct from 'Used' then
    raise exception 'Used listings must stay used';
  end if;
  if 'photos'=any(allowed) and (
      coalesce(cardinality(corrected.photos),0) not between 1 and case when previous.kind='new' then 3 else 6 end
      or exists(select 1 from unnest(corrected.photos) as p(path)
         where path is null or split_part(path,'/',1)<>uid::text
           or not exists(select 1 from storage.objects o where o.bucket_id='listing-images' and o.name=path and o.owner_id=uid::text))
    ) then raise exception 'Invalid listing photos'; end if;
  update public.listings set
    variant_id=corrected.variant_id,price=corrected.price,currency=corrected.currency,city=corrected.city,
    color=corrected.color,sim=corrected.sim,region_code=corrected.region_code,photos=corrected.photos,
    stock_quantity=corrected.stock_quantity,device_condition=corrected.device_condition,warranty=corrected.warranty,
    battery_health=corrected.battery_health,cycles=corrected.cycles,cleanliness=corrected.cleanliness,
    box_included=corrected.box_included,charger_included=corrected.charger_included,notes=corrected.notes,
    status='pending'
  where id=p_listing and seller_id=uid and status='rejected';
  if not found then raise exception 'Resubmission did not update a listing'; end if;
  return p_listing;
end;
$$;
revoke all on function public.resubmit_listing_review(uuid,uuid,jsonb) from public,anon,authenticated;
grant execute on function public.resubmit_listing_review(uuid,uuid,jsonb) to authenticated;


-- Apply the same "marked fields only" rule to direct Data API updates.
-- This guard is limited to non-admin owners of posts that have review feedback.
create function private.enforce_listing_review_correction()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
declare
  review public.listing_review_feedback%rowtype;
  allowed text[];
  ov record;
  nv record;
begin
  if auth.uid() is null or old.seller_id is distinct from auth.uid() or private.is_admin()
     or old.status not in ('rejected','pending') then
    return new;
  end if;
  select * into review from public.listing_review_feedback
    where listing_id=old.id order by created_at desc,id desc limit 1;
  if not found then return new; end if;
  -- Preserve the existing "mark sold" path, but it must not change other data.
  if new.status='sold' then
    if new.stock_quantity is distinct from 0
       or (to_jsonb(new)-array['status','stock_quantity']) is distinct from (to_jsonb(old)-array['status','stock_quantity']) then
      raise exception 'Only status and zero stock may change when marking sold';
    end if;
    return new;
  end if;
  -- Once corrected and pending, it stays unchanged until admin checks it.
  if old.status='pending' then
    if to_jsonb(new) is distinct from to_jsonb(old) then
      raise exception 'Await the administrator review';
    end if;
    return new;
  end if;
  if new.status<>'pending' then raise exception 'A returned post must be resubmitted for review'; end if;
  select array_agg(distinct case when k in ('brand','model','ram','storage') then 'variant_id' else k end)
    into allowed from unnest(review.fields) as f(k);
  allowed:=array_append(allowed,'status');
  if (to_jsonb(new)-allowed) is distinct from (to_jsonb(old)-allowed) then
    raise exception 'Only marked review fields may change';
  end if;
  if old.expires_at is not null and old.kind='used' and old.expires_at<=now() then raise exception 'Listing has expired'; end if;
  if new.variant_id is null or new.price is null or new.price<=0 or new.price>1000000000
     or new.currency is null or new.currency not in ('IQD','USD') or new.city is null
     or length(btrim(new.city)) not between 1 and 80
     or length(coalesce(new.color,''))>60 or length(coalesce(new.region_code,''))>60
     or length(coalesce(new.warranty,''))>120 or length(coalesce(new.notes,''))>1000 then
    raise exception 'Invalid corrected details';
  end if;
  if new.variant_id is distinct from old.variant_id then
    select v.ram_gb,v.storage_gb,v.model_id,m.brand_id into ov from public.variants v join public.models m on m.id=v.model_id where v.id=old.variant_id;
    select v.ram_gb,v.storage_gb,v.model_id,m.brand_id into nv from public.variants v join public.models m on m.id=v.model_id where v.id=new.variant_id;
    if not found then raise exception 'Invalid catalog variant'; end if;
    if not('brand'=any(review.fields)) and nv.brand_id is distinct from ov.brand_id then raise exception 'Brand was not marked'; end if;
    if not(review.fields && array['brand','model']::text[]) and
       (nv.model_id is distinct from ov.model_id or
        (not('ram'=any(review.fields)) and nv.ram_gb is distinct from ov.ram_gb) or
        (not('storage'=any(review.fields)) and nv.storage_gb is distinct from ov.storage_gb)) then
      raise exception 'Variant fields were not marked';
    end if;
  end if;
  if new.kind='new' then
    if new.stock_quantity is null or new.stock_quantity not between 1 and 100000 or new.device_condition is null or new.device_condition not in ('No Active','CPO','Box')
       or not exists(select 1 from public.shops s where s.id=new.shop_id and s.owner_id=auth.uid() and s.approved and (not('city'=any(allowed)) or s.city=new.city)) then raise exception 'Invalid shop stock or city'; end if;
  elsif new.device_condition is distinct from 'Used' then raise exception 'Used listings must stay used'; end if;
  if new.photos is distinct from old.photos and (
    coalesce(cardinality(new.photos),0) not between 1 and case when new.kind='new' then 3 else 6 end
    or exists(select 1 from unnest(new.photos) as p(path) where path is null or split_part(path,'/',1)<>auth.uid()::text
      or not exists(select 1 from storage.objects o where o.bucket_id='listing-images' and o.name=path and o.owner_id=auth.uid()::text))
  ) then raise exception 'Invalid listing photos'; end if;
  return new;
end;
$$;
revoke all on function private.enforce_listing_review_correction() from public,anon,authenticated;
create trigger enforce_listing_review_correction
before update on public.listings
for each row execute function private.enforce_listing_review_correction();

notify pgrst, 'reload schema';
commit;
