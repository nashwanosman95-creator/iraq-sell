# IRAQ SELL — checkpoint 2026-12-19 (Baghdad)
 
## Project rules (owner request)
- Only use the latest approved Kurd1 user design and Admin20 admin design; do not revert to/recreate older versions.
- Preserve all existing sections and prior work. Fix only the requested section and related functions necessary for consistency across user, admin, and database.
- Record every change, verify all affected sections, and maintain a recoverable version before publishing. Never report draft changes as deployed or tested end to end if they are not.
 
## Verified Git state before this record
- Repository: nashwanosman95-creator/iraq-sell
- Frozen approved branch: approved-2026-12-19 at 1b09bebd6c84d11f727730575720bc3cccf0024f.
- Working branch: review-fields-draft at bbe43cfe0931b4324e87e97a34bf502d37389530; 9 commits ahead, 0 behind the frozen branch.
- User app: kurd1-pilot.html (blob 939b8196cbc64b50803de5eb126d6bfdc0bc8068).
- Admin app: admin20.html (blob 55e9175c0c2e1ece6f9d1b268f8aef8b177fd3b8).
- Staged database draft: review-fields-draft.sql (blob 64da02495dd82f27731aaff33b1cfcaee5cc8f4d).
 
## Latest implemented changes on draft
- Real post review list and detail; clickable actual data fields, multiple marks, optional note.
- Specific model/memory, price, currency, colour, SIM, region, stock, photos, conditions and other applicable details.
- Review feedback in seller posts and notifications, targeted listing navigation; a proposed restricted RPC and feedback table.
- Prior draft changes for new/used selling and Apple variant fields remain preserved.
- Both HTML scripts passed syntax tests and targeted mocked unit tests. Local headless browser was unavailable; visual and live end-to-end verification remains pending.
 
## Supabase production state
- Project: rbposrervfienjdnjukz.
- Verified migration history: 19 entries, latest 20261218130717 shop_inventory_submission. Review feedback SQL has NOT been applied. This record does not copy or back up the actual database rows or Storage contents.
- Previously verified: pilot pagination and shop reading/saving. Previous outstanding items include approval toggle full testing, MFA enrollment, password recovery redirect, leaked password protection, and remaining admin modules.
 
## Next steps
1. Test the SQL on a safe test database and review access policies.
2. Test marking fields in Admin20, returning a test listing, and seeing the matching notification and fields in Kurd1; test failure and authorization cases. Retain frozen branch and do not modify production data before verification.
3. Confirm remaining seller correction/resubmission flow, then proceed to other admin modules; only publish after checks.
 
No user passwords or secret keys included.


## Follow-up checkpoint — seller correction/resubmission
- Source commit before this record: cfba24257ffbc49f82d9f69b42d1fc19a9efc022.
- Kurd1: seller opens the same returned listing from the review feedback, changes only the marked fields, and resubmits to pending. Catalog selection restricts unmarked brand/model/RAM/storage; replacing marked photos is optional.
- Admin20: shows previously marked fields and optional note when the seller resubmits, so the admin can check the corrections.
- Draft SQL: guarded security-invoker resubmission RPC checks current authenticated ownership, latest review ID, allowed field keys, catalog and photo constraints, listing state, and shop approval. Existing production RLS was not changed; direct existing seller edit permissions still require an end-to-end security review.
- Blob IDs: pilot 1d462d35cabca951361b895d0bb0952a4e7f3ce9; admin 626cca7b8967eee0c7917c3b8b3f515a5436a037; SQL 84e9dde5c8cca30ebf750e652aec5dabdfbe51e9.
- Verified syntax and mocked correction and rejection tests, including same listing ID, exact marked field payload, pending readback, and failure handling. No separate Supabase test branch currently exists; no production SQL or data was changed. Live database execution and browser end-to-end testing remain pending.


