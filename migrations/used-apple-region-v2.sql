-- Additive endpoint: keep the legacy endpoint intact while the approved client rolls out.
-- No table alteration, historical row update, or change to existing review/expiry triggers.
create function public.submit_used_listing_v2(
  p_variant bigint, p_price numeric, p_currency text, p_city text, p_color text,
  p_sim text, p_region text, p_battery integer, p_cycles integer, p_cleanliness integer,
  p_box boolean, p_charger boolean, p_notes text, p_photos text[], p_phone text, p_whatsapp boolean
) returns uuid language plpgsql security invoker set search_path = '' as $$
declare
  v_uid uuid := auth.uid();
  v_id uuid := gen_random_uuid();
  v_brand text;
  v_region text := nullif(upper(btrim(p_region)), '');
begin
  if v_uid is null or coalesce(auth.jwt()->>'is_anonymous','false')='true' then
    raise exception 'Authentication required';
  end if;
  select b.name into v_brand
    from public.variants v join public.models m on m.id=v.model_id
      join public.brands b on b.id=m.brand_id where v.id=p_variant;
  if v_brand is null then raise exception 'Invalid variant'; end if;
  if v_brand='Apple' and (p_sim is null or p_sim not in ('1SIM','2SIM','eSIM') or v_region is null or length(v_region)>60) then
    raise exception 'Apple SIM and region code required';
  end if;
  if v_brand<>'Apple' and (p_sim is not null or v_region is not null) then raise exception 'Unexpected Apple-specific fields'; end if;
  if p_price is null or p_price<=0 or p_price>1000000000 or p_currency is null or p_currency not in ('IQD','USD')
     or (p_currency='IQD' and p_price<>trunc(p_price)) or nullif(btrim(p_city),'') is null
     or length(coalesce(p_color,''))>60 or length(coalesce(p_notes,''))>1000
     or p_phone is null or p_phone !~ '^\+[1-9][0-9]{7,14}$' then
    raise exception 'Invalid listing details';
  end if;
  if coalesce(cardinality(p_photos),0) not between 1 and 6
     or exists(select 1 from unnest(p_photos) as p(path) where path is null or split_part(path,'/',1)<>v_uid::text
         or not exists(select 1 from storage.objects o where o.bucket_id='listing-images' and o.name=p.path and o.owner_id=v_uid::text)) then
    raise exception 'Invalid photos';
  end if;
  insert into public.listings(id,seller_id,variant_id,kind,price,currency,city,color,sim,region_code,battery_health,cycles,cleanliness,box_included,charger_included,notes,photos,status,device_condition)
    values(v_id,v_uid,p_variant,'used',p_price,p_currency,p_city,p_color,p_sim,v_region,p_battery,p_cycles,p_cleanliness,p_box,p_charger,p_notes,p_photos,'pending','Used');
  insert into public.listing_contacts(listing_id,phone,whatsapp_consent,phone_display_consent)
    values(v_id,p_phone,coalesce(p_whatsapp,false),true);
  return v_id;
end $$;
revoke all on function public.submit_used_listing_v2(bigint,numeric,text,text,text,text,text,integer,integer,integer,boolean,boolean,text,text[],text,boolean) from public,anon;
grant execute on function public.submit_used_listing_v2(bigint,numeric,text,text,text,text,text,integer,integer,integer,boolean,boolean,text,text[],text,boolean) to authenticated;
