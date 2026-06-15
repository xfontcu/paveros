# BACKEND INTEGRATION EXPERT INTERROGATION — 100 Questions
## PaverBD/PaverOS Component CRUD System & API Architecture

**System Under Test:** FastAPI backend (1,458+ endpoints, 106+ route files, 827 SQL Server tables, 56 schemas)  
**Focus Areas:** Component CRUD (dies.py, components.py, component_creation.py), API contracts, reliability, transaction handling, error handling, data consistency  
**Date:** 2026-06-15  
**Interrogator:** Backend Architecture & Reliability Expert  

---

## SECTION A: REST API DESIGN & COMPLIANCE (Q1–15)

**Q1**: What HTTP status codes are returned for component operations (POST/PUT/DELETE), and are they compliant with RFC 7231? Specifically, does POST /components return 201 Created with Location header?

**Q2**: Are API endpoints versioned (e.g., /v1/, /v2/)? If not, how is backward compatibility maintained when breaking schema changes occur (e.g., adding required fields to component_def)?

**Q3**: For GET /components, does the API support standard pagination parameters (limit, offset, page, page_size)? What are the hard limits (max results per page) and defaults?

**Q4**: Are response schemas for component endpoints documented in OpenAPI/Swagger format? Can clients auto-generate SDK stubs from an OpenAPI spec?

**Q5**: What is the content negotiation strategy? Does the API support both application/json and application/x-www-form-urlencoded for POST requests? Are there charset requirements?

**Q6**: For component UPDATEs (PUT/PATCH), is the HTTP method semantics correct? Does PUT replace the entire resource, and PATCH apply partial updates? Or are both implemented the same?

**Q7**: Are component endpoint responses idempotent where required? For example, if POST /components/{id}/lock is called twice, does the second call succeed with 200 instead of 409?

**Q8**: How are deprecated endpoints handled? Is there a sunset header (RFC 8594) or deprecation notice in responses?

**Q9**: Does the API support If-None-Match / ETag for caching component data? Is the ETag value deterministic (same component state = same ETag)?

**Q10**: For bulk operations (e.g., POST /components/bulk-create), what happens if 1 of 100 components fails validation? Does the entire batch rollback, or are partial successes recorded?

**Q11**: Are component endpoint responses wrapped in a standard envelope (e.g., `{"data": {...}, "meta": {...}}`), or bare JSON objects? Is this consistent across all 39 component endpoints?

**Q12**: What is the maximum request body size (Content-Length) for component uploads or batch operations? Is there an explicit check before parsing JSON?

**Q13**: Are component API responses gzipped for payloads >1 KB? Does the API honor Accept-Encoding headers?

**Q14**: For component filtering/search, what query parameter formats are supported (e.g., ?position_code=A001, ?position_code__like=A*, ?position_code__in=A001,A002)?

**Q15**: Does the API support CORS preflight (OPTIONS) requests? Are CORS origin checks performed server-side, or configured statically?

---

## SECTION B: REQUEST/RESPONSE SCHEMA VALIDATION (Q16–30)

**Q16**: For POST /components (create), are all required fields validated before DB insert? What happens if `position_code` is null, empty, or exceeds 4 characters?

**Q17**: The schema shows `position_code: [A-Z0-9][0-9]{3}` regex. Is this enforced at HTTP request validation layer (Pydantic) OR only in the database CHECK constraint?

**Q18**: For `revision_code`, the schema allows "00"–"99". Does the API prevent invalid values like "AA" or "-1"? Is this validated before DB access?

**Q19**: Component category is an enum (PUNCH, DIE, SPRING, etc.). What happens if a client submits `component_category: "INVALID"`? 400 Bad Request? 422 Unprocessable Entity?

**Q20**: For component monetary fields (unit_cost_eur), does the API accept Decimal, float, or string? Is there a maximum precision (e.g., 2 decimal places for EUR)?

