-- ISOLATED PostgreSQL fixture test: only pg_temp objects and synthetic identities.
-- All work is rolled back. No live table or function is modified.

begin;
create temporary table iraq_listings (
 id uuid primary key,seller_id uuid not null,shop_id uuid,variant_id bigint not null,kind text not null check(kind in ('new','used')),
 price numeric not null check(price>0),currency text not null check(currency in ('IQD','USD')),city text not null,
 color text,sim text check(sim in ('1SIM','2SIM','eSIM')),region_code text,photos text[],stock_quantity integer check(stock_quantity>=0),
 device_condition text check(device_condition in ('Used','No Active','CPO','Box')),warranty text,battery_health integer check(battery_health between 0 and 100),
 cycles integer check(cycles>=0),cleanliness integer check(cleanliness between 0 and 100),box_included boolean,charger_included boolean,
 notes text,status text not null check(status in ('pending','approved','rejected','sold','removed','expired')),expires_at timestamptz,created_at timestamptz default now()
) on commit drop;
create temporary table iraq_variants(id bigint primary key,model_id bigint,ram_gb int,storage_gb int) on commit drop;
create temporary table iraq_models(id bigint primary key,brand_id bigint) on commit drop;
create temporary table iraq_shops(id uuid primary key,owner_id uuid,city text,approved boolean) on commit drop;
create temporary table iraq_objects(bucket_id text,name text,owner_id text) on commit drop;
create temporary table iraq_notifications(recipient_id uuid,event_type text,listing_id uuid,created_at timestamptz default now()) on commit drop;
create function pg_temp.iraq_uid() returns uuid language sql stable as $$select nullif(current_setting('iraqselltest.uid',true),'')::uuid$$;
create function pg_temp.iraq_jwt() returns jsonb language sql stable as $$select '{"is_anonymous":false}'::jsonb$$;
create function pg_temp.iraq_is_admin() returns boolean language sql stable as $$select pg_temp.iraq_uid()='aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa'::uuid$$;
create function pg_temp.iraq_notify() returns trigger language plpgsql security definer set search_path='' as $$
 begin if new.status is distinct from old.status and new.status in ('approved','rejected','removed','expired') then
 insert into pg_temp.iraq_notifications(recipient_id,event_type,listing_id) values(new.seller_id,'listing_'||new.status,new.id);
 end if;return new;end
$$;
create trigger iraq_notification after update of status on pg_temp.iraq_listings for each row execute function pg_temp.iraq_notify();
insert into pg_temp.iraq_models values(1,1),(2,1),(3,2);
insert into pg_temp.iraq_variants values(1,1,8,128),(2,1,8,256),(3,1,12,256),(4,2,8,128),(5,3,8,128);
insert into pg_temp.iraq_shops values('44444444-4444-4444-8444-444444444444','bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb','Sulaymaniyah',true);
insert into pg_temp.iraq_listings(id,seller_id,shop_id,variant_id,kind,price,currency,city,device_condition,stock_quantity,photos,status)
values('11111111-1111-4111-8111-111111111111','bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb','44444444-4444-4444-8444-444444444444',1,'new',700,'IQD','Sulaymaniyah','No Active',2,array['bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb/test.jpg'],'pending'),
('22222222-2222-4222-8222-222222222222','bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb','44444444-4444-4444-8444-444444444444',1,'new',900,'IQD','Sulaymaniyah','No Active',1,array['bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb/test.jpg'],'pending');
insert into pg_temp.iraq_objects values('listing-images','bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb/test.jpg','bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb');
grant select on pg_temp.iraq_variants,pg_temp.iraq_models,pg_temp.iraq_shops,pg_temp.iraq_objects,pg_temp.iraq_notifications to authenticated;
grant select,update on pg_temp.iraq_listings to authenticated;
alter table pg_temp.iraq_listings enable row level security;
create policy test_admin_listing on pg_temp.iraq_listings for all to authenticated using(pg_temp.iraq_is_admin()) with check(pg_temp.iraq_is_admin());
create policy test_read_own_listing on pg_temp.iraq_listings for select to authenticated using(seller_id=pg_temp.iraq_uid() or status='approved');
create policy test_seller_listing on pg_temp.iraq_listings for update to authenticated using(seller_id=pg_temp.iraq_uid() and status in('pending','approved','rejected')) with check(seller_id=pg_temp.iraq_uid() and status in('pending','sold'));
-- DRAFT ONLY: review field feedback. Apply to a test database first.
-- Existing listings, notification triggers, and public marketplace policies are unchanged.

