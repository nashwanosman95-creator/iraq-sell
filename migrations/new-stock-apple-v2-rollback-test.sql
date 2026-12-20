begin;
set local lock_timeout='3s';
set local statement_timeout='25s';
-- Run after applying new-stock-apple-v2.sql; all fixtures are rolled back.
insert into auth.users(id,aud,role,email,raw_app_meta_data,raw_user_meta_data,created_at,updated_at)
values('f1041700-0000-4200-8000-000000000098','authenticated','authenticated','iraqsell-stock-fixture-20261220@example.invalid','{}'::jsonb,'{}'::jsonb,now(),now());
insert into public.shops(id,owner_id,name,city,approved)
values('f1041700-0000-4200-8000-000000000097','f1041700-0000-4200-8000-000000000098','ROLLBACK STOCK FIXTURE','سلێمانی',true),
('f1041700-0000-4200-8000-000000000096','f1041700-0000-4200-8000-000000000098','ROLLBACK UNAPPROVED FIXTURE','سلێمانی',false);
insert into storage.objects(bucket_id,name,owner,owner_id,metadata)
values('listing-images','f1041700-0000-4200-8000-000000000098/stock-fixture.png','f1041700-0000-4200-8000-000000000098','f1041700-0000-4200-8000-000000000098','{"mimetype":"image/png","size":1}'::jsonb);
set local role authenticated;
select set_config('request.jwt.claim.sub','f1041700-0000-4200-8000-000000000098',true);
select set_config('request.jwt.claims','{"sub":"f1041700-0000-4200-8000-000000000098","role":"authenticated","is_anonymous":false}',true);
do $verify$
declare apple bigint; android bigint; shop uuid:='f1041700-0000-4200-8000-000000000097'; unapproved uuid:='f1041700-0000-4200-8000-000000000096'; photo text[]:=array['f1041700-0000-4200-8000-000000000098/stock-fixture.png']; x uuid; got public.listings%rowtype; passed int:=0;
begin
 select v.id into apple from public.variants v join public.models m on m.id=v.model_id join public.brands b on b.id=m.brand_id where b.name='Apple' limit 1;
 select v.id into android from public.variants v join public.models m on m.id=v.model_id join public.brands b on b.id=m.brand_id where b.name='Samsung' limit 1;
 if apple is null or android is null then raise exception 'Missing fixture catalog references'; end if;
 begin
  perform public.submit_shop_stock_v2(shop,apple,100000,'IQD',3,'CPO','black','1SIM',null,'fixture',photo,'+9647700000000',false);
  raise exception 'ASSERT missing region accepted';
 exception when others then if sqlerrm='Apple SIM and region code required' then passed:=passed+1; else raise; end if; end;
 begin
  perform public.submit_shop_stock_v2(shop,apple,100000,'IQD',3,'CPO','black',null,'ZA/A','fixture',photo,'+9647700000000',false);
  raise exception 'ASSERT missing SIM accepted';
 exception when others then if sqlerrm='Apple SIM and region code required' then passed:=passed+1; else raise; end if; end;
 begin
  perform public.submit_shop_stock_v2(shop,apple,100000,'IQD',3,'CPO','black','1SIM','ZA/A','fixture',array['f1041700-0000-4200-8000-000000000098/nonexistent.png'],'+9647700000000',false);
  raise exception 'ASSERT nonexistent photo accepted';
 exception when others then if sqlerrm='Invalid photos' then passed:=passed+1; else raise; end if; end;
 begin
  perform public.submit_shop_stock_v2(shop,android,100000,'IQD',3,'Box','black','1SIM','ZA/A','fixture',photo,'+9647700000000',false);
  raise exception 'ASSERT Android Apple fields accepted';
 exception when others then if sqlerrm='Unexpected Apple-specific fields' then passed:=passed+1; else raise; end if; end;
 begin
  perform public.submit_shop_stock_v2(shop,apple,100000,'IQD',0,'No Active','black','1SIM','ZA/A','fixture',photo,'+9647700000000',false);
  raise exception 'ASSERT zero quantity accepted';
 exception when others then if sqlerrm='Invalid price or quantity' then passed:=passed+1; else raise; end if; end;
 begin
  perform public.submit_shop_stock_v2(shop,apple,100000.5,'IQD',3,'No Active','black','1SIM','ZA/A','fixture',photo,'+9647700000000',false);
  raise exception 'ASSERT fractional IQD accepted';
 exception when others then if sqlerrm='Invalid IQD price' then passed:=passed+1; else raise; end if; end;
 begin
  perform public.submit_shop_stock_v2(unapproved,apple,100000,'IQD',3,'No Active','black','1SIM','ZA/A','fixture',photo,'+9647700000000',false);
  raise exception 'ASSERT unapproved shop accepted';
 exception when others then if sqlerrm='Approved shop required' then passed:=passed+1; else raise; end if; end;
 x:=public.submit_shop_stock_v2(shop,apple,100000,'IQD',3,'CPO','black','1SIM',' za/a ','fixture',photo,'+9647700000000',false);
 select * into got from public.listings where id=x;
 if got.id is null or got.region_code is distinct from 'ZA/A' or got.sim is distinct from '1SIM' or got.status is distinct from 'pending' or got.device_condition is distinct from 'CPO' or got.stock_quantity is distinct from 3 or got.price is distinct from 100000::numeric or got.shop_id is distinct from shop then raise exception 'ASSERT Apple stock mismatch'; end if;
 passed:=passed+1;
 x:=public.submit_shop_stock_v2(shop,android,100000,'IQD',2,'Box','black',null,null,'fixture',photo,'+9647700000000',false);
 select * into got from public.listings where id=x;
 if got.id is null or got.region_code is not null or got.sim is not null or got.status is distinct from 'pending' or got.device_condition is distinct from 'Box' or got.stock_quantity is distinct from 2 then raise exception 'ASSERT Android stock mismatch'; end if;
 passed:=passed+1;
 if passed<>9 then raise exception 'ASSERT test count'; end if;
end $verify$;
reset role;
rollback;