**Q21**: The schema has optional fields like `coating_id`, `supplier_id`. If submitted as null, does the API silently ignore them, set DB column to NULL, or reject with 400?

**Q22**: For component timestamps (created_at, modified_at), are these set server-side (UTC) or client-provided? Can a client submit created_at: "2099-12-31T23:59:59Z"?

**Q23**: Does the API validate ForeignKey references before insert? For example, if POST /components submits `material_id: "ffffffff-ffff-ffff-ffff-ffffffffffff"` (non-existent), does the backend check material.id exists, or does SQL constraint violation occur?

**Q24**: For component UUID fields (id, die_id, material_id), does the API auto-generate UUIDs (v4) server-side, or accept client-provided values?

**Q25**: Component schema has `instances_count: int` and `stock_current: int` as response fields. These are computed (denormalized counts). Are they calculated fresh per request, or cached? How is cache invalidation handled?

**Q26**: For decimal fields (nominal_length_mm, min_safe_length_mm), what is the precision? If a client submits 123.123456789 mm, is it truncated, rounded, or rejected?

**Q27**: Does the request validation distinguish between client errors (400) and validation failures (422)? For example, invalid JSON = 400; valid JSON but semantically invalid (e.g., max_regrind_cycles=-5) = 422?

**Q28**: Are response schemas different for GET vs POST/PUT? For example, does GET /components/{id} return `grinding_allowance_mm` but POST /components does not accept it (read-only)?

**Q29**: For list endpoints (GET /components), are filter parameters validated? If a client sends `?unknown_field=value`, is it silently ignored or does the API return 400?

**Q30**: Does the API support conditional requests? For example, if a component was last modified at 2026-06-15 10:00:00, and client sends If-Modified-Since: 2026-06-15 09:00:00, does the API return 304 Not Modified or 200 OK?

---

## SECTION C: ERROR RESPONSE CODES & FORMATS (Q31–45)

**Q31**: What is the error response format? Is it `{"code": "...", "message": "..."}` or `{"error": {...}}` or `{"errors": [...]}`? Is it consistent across all endpoints?

**Q32**: For component creation failure, what specific error codes are returned?
- Invalid position_code format → 400 Bad Request?
- Duplicate die_id + position_code → 409 Conflict?
- Material reference not found → 422 Unprocessable Entity?

**Q33**: If POST /components fails midway (e.g., INSERT succeeds but UPDATE related_table fails), is the INSERT rolled back? Or is the component created in a "degraded" state?

**Q34**: For PUT /components/{id} where id does not exist, does the API return 404 Not Found? Or 201 Created (create-if-not-exists semantics)?

**Q35**: If a DELETE /components/{id} succeeds but the response is lost (client timeout), is the request idempotent? Does a second DELETE /components/{id} return 200 OK (already deleted) or 404 Not Found?

**Q36**: What error response is returned if RLS (Row-Level Security) denies access? For example, user from company_id=100 tries to modify component for company_id=200. Is it 403 Forbidden or 404 Not Found (information hiding)?

**Q37**: For component endpoints requiring approval workflow (e.g., approve an ECO), if approval_required=true but user lacks permission, is the error 403 Forbidden or 422 Unprocessable Entity?

**Q38**: Are error messages user-friendly or technical? For example, "Duplicate position code A001" vs "Unique constraint violation on (die_id, position_code)"?

**Q39**: If a component operation fails due to database deadlock, what error code is returned? 503 Service Unavailable? 500 Internal Server Error? Is there automatic retry?

**Q40**: For file upload endpoints (e.g., component geometry upload), are errors coded separately? For example, unsupported file format → 415 Unsupported Media Type?

**Q41**: Does the API validate authentication/authorization BEFORE processing request body? Or does it validate body first, then auth (security risk)?

**Q42**: If a client sends malformed JSON (syntax error), what is the response? 400 Bad Request with body describing the JSON error?

**Q43**: For rate-limited endpoints (POST /components/bulk-create), when the limit is exceeded, does the API return 429 Too Many Requests? Does it include Retry-After header?

