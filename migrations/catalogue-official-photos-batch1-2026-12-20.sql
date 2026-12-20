-- Manufacturer product-image URLs. Fill missing image_url only; never overwrite prior assets.
do $catalogue_images$
declare changed int;
begin
  with verified(brand_name,model_name,asset_url) as (values
  ('Apple','iPhone 17 Pro','https://cdsassets.apple.com/live/7WUAS350/images/iphone/iphone-17-pro-colors.png'),
  ('Apple','iPhone 17 Pro Max','https://cdsassets.apple.com/live/7WUAS350/images/iphone/iphone-17-pro-max-colors.png'),
  ('Apple','iPhone 18 Pro','https://cdsassets.apple.com/live/7WUAS350/images/tech-specs/iphone-18-pro.png'),
  ('Apple','iPhone 18 Pro Max','https://cdsassets.apple.com/live/7WUAS350/images/tech-specs/iphone-18-pro-max.png'),
  ('TECNO','SPARK Go 3','https://d13pvy8xd75yde.cloudfront.net/global/sparkgo3-pop20/800%2A800/KN3-%E9%92%9B%E8%89%B2.png'),
  ('Nokia','Nokia 105 4G (2024)','https://www.hmd.com/cdn/images/nsyec4mj/production/c24349edecaf7db8b146956a3ee6f0b5676851a2-942x2400.webp?fm=webp&h=499&q=80&w=195'),
  ('Nokia','Nokia G42 5G','https://www.hmd.com/cdn/images/nsyec4mj/production/39562208acd349aaa0aa1cd58ee355437e427d6a-1107x2400.webp?fm=webp&h=424&q=80&w=195'),
  ('vivo','V70','https://asia-exstatic-vivofs.vivo.com/PSee2l50xoirPK7y/1780923079638/7e65ef49030b5c51280c8906ed1616f0.png'),
  ('Lenovo','Tab M11','https://p3-ofp.static.pub/fes/cms/2025/11/24/lkw33o351bo2db49leg88xeb9m8vr7944410.png?height=584&width=584')
  )
  update public.models m set image_url=v.asset_url
   from verified v join public.brands b on b.name=v.brand_name
   where m.brand_id=b.id and m.name=v.model_name
     and nullif(btrim(m.image_url),'') is null;
  get diagnostics changed=row_count;
  if changed<>9 then raise exception 'Expected 9 missing catalog image records, updated %; transaction cancelled',changed; end if;
end $catalogue_images$;