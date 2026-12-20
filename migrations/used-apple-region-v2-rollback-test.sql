begin;
set local lock_timeout='3s';
set local statement_timeout='25s';
-- Run only after deploying used-apple-region-v2.sql; all fixture writes are rolled back.
insert into auth.users(id,aud,role,email,raw_app_meta_data,raw_user_meta_data,created_at,updated_at)
values('f1041700-0000-4200-8000-000000000099','authenticated','authenticated','iraqsell-region-fixture-20261220@example.invalid','{}'::jsonb,'{}'::jsonb,now(),now());
insert into storage.objects(bucket_id,name,owner,owner_id,metadata)
values('listing-images','f1041700-0000-4200-8000-000000000099/region-fixture.png','f1041700-0000-4200-8000-000000000099','f1041700-0000-4200-8000-000000000099','{"mimetype":"image/png","size":1}'::jsonb);
set local role authenticated;
select set_config('request.jwt.claim.sub','f1041700-0000-4200-8000-000000000099',true);
select set_config('request.jwt.claims','{"sub":"f1041700-0000-4200-8000-000000000099","role":"authenticated","is_anonymous":false}',true);
do $verify$
declare apple bigint; android bigint; photo text[]:=array['f1041700-0000-4200-8000-000000000099/region-fixture.png']; x uuid; got public.listings%rowtype; passed int:=0;
begin
 select v.id into apple from public.variants v join public.models m on m.id=v.model_id join public.brands b on b.id=m.brand_id where b.name='Apple' limit 1;
 select v.id into android from public.variants v join public.models m on m.id=v.model_id join public.brands b on b.id=m.brand_id where b.name='Samsung' limit 1;
 if apple is null or android is null then raise exception 'Missing test catalog references'; end if;
 begin
  perform public.submit_used_listing_v2(apple,100000,'IQD','سلێمانی','black','1SIM',null,90,10,95,true,false,'fixture',photo,'+9647700000000',false);
  raise exception 'ASSERT missing region accepted';
 exception when others then if sqlerrm='Apple SIM and region code required' then passed:=passed+1; else raise; end if; end;
 begin
  perform public.submit_used_listing_v2(apple,100000,'IQD','سلێمانی','black',null,'ZA/A',90,10,95,true,false,'fixture',photo,'+9647700000000',false);
  raise exception 'ASSERT missing SIM accepted';
 exception when others then if sqlerrm='Apple SIM and region code required' then passed:=passed+1; else raise; end if; end;
 begin
  perform public.submit_used_listing_v2(apple,100000,'IQD','سلێمانی','black','1SIM','ZA/A',90,10,95,true,false,'fixture',array['f1041700-0000-4200-8000-000000000099/not-uploaded.png'],'+9647700000000',false);
  raise exception 'ASSERT fake photo path accepted';
 exception when others then if sqlerrm='Invalid photos' then passed:=passed+1; else raise; end if; end;
 x:=public.submit_used_listing_v2(apple,100000,'IQD','سلێمانی','black','1SIM',' za/a ',90,10,95,true,false,'fixture',photo,'+9647700000000',false);
 select * into got from public.listings where id=x;
 if got.id is null or got.region_code is distinct from 'ZA/A' or got.sim is distinct from '1SIM' or got.status is distinct from 'pending' or got.device_condition is distinct from 'Used' then raise exception 'ASSERT Apple fields not stored'; end if;
 passed:=passed+1;
 x:=public.submit_used_listing_v2(android,100000,'IQD','سلێمانی','black',null,null,null,null,95,true,false,'fixture',photo,'+9647700000000',false);
 select * into got from public.listings where id=x;
 if got.id is null or got.region_code is not null or got.sim is not null or got.status is distinct from 'pending' then raise exception 'ASSERT Android listing changed'; end if;
 passed:=passed+1;
 if passed<>5 then raise exception 'ASSERT test count'; end if;
end $verify$;
reset role;
rollback;