**Q44**: If component operation triggers an async task (e.g., image processing), does the API return 202 Accepted with a Location header to poll status? Or 201 Created with immediate result?

**Q45**: Are error responses sanitized to avoid leaking internal implementation details? For example, SQL Server-specific errors like "Msg 2627" should not appear in client responses.

---

## SECTION D: RATE LIMITING & THROTTLING (Q46–55)

**Q46**: Is rate limiting implemented globally (per IP) or per user (authenticated requests)? What are the limits for component endpoints?

**Q47**: For GET endpoints, what is the rate limit? Can a client hammer GET /components 1000x/second indefinitely?

**Q48**: For POST endpoints (create, bulk operations), what is the rate limit? Is it per user, per IP, per API key?

**Q49**: Are rate limits applied uniformly, or are they different for different endpoints? For example, is bulk-create more restricted than single create?

**Q50**: When a rate limit is exceeded, what headers are returned? X-RateLimit-Limit, X-RateLimit-Remaining, X-RateLimit-Reset? Are they ISO8601 timestamps or Unix timestamps?

**Q51**: If a user is near the rate limit, does the API provide a warning? Or do they discover the limit only after hitting it?

**Q52**: Is there a way to request higher rate limits for legitimate use cases (e.g., data migration, bulk import)?

**Q53**: Are rate limits reset at fixed times (midnight UTC) or sliding windows (last 60 seconds)? If a user uses 50 requests from 23:50–23:59, are those 50 requests still counted after 00:00?

**Q54**: If a component operation is expensive (e.g., bulk geometric analysis), is it rate-limited separately? Or does it count as 1 request regardless of computational cost?

**Q55**: Does the API implement circuit breaker / backoff for downstream dependencies (Ollama, SQL Server)? If Ollama is slow, does the API auto-limit requests to prevent cascading failure?

---

## SECTION E: DATA VALIDATION & CONSTRAINTS (Q56–70)

**Q56**: For component position_code (unique per die), is the uniqueness constraint enforced at:
- Pydantic schema validation (client-side check)?
- Business logic layer (before DB)?
- Database unique constraint?
- All three?

**Q57**: If two concurrent requests POST /components with the same (die_id, position_code), which one succeeds? Does the second get 409 Conflict? Or does both succeed (race condition)?

**Q58**: The schema shows `min_stock_level` and `reorder_quantity` as integers ≥0. Does the API validate that reorder_quantity ≥ min_stock_level? Or is that a business rule in the frontend?

**Q59**: For component length fields (nominal_length_mm, minimum_safe_length_mm), does the API validate that minimum_safe_length_mm ≤ nominal_length_mm?

**Q60**: Component max_regrind_cycles is optional. If submitted as 0, does the API interpret it as "unlimited" or "no grinding allowed"?

**Q61**: The component schema includes IATF audit fields (tolerance_plus_um, tolerance_minus_um). Are these validated against ISO standards? For example, is tolerance_plus_um required to be ≤ nominal_value?

**Q62**: For Kraljic position (apalancamiento, estrategico, cuello_botella, rutinario), does the API validate that supply_risk_score and profit_impact_score are consistent with the position? E.g., estrategico should have high scores.

**Q63**: Conflict minerals status has enum: smelter_verified, pending, exempt, not_applicable. Does the API validate that only smelter_verified components can be used in production? Or is that a downstream check?

**Q64**: Component MTBF and MTTR (reliability fields) are optional. If one is submitted, is the other required? Or can a component have MTBF but no MTTR?

**Q65**: For the PCF carbon field (pcf_carbon_kg_cradle_to_gate), does the API validate that recycled_content_pct + virgin_content_pct = 100%? Or does it allow for measurement error margins?

**Q66**: Are component enum fields case-sensitive? For example, does `component_category: "Punch"` (title-case) get accepted or rejected?

**Q67**: For component timestamps, are they stored in UTC in the database, but returned in user's local timezone in API responses?

