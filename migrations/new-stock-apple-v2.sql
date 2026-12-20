-- Additive wrapper for the current client; preserves existing submission logic and legacy clients.
create function public.submit_shop_stock_v2(
 p_shop uuid, p_variant bigint, p_price numeric, p_currency text, p_stock integer,
 p_condition text, p_color text, p_sim text, p_region text, p_warranty text,
 p_photos text[], p_phone text, p_whatsapp boolean
) returns uuid language plpgsql security invoker set search_path = '' as $$
declare
 uid uuid := auth.uid();
 brand_name text;
 region_code_normalized text := nullif(upper(btrim(p_region)), '');
begin
 if uid is null or coalesce(auth.jwt()->>'is_anonymous','false')='true' then
   raise exception 'Authentication required';
 end if;
 if not exists(select 1 from public.shops where id=p_shop and owner_id=uid and approved=true) then
   raise exception 'Approved shop required';
 end if;
 select b.name into brand_name from public.variants v join public.models m on m.id=v.model_id
   join public.brands b on b.id=m.brand_id where v.id=p_variant;
 if brand_name is null then raise exception 'Invalid variant'; end if;
 if brand_name='Apple' and (p_sim is null or p_sim not in ('1SIM','2SIM','eSIM')
     or region_code_normalized is null or length(region_code_normalized)>60) then
   raise exception 'Apple SIM and region code required';
 end if;
 if brand_name<>'Apple' and (p_sim is not null or region_code_normalized is not null) then
   raise exception 'Unexpected Apple-specific fields';
 end if;
 if p_currency='IQD' and p_price<>trunc(p_price) then raise exception 'Invalid IQD price'; end if;
 -- Existing endpoint verifies shop, price, stock, status, owner-uploaded photos and contact then inserts atomically.
 return public.submit_shop_stock(p_shop,p_variant,p_price,p_currency,p_stock,p_condition,p_color,
   p_sim,region_code_normalized,p_warranty,p_photos,p_phone,p_whatsapp);
end $$;
revoke all on function public.submit_shop_stock_v2(uuid,bigint,numeric,text,integer,text,text,text,text,text,text[],text,boolean) from public, anon;
grant execute on function public.submit_shop_stock_v2(uuid,bigint,numeric,text,integer,text,text,text,text,text,text[],text,boolean) to authenticated;