## Follow-up checkpoint — PostgreSQL fixture and review security
- Source commit: 7563d2b15084d322d0aed47050cd17f8b607227f. Draft SQL blob ae8769b1c4d31fdbd3fa1db7338f122e1c80ea0d.
- Supabase development branch creation did not succeed. Instead, the actual PostgreSQL engine executed a strictly isolated synthetic fixture using only temporary objects, adapted draft functions, simulated policies/identities, and an explicit ROLLBACK. The initial run found a dollar-quote syntax defect in the resubmission function; fixed before retesting.
- PASS: SQL/RPC compilation; anonymous grants blocked; an ordinary seller cannot reject; empty feedback rejected; correct recipient notification and exact feedback; other user cannot read rejected listing or feedback; stale review fails; unmarked field or RAM rejected; same listing is resubmitted to pending with only selected currency or storage changed; seller self-approval blocked; admin approval notification; sold path preserved.
- Added a narrowly scoped draft trigger: non-admin sellers with review feedback cannot bypass marked-field limits through direct Data API updates, cannot change a corrected pending listing before admin review, and may still mark sold without editing other data. Temporary fixture tests passed direct bypass, pending modification and sold path.
- Test script: review-fields-fixture-test.sql. Temporary fixture tables were verified removed; production review table, RPCs and guard are verified absent. No actual production listing, function, or policy was changed. The test uses simulated fixtures and identities, not the live application or actual production RLS/Storage integration. Browser and deployed end-to-end verification are outstanding.


## Production release checkpoint
- Owner requested continuing while explicitly preserving information across every section. Before release, preserved the previous main commit in checkpoint-2026-12-19-before-review-release (260856e90c0cbde90bfbd063ee8ef6d4e3cf15ae) and retained the older frozen approved design branch.
- Supabase migration 20261218224903 listing_review_feedback_and_seller_correction applied successfully, with transaction/lock timeout. Existing records and existing RLS policies were not deleted or overwritten; new feedback table, restrictive RLS, review RPCs and targeted correction trigger added.
- Before, immediately after, and after browser verification, exact row-content fingerprints and row counts matched across all 15 pre-existing public tables and 2 Storage metadata tables (17/17). Catalog: 18 brands, 121 models, 178 variants; 5 ads, 1 shop, 1 listing, 1 listing contact, 1 existing notification, 6 Storage objects, 2 buckets. This is preservation verification, not a complete retrievable DB or binary Storage backup. New review table is empty.
- Deployed RPC smoke checks passed under simulated authenticated non-admin/admin roles against nonexistent listings, rolled back; no actual listing changed. RLS and guard active; anonymous grants blocked. Security advisor reported one existing warning: leaked-password protection disabled (not changed in this release).
- Released only admin20.html and kurd1-pilot.html to main atomically via release-2026-12-19-review at f33068da3e7bd19d83025a96e5ece63efc52d896. All other main files unchanged. Published page source checked for new review/correction functions; Kurd1 loaded public catalog/prices, existing Nashwan Phone shop, and Admin20 displayed owner login.
- Live URLs: https://nashwanosman95-creator.github.io/iraq-sell/kurd1-pilot.html and https://nashwanosman95-creator.github.io/iraq-sell/admin20.html.
- Next: authenticated end-to-end test with a dedicated test post, not the existing real listing. Do not share passwords or touch unrelated sections. Keep all checkpoints.


## 2026-12-20 — deployed database workflow verification
- Main remains f33068da3e7bd19d83025a96e5ece63efc52d896; approved versions retained. No application code, production schema, or existing data edited during this verification.
- Ran two isolated, explicitly rolled-back transactions using real deployed RPCs, RLS policies and triggers, with synthetic, uncommitted identities, posts and stock metadata. Actual used submission, admin rejection, exact optional-note feedback, private seller notification, unauthorized-user isolation, direct and RPC unmarked-field rejection, same-ID correction, pending edit guard, self-approval denial, admin approval, five-day expiry and guest visibility all passed.
- Actual shop stock submission, review of stock quantity, rejection of zero quantity, correction of the same listing, preservation of price/currency/condition/region, admin approval and stock visibility to guests all passed. Storage metadata was synthetic and rolled back; physical upload and authenticated browser UI remain untested.
- Existing row content fingerprints and counts matched 19/19 tables before and after (all 16 public tables, 2 Storage metadata tables, auth.users); all synthetic users, posts, shop and metadata were rolled back. Existing records remain: 18 brands, 121 models, 178 variants, 5 ads, 1 shop, 1 listing, 1 auth user, 6 Storage objects.
- Next: authenticated browser UI flow with a deliberately designated test listing, followed by the remaining admin modules. No credentials stored or shared. This checkpoint is not a full database or binary storage backup.