**Q68**: Component supplier_ref is a string. Is there validation that it matches the supplier's naming convention? Or is it free-form?

**Q69**: Does the API support bulk validation? For example, POST /components/validate to check 100 component JSON objects without inserting them?

**Q70**: For component updates (PUT /components/{id}), does the API support partial updates (PATCH semantics)? Can a client send just `{"unit_cost_eur": 50}` without specifying other fields?

---

## SECTION F: TRANSACTION HANDLING & ATOMICITY (Q71–80)

**Q71**: Is component creation a single atomic transaction? Or are there multiple DB operations (INSERT component_def, INSERT stock_movement, UPDATE related_tables)?

**Q72**: If POST /components succeeds, but generating the audit log fails, is the entire operation rolled back? Or is the component created without audit trail?

**Q73**: For component update (PUT /components/{id}), if the update involves modifying both the component definition AND related stock levels, are all changes atomic? Or can partial updates occur?

**Q74**: If component creation triggers a business process (e.g., send approval email), and the email fails, is the component creation rolled back?

**Q75**: Does the component CRUD API support multi-record transactions? For example, POST /components/bulk-create with 100 records — if record 50 fails, are records 1–49 rolled back?

**Q76**: For DELETE /components/{id}, does the API check for foreign key dependencies (component_instances, stock_movements)? What happens if a component is in use?
- Reject with 409 Conflict?
- Soft-delete (mark as deleted)?
- Cascade-delete all dependents?

**Q77**: Component updates (PUT /components/{id}) may trigger downstream updates (recalculate stock, update safety checks). Are all these changes applied in a single transaction?

**Q78**: If a component operation fails mid-transaction, what is the cleanup strategy? Does the API automatically rollback, or can zombie records remain in DB?

**Q79**: Are transactions isolated at SQL isolation level READ UNCOMMITTED, READ COMMITTED, REPEATABLE READ, or SERIALIZABLE? What is the impact on concurrent component operations?

**Q80**: Does the API support pessimistic locking (row-level locks) or optimistic locking (version numbers) for concurrent component updates?

---

## SECTION G: AUTHORIZATION & ROW-LEVEL SECURITY (Q81–90)

**Q81**: Component endpoints are subject to RLS by company_id. How is company_id enforced?
- Extracted from JWT token?
- From SESSION_CONTEXT('company_id')?
- From query parameter (client-provided)?

**Q82**: If a user from company_id=100 tries to GET /components?die_id=999 where die_id=999 belongs to company_id=200, what happens?
- 404 Not Found (information hiding)?
- 403 Forbidden (explicit denial)?
- Empty result set (transparent filtering)?

**Q83**: For component creation, does the API validate that the die_id belongs to the user's company? Or can a user create components for any die?

**Q84**: Are there special roles that bypass RLS? For example, can an admin user (security_level=5) view components across all companies?

**Q85**: Component endpoints may trigger operations in other schemas (commercial, quality, maintenance). Do RLS filters cascade through these schemas?

**Q86**: If a component is approved/locked, what authorization level is required to unlock it? Is it owner-only, manager-only, or anyone?

**Q87**: For component delete operations, is there explicit authorization check? Can a user delete components they don't own?

**Q88**: How is the security_level parameter used in component endpoints? Are certain operations (e.g., modify safety specs) restricted to security_level ≥3?

**Q89**: If a component operation requires multi-step approval (e.g., engineer → manager → director), does the API enforce step ordering? Or can approvals occur out of sequence?

**Q90**: For component API keys or service-to-service authentication, is there granular ACL? Can a service account read components but not create?

---

## SECTION H: AUDIT & COMPLIANCE LOGGING (Q91–100)

**Q91**: Every component CRUD operation should be logged in audit_ledger. What fields are captured?
- User ID, timestamp, old value, new value, operation type?
- Is the audit log immutable (append-only)?