create temporary table pg_temp.iraq_review_feedback (
  id uuid primary key default gen_random_uuid(),
  listing_id uuid not null references pg_temp.iraq_listings(id) on delete cascade,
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
create index listing_review_feedback_listing_time_idx on pg_temp.iraq_review_feedback(listing_id, created_at desc);
alter table pg_temp.iraq_review_feedback enable row level security;
revoke all on table pg_temp.iraq_review_feedback from public, anon, authenticated;
grant select, insert on table pg_temp.iraq_review_feedback to authenticated;

create policy listing_review_read_own_or_admin
on pg_temp.iraq_review_feedback for select to authenticated
using ((select pg_temp.iraq_is_admin()) or exists (
  select 1 from pg_temp.iraq_listings l
  where l.id = listing_id and l.seller_id = (select pg_temp.iraq_uid())
));

create policy listing_review_insert_admin
on pg_temp.iraq_review_feedback for insert to authenticated
with check ((select pg_temp.iraq_is_admin()) and exists (
  select 1 from pg_temp.iraq_listings l where l.id = listing_id and l.status = 'rejected'
));

create function pg_temp.iraq_reject_listing(p_listing uuid, p_fields text[], p_note text default null)
returns uuid
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_listing uuid;
begin
  if pg_temp.iraq_uid() is null or not pg_temp.iraq_is_admin() then
    raise exception 'Administrator required' using errcode = '42501';
  end if;
  if p_fields is null or cardinality(p_fields) not between 1 and 20
     or array_position(p_fields, null::text) is not null
     or not (p_fields <@ array['brand','model','ram','storage','price','currency','city','color','sim','region_code','photos','stock_quantity','device_condition','warranty','battery_health','cycles','cleanliness','box_included','charger_included','notes']::text[])
     or cardinality(p_fields) <> (select count(distinct k) from unnest(p_fields) as u(k))
     or char_length(p_note) > 500 then
    raise exception 'Select at least one valid, unique review field' using errcode = '22023';
  end if;
  update pg_temp.iraq_listings
    set status = 'rejected'
    where id = p_listing and status = 'pending'
    returning id into v_listing;
  if v_listing is null then
    raise exception 'Post is not pending' using errcode = 'P0001';
  end if;
  -- The existing status trigger generates the seller's notification with now().
  -- Both rows use the same transaction timestamp. Failure rolls both writes back.
  insert into pg_temp.iraq_review_feedback(listing_id,fields,note)
    values (v_listing,p_fields,nullif(btrim(p_note),''));
  return v_listing;
end;
$$;

revoke all on function pg_temp.iraq_reject_listing(uuid,text[],text) from public, anon, authenticated;
grant execute on function pg_temp.iraq_reject_listing(uuid,text[],text) to authenticated;


-- Seller correction: keep the same listing, shop, seller, contact details and photos
-- unless the relevant field was marked. The latest review ID prevents stale edits.
create function pg_temp.iraq_resubmit_listing(p_listing uuid, p_review uuid, p_changes jsonb)
returns uuid
language plpgsql
security invoker
set search_path = ''
as $$
declare
  uid uuid := pg_temp.iraq_uid();
  previous pg_temp.iraq_listings%rowtype;
  corrected pg_temp.iraq_listings%rowtype;
  review pg_temp.iraq_review_feedback%rowtype;
  allowed text[];
  ov record;
  nv record;
begin
  if uid is null or coalesce(pg_temp.iraq_jwt()->>'is_anonymous','false')='true' then
    raise exception 'Authentication required' using errcode='42501';
  end if;
  select * into previous from pg_temp.iraq_listings
    where id=p_listing and seller_id=uid and status='rejected' for update;
  if not found then raise exception 'Your returned listing was not found'; end if;
  if previous.kind='used' and previous.expires_at is not null and previous.expires_at<=now() then
    raise exception 'Listing has expired';
  end if;
  select * into review from pg_temp.iraq_review_feedback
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
      from pg_temp.iraq_variants v join pg_temp.iraq_models m on m.id=v.model_id where v.id=previous.variant_id;
    select v.ram_gb,v.storage_gb,v.model_id,m.brand_id into nv
      from pg_temp.iraq_variants v join pg_temp.iraq_models m on m.id=v.model_id where v.id=corrected.variant_id;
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
       or not exists(select 1 from pg_temp.iraq_shops s where s.id=previous.shop_id and s.owner_id=uid and s.approved and (not('city'=any(allowed)) or s.city=corrected.city)) then
      raise exception 'Invalid shop stock or city';
    end if;
  elsif corrected.device_condition is distinct from 'Used' then
    raise exception 'Used listings must stay used';
  end if;
  if 'photos'=any(allowed) and (
      coalesce(cardinality(corrected.photos),0) not between 1 and case when previous.kind='new' then 3 else 6 end
      or exists(select 1 from unnest(corrected.photos) as p(path)
         where path is null or split_part(path,'/',1)<>uid::text
           or not exists(select 1 from pg_temp.iraq_objects o where o.bucket_id='listing-images' and o.name=path and o.owner_id=uid::text))
    ) then raise exception 'Invalid listing photos'; end if;
  update pg_temp.iraq_listings set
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
revoke all on function pg_temp.iraq_resubmit_listing(uuid,uuid,jsonb) from public,anon,authenticated;
grant execute on function pg_temp.iraq_resubmit_listing(uuid,uuid,jsonb) to authenticated;


-- Apply the same "marked fields only" rule to direct Data API updates.
-- This guard is limited to non-admin owners of posts that have review feedback.
create function pg_temp.iraq_enforce_review_correction()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
declare
  review pg_temp.iraq_review_feedback%rowtype;
  allowed text[];
  ov record;
  nv record;
begin
  if pg_temp.iraq_uid() is null or old.seller_id is distinct from pg_temp.iraq_uid() or pg_temp.iraq_is_admin()
     or old.status not in ('rejected','pending') then
    return new;
  end if;
  select * into review from pg_temp.iraq_review_feedback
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
    select v.ram_gb,v.storage_gb,v.model_id,m.brand_id into ov from pg_temp.iraq_variants v join pg_temp.iraq_models m on m.id=v.model_id where v.id=old.variant_id;
    select v.ram_gb,v.storage_gb,v.model_id,m.brand_id into nv from pg_temp.iraq_variants v join pg_temp.iraq_models m on m.id=v.model_id where v.id=new.variant_id;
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
       or not exists(select 1 from pg_temp.iraq_shops s where s.id=new.shop_id and s.owner_id=pg_temp.iraq_uid() and s.approved and (not('city'=any(allowed)) or s.city=new.city)) then raise exception 'Invalid shop stock or city'; end if;
  elsif new.device_condition is distinct from 'Used' then raise exception 'Used listings must stay used'; end if;
  if new.photos is distinct from old.photos and (
    coalesce(cardinality(new.photos),0) not between 1 and case when new.kind='new' then 3 else 6 end
    or exists(select 1 from unnest(new.photos) as p(path) where path is null or split_part(path,'/',1)<>pg_temp.iraq_uid()::text
      or not exists(select 1 from pg_temp.iraq_objects o where o.bucket_id='listing-images' and o.name=path and o.owner_id=pg_temp.iraq_uid()::text))
  ) then raise exception 'Invalid listing photos'; end if;
  return new;
end;
$$;
revoke all on function pg_temp.iraq_enforce_review_correction() from public,anon,authenticated;
create trigger enforce_listing_review_correction
before update on pg_temp.iraq_listings
for each row execute function pg_temp.iraq_enforce_review_correction();

do $$ begin
 if has_function_privilege('anon','pg_temp.iraq_reject_listing(uuid,text[],text)','EXECUTE') or has_function_privilege('anon','pg_temp.iraq_resubmit_listing(uuid,uuid,jsonb)','EXECUTE') then raise exception 'Anonymous RPC grant is unsafe'; end if;
 if has_table_privilege('anon','pg_temp.iraq_review_feedback','SELECT') then raise exception 'Anonymous feedback grant is unsafe'; end if;
end $$;
set local role authenticated;
select set_config('iraqselltest.uid','bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',true);
do $$ begin
 begin perform pg_temp.iraq_reject_listing('11111111-1111-4111-8111-111111111111',array['currency'],null);raise exception 'Seller rejected a listing'; exception when insufficient_privilege then null; end;
end $$;
select set_config('iraqselltest.uid','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',true);
do $$ declare result uuid; begin
 begin perform pg_temp.iraq_reject_listing('11111111-1111-4111-8111-111111111111',array[]::text[],null);raise exception 'Empty review accepted'; exception when invalid_parameter_value then null; end;
 result:=pg_temp.iraq_reject_listing('11111111-1111-4111-8111-111111111111',array['currency'],null);
 if result<>'11111111-1111-4111-8111-111111111111' or not exists(select 1 from pg_temp.iraq_listings where id=result and status='rejected') then raise exception 'Rejection failed'; end if;
 if not exists(select 1 from pg_temp.iraq_review_feedback where listing_id=result and fields=array['currency'] and note is null) then raise exception 'Feedback missing'; end if;
 if not exists(select 1 from pg_temp.iraq_notifications n join pg_temp.iraq_review_feedback f on f.listing_id=n.listing_id and f.created_at=n.created_at where n.listing_id=result and n.event_type='listing_rejected' and n.recipient_id='bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb') then raise exception 'Notification missing'; end if;
 perform pg_temp.iraq_reject_listing('22222222-2222-4222-8222-222222222222',array['storage'],null);
end $$;
select set_config('iraqselltest.uid','cccccccc-cccc-4ccc-8ccc-cccccccccccc',true);
do $$ begin
 if exists(select 1 from pg_temp.iraq_review_feedback) then raise exception 'Other seller can read feedback'; end if;
 if exists(select 1 from pg_temp.iraq_listings) then raise exception 'Other seller can see rejected listings'; end if;
end $$;
select set_config('iraqselltest.uid','bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',true);
do $$ declare r uuid; s uuid; result uuid; begin
 select id into r from pg_temp.iraq_review_feedback where listing_id='11111111-1111-4111-8111-111111111111';
 if r is null then raise exception 'Seller cannot see own feedback'; end if;
 begin update pg_temp.iraq_listings set status='pending',price=1 where id='11111111-1111-4111-8111-111111111111';raise exception 'DIRECT_EXTRA_KEY_ACCEPTED' using errcode='XX001'; exception when raise_exception then null; end;
 begin perform pg_temp.iraq_resubmit_listing('11111111-1111-4111-8111-111111111111',r,'{"currency":"USD","price":1}');raise exception 'EXTRA_KEY_ACCEPTED' using errcode='XX001'; exception when raise_exception then null; end;
 begin perform pg_temp.iraq_resubmit_listing('11111111-1111-4111-8111-111111111111','99999999-9999-4999-8999-999999999999','{"currency":"USD"}');raise exception 'STALE_REVIEW_ACCEPTED' using errcode='XX001'; exception when raise_exception then null; end;
 result:=pg_temp.iraq_resubmit_listing('11111111-1111-4111-8111-111111111111',r,'{"currency":"USD"}');
 if result<>'11111111-1111-4111-8111-111111111111' or not exists(select 1 from pg_temp.iraq_listings where id=result and status='pending' and currency='USD' and price=700 and stock_quantity=2) then raise exception 'Correction failed'; end if;
 begin update pg_temp.iraq_listings set price=1 where id=result;raise exception 'PENDING_EDIT_BYPASS_ACCEPTED' using errcode='XX001'; exception when raise_exception then null; end;
 begin update pg_temp.iraq_listings set status='approved' where id=result;raise exception 'SELF_APPROVAL_ACCEPTED' using errcode='XX001'; exception when insufficient_privilege or raise_exception then null; end;
 select id into s from pg_temp.iraq_review_feedback where listing_id='22222222-2222-4222-8222-222222222222';
 begin perform pg_temp.iraq_resubmit_listing('22222222-2222-4222-8222-222222222222',s,'{"variant_id":3}');raise exception 'UNMARKED_RAM_ACCEPTED' using errcode='XX001'; exception when raise_exception then null; end;
 perform pg_temp.iraq_resubmit_listing('22222222-2222-4222-8222-222222222222',s,'{"variant_id":2}');
 if not exists(select 1 from pg_temp.iraq_listings where id='22222222-2222-4222-8222-222222222222' and status='pending' and variant_id=2) then raise exception 'Storage correction failed'; end if;
 update pg_temp.iraq_listings set status='sold',stock_quantity=0 where id='22222222-2222-4222-8222-222222222222';
 if not exists(select 1 from pg_temp.iraq_listings where id='22222222-2222-4222-8222-222222222222' and status='sold' and stock_quantity=0) then raise exception 'Mark sold regression'; end if;
end $$;
select set_config('iraqselltest.uid','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',true);
update pg_temp.iraq_listings set status='approved' where id='11111111-1111-4111-8111-111111111111' and status='pending';
do $$ begin if not exists(select 1 from pg_temp.iraq_notifications where listing_id='11111111-1111-4111-8111-111111111111' and event_type='listing_approved') then raise exception 'Approval notification missing'; end if; end $$;
reset role;
rollback;
select 'PASS: compiled draft RPCs with temp fixtures; authorization, field validation, rejection, feedback/notification, same-listing correction, stale review, direct API bypass, pending edit guard, mark sold and approved notification' as result, to_regclass('pg_temp.iraq_listings') is null and to_regclass('pg_temp.iraq_review_feedback') is null as temp_tables_removed;
