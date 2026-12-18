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