**Q92**: Are component operations logged synchronously (blocking) or asynchronously (fire-and-forget)? If async and the log fails, is the component operation rolled back?

**Q93**: Does the API log failed authentication/authorization attempts on component endpoints? Is failed access logged differently than failed data validation?

**Q94**: For GDPR compliance, can a user request all component data related to their employee ID? Does the API have a data export endpoint?

**Q95**: If a component is deleted, is it soft-deleted (flagged deleted_at) or hard-deleted (removed from DB)? Can deleted components be recovered?

**Q96**: Component operations may trigger RLS policy evaluation (V660 compliance). Is each policy evaluation logged for audit?

**Q97**: For component imports/exports, are they logged with file checksums for integrity verification?

**Q98**: Does the API track data lineage for components? For example, if a component's unit_cost was changed, can the API trace which user changed it and when?

**Q99**: Are component API responses logged for compliance audits? Or is logging limited to request metadata (user, IP, timestamp)?

**Q100**: If component data is anonymized for GDPR, is the anonymization action logged separately? Can the API prove that PII was removed?

---

## SCORING CRITERIA

### Production-Grade Readiness Checklist

**Score each section (A–H) on a 5-point scale:**

- **5 = Excellent** → Comprehensive implementation, well-documented, tested
- **4 = Good** → Mostly implemented, minor gaps
- **3 = Fair** → Partial implementation, significant gaps
- **2 = Poor** → Minimal implementation, major risks
- **1 = Critical** → Not implemented, security/reliability risk

### Aggregate Score Interpretation

- **A–C (90–100):** Production-ready, meets enterprise standards
- **B (80–89):** Ready with documented exceptions
- **C (70–79):** Ready with known risks and mitigation
- **D (60–69):** Not production-ready without remediation
- **F (<60):** Unsafe for production use

---

## EXPECTED ANSWERS (Enterprise-Grade Backend)

### Q1–15: REST API Design
- **Expected:** All endpoints return correct HTTP status codes per RFC 7231; OpenAPI docs available; pagination limits enforced; ETag/caching support; idempotent operations where required.

### Q16–30: Schema Validation
- **Expected:** All validation at HTTP layer (Pydantic); FK references checked before insert; UUIDs generated server-side; computed fields cached with invalidation strategy; response schemas versioned.

### Q31–45: Error Responses
- **Expected:** Consistent error envelope; user-friendly messages; distinct error codes for different failures; rate limit headers; graceful handling of transient errors.

### Q46–55: Rate Limiting
- **Expected:** Per-user rate limits; sliding window; Retry-After headers; circuit breaker for dependencies; documented limits per endpoint.

### Q56–70: Data Validation
- **Expected:** Constraints enforced at all layers; uniqueness checked before insert; enum validation; cross-field validation (min ≤ max); case-insensitive enums.

### Q71–80: Transactions
- **Expected:** All operations atomic; rollback on partial failure; foreign key checks before delete; optimistic or pessimistic locking for concurrency; single transaction per operation.

### Q81–90: Authorization
- **Expected:** RLS enforced consistently; company_id from token, not query param; cascade through related schemas; multi-step approvals ordered; granular ACL for service accounts.

### Q91–100: Audit & Compliance
- **Expected:** All operations logged to immutable audit_ledger; async logging with fallback; GDPR export/anonymization endpoints; lineage tracking; policy evaluation logged.

---

## HOW TO USE THIS INTERROGATION

1. **For Backend Developers:** Use as a checklist during implementation. Score your answers; aim for 4–5 on all sections.
2. **For QA/Testing:** Generate test cases from each question. Test for both happy path and error conditions.
3. **For Security Review:** Focus on Sections D, G, H. Score these 4+; others can be 3+ for production.
4. **For Compliance Audit:** Focus on Sections H. Ensure comprehensive logging and traceability.
5. **For API Documentation:** Generate OpenAPI examples from question responses.

---

**Next Step:** Provide detailed answers to all 100 questions, with evidence (code snippets, config files, test results) for each.