## 2026-12-20 — public UI audit and two catalogue label corrections
- Owner asked to continue proactively, protecting every previously approved module. Tested public live brand/model filters, exact variant detail, Apple/Android used listing fields, used market empty state, shop directory and Nashwan Phone profile/tabs, and mixed Apple/Android comparison. No new post, account, image, price, contact or stock record was submitted. Actual authenticated UI and physical image upload remain blocked by the earlier declined permissions; guest preview and file selector controls are available. New stock correctly routes guests to sign-in.
- Confirmed price count represented 178 variants, not unique models, and used count represented posts. Comparison was incorrectly describing an absent official price as unavailable. Corrected only those two display expressions in kurd1-pilot.html. Used count now labels posts, price count labels variant types, and comparison uses existing rrpLabel helper. No changes to styling, approved structure, Admin20, or DB code/data.
- Backup ref checkpoint-2026-12-20-before-catalogue-labels preserves the exact prior main. Main commit 5dcd6685c03d8d564e5d39996a37b5b9a5fe53c5 (pilot blob 6789662f700c61e5f76adc0388830b22931850b4) contains exactly two changed lines in kurd1-pilot.html, verified by GitHub compare; Admin20 unchanged at 626cca7b8967eee0c7917c3b8b3f515a5436a037. Inline script compiles and isolated test fixtures passed both count labels and missing/known official price cases. Deployed browser observed preceding version immediately after commit, so GitHub Pages rollout verification still pending.
- Read-only DB audit: 18 brands, 121 catalog models (120 with at least one variant), 178 variants, 35 models missing images and 35 variants missing official prices, including four Apple models without photos and 15 Apple variants without official prices. One pre-existing new listing is rejected; do not modify or approve it as part of tests. Nashwan Phone contact buttons are disabled because contact data is not available to the public UI; do not fabricate data. Used Apple form has SIM, storage, battery health, cycle count but no region code field; review the existing submit RPC / moderation / correction flows before adding required region code without breaking prior posts. Next priority: complete authenticated test with permission, then validate missing catalog data with reliable sources and safely address used Apple region field.

- Subsequent browser verification after Pages rollout passed: default price count displays 178 variants; filtered iPhone 18 Pro Max displays four variants; mixed comparison displays `نرخ تۆمار نەکراوە` for missing official price and preserves existing POCO value; used market displays 0 posts. Live deployment confirmed.


## 2026-12-20 — used iPhone region and submission validation
- Added Apple-only region input and mandatory SIM/region checks to used posting, included SIM/region in the preview and public used row, and reused the existing shop canonical phone normalizer so Iraqi phone numbers with spaces/hyphens match the DB constraint. Android keeps its prior RAM/storage workflow, with Apple-only values cleared. No styling or other section changed. Admin20 already reads and renders region_code in Apple review; correction RPC already supports region_code. No Admin20 edits required.
- Added an additive security-invoker endpoint submit_used_listing_v2, migration 20261220184740 (add_used_listing_v2_apple_region_and_photo_validation), authenticated only, rejecting anonymous access, nonexistent uploaded image metadata/ownership, missing Apple region/SIM, and invalid submission data. Legacy RPC is intentionally retained to avoid breaking existing/cached clients; direct legacy submissions/RLS conditions need a separate compatibility/security hardening review. Binary image upload still needs authenticated browser authorization; metadata-only fixture is not proof of binary upload.
- Actual rolled-back test with synthetic auth and Storage metadata passed five assertions before and after deployment: required region, required SIM, fake photo rejected, Apple correct pending row with normalized region, Android correct pending row without Apple fields. All 19 table fingerprints/counts match exactly before migration and after deployed tests, including users and Storage; no real data changed. Synthetic entries rolled back, no actual images uploaded. JS syntax and mocked client Apple/Android/phone normalization tests passed. No new health alerts; prior leaked-password advisory and performance indexing notices remain unchanged.
- Before release preserved checkpoint-2026-12-20-before-used-region. Draft source/migration/test stored in used-apple-region-draft (test commit 0a128aa3723123ebce0b7381ab2fb198f225a87a). Published only pilot HTML in main e458f8b226fa32f34e5fcc9e2b4085c73bd42c1f, blob bbf583ee8c073f58dd92d75db7aea3e917148b93; GitHub comparison confirms six lines changed and no other file altered. Pages rollout and authenticated browser test pending. No existing listing was modified or published. Next: verify guest Apple/Android UI after Pages rollout; use authorized login/physical photo test; then separately verify real source data and missing catalog images/prices, enforce appropriate Apple new-stock validation, and review remaining admin workflows.

- Live Pages rollout subsequently verified: selecting Apple displays the region input, SIM options, battery and cycle fields; iPhone 18 Pro Max storage options are present, and entering ZA/A and 1SIM succeeds locally. Switching to Samsung clears and hides region/SIM and restores RAM and model-dependent storage. No form was submitted and no image was uploaded. Missing catalog data inventory is saved in catalogue-missing-data-2026-12-20.csv on review-fields-draft.


## 2026-12-20 — new stock validation and manufacturer photos (batch 1)
- Shop new-stock form now requires SIM plus nonblank region code for Apple; uppercases region, clears/disables Apple-only fields on Android, and checks whole IQD prices. Existing Box/No Active/CPO values, quantity, seller contact and pending moderation retained. Additive security-invoker authenticated-only submit_shop_stock_v2 wraps the existing atomic stock RPC to validate brand/SIM/region and IQD without breaking cached clients. Legacy submit_shop_stock and direct Data API paths remain for compatibility; comprehensive policy hardening must be reviewed separately. Migration 20261220185415 add_shop_stock_v2_apple_sim_region_validation.
- Actual rolled-back tests passed nine assertions before and after deployment: missing Apple SIM/region, fake image metadata, inappropriate Android Apple fields, zero quantity, fractional IQD, unapproved shop rejected; valid Apple CPO and Android Box stock preserved correct pending rows, region, price and quantity. All 19 table fingerprints/counts identical before and after. Metadata fixture was synthetic and rolled back, not an actual photo upload. JS compiled, five mocked submit cases and two field-visibility/requirement cases passed. Live guest new-stock route still requires sign-in; signed-in UI/binary upload remain unverified because earlier secure authorization was declined. Admin20 unchanged.
- Backup checkpoint-2026-12-20-before-new-stock-v2; draft code and migration/test stored in new-stock-apple-validation-draft, commit 808fff37b3e623636023db041792962ef81f5c91. Released pilot only to main 321b12c921f57b1f243657cef5b4edadee4930c7, blob a6544d74719e27bfcbe264bcaa07d5d86d710135, exactly three changed lines confirmed. No styling or unrelated flow changed.
- Manufacturer image batch: nine previously empty catalog image_url values filled from verified official manufacturer pages/CDNs; Apple iPhone 17 Pro, 17 Pro Max, 18 Pro, 18 Pro Max; TECNO SPARK Go 3; Nokia 105 4G (2024), Nokia G42 5G; vivo V70; Lenovo Tab M11. Verified click-through asset targets, guarded dry-run, migration 20261220185840 fill_nine_verified_manufacturer_catalogue_images. All nine images loaded with nonzero naturalWidth in the public website (Nokia 105 was verified in brand catalogue, not price cards because it has no price variant). Only empty image_url values changed. Existing populated model rows and all non-image model fields plus the other 18 tables matched fingerprints. Missing photos 35 → 26; missing official prices remain 35. All price/availability/seller data unchanged.
- Source inventory saved in catalogue-official-photos-batch1-2026-12-20.csv and guarded migration in migrations/catalogue-official-photos-batch1-2026-12-20.sql (review-fields-draft). Official partner retail prices observed conflicting even across page snapshots (iSTYLE) and store pricing in other regions/discounts is not Iraqi official RRP; do not write guessed or promotional prices as official. Research remaining 26 image sources and exact regional official prices separately. Existing health no alerts; leaked-password warning and existing performance notices remain. Actual account and binary image upload require secure user authorization; never bypass.
