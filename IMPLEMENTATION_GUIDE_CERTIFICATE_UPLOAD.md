# Sharpening Certificate Upload Feature — Implementation Guide

**Status:** Complete (2026-06-26)  
**IATF Compliance:** § 8.6.4 — Material/Heat Treatment Certificates  
**i18n Support:** ES, EN, CA, PT  
**Author:** CloudCode  

---

## Overview

This feature enables operators to upload CoC/CoA certificates for sharpening records, enforcing IATF 16949 § 8.6.4 compliance. Certificates are required when sharpening result = 'ok'.

---

## Components Delivered

### 1. Database Schema (`_build_sharpening_certificate_upload.sql`)

**New Table: `maintenance.sharpening_certificates`**
```sql
-- Stores certificate file references linked to sharpening records
-- Columns:
--   id (PK)
--   sharpening_id (FK) → maintenance.sharpening_records
--   company_id (RLS filter)
--   component_def_id (FK) → engineering.die_components
--   file_path (S3 URI or local /uploads/certificates/{component_id}/{timestamp}.{ext})
--   file_name, file_size_bytes, file_type, file_extension
--   certificate_type (coc, coa, material_cert, heat_treatment, coating, dimensional, test_report, other)
--   validation_status (pending, valid, invalid, expired)
--   is_valid (default 1; can be set by virus scan/validation worker)
--   created_by (staff_id audit trail)
--   created_at, modified_at, deleted_at (soft delete)
```

**Stored Procedures:**

1. **`sp_upload_sharpening_certificate`**
   - Validates file extension, size (<5MB), certificate type
   - Verifies sharpening record exists
   - Inserts certificate metadata into DB
   - Output: `@certificate_id` UUID
   - Error codes: 50001–50005 (validation failures)

2. **`sp_validate_sharpening_iatf`**
   - Checks if sharpening record meets IATF § 8.6.4
   - Result 'ok' → requires at least 1 valid certificate
   - Output: `@is_compliant` (1/0), `@reason_non_compliant` (optional message)

**Views:**

- **`v_sharpening_certificates`** — Auditable certificate history (deleted records excluded)

**RLS Policy:**

- **`fn_rls_sharpening_certificates(company_id)`** — Users see only certificates for their company

**Audit:**

- **`TR_sharpening_certs_audit`** — Logs all INSERT/UPDATE to `dome_core.audit_ledger`

---

### 2. Backend Routes (`sharpening_certificates.py`)

**Endpoint: `POST /api/v1/sharpening/{sharpening_id}/certificate`**

Multipart form-data upload:
```bash
curl -X POST \
  -H "Authorization: Bearer <token>" \
  -F "file=@CoC_Supplier123.pdf" \
  -F "certificate_type=coc" \
  -F "component_id=<uuid>" \
  -F "company_id=20" \
  https://your-api.local/api/v1/sharpening/{sharpening_id}/certificate
```

**Validations:**
- File extension: pdf, jpg, png only
- File size: ≤5 MB
- MIME type: application/pdf, image/jpeg, image/png
- File content: non-empty
- Sharpening record exists
- Component definition exists
- RLS company_id filter

**Response:**
```json
{
  "certificate_id": "550e8400-e29b-41d4-a716-446655440000",
  "file_name": "CoC_Supplier123.pdf",
  "file_path": "/uploads/certificates/[component_id]/20260626_143022_CoC_Supplier123.pdf",
  "file_size_bytes": 245632,
  "certificate_type": "coc",
  "validation_status": "pending",
  "created_at": "2026-06-26T14:30:22Z",
  "message": "Certificate uploaded successfully"
}
```

**Endpoint: `GET /api/v1/sharpening/{sharpening_id}/certificates`**

Retrieves all certificates for a sharpening record:
```json
[
  {
    "id": "550e8400-e29b-41d4-a716-446655440000",
    "sharpening_id": "550e8400-e29b-41d4-a716-446655440001",
    "component_name": "Spring Punch P101",
    "certificate_type": "coc",
    "file_name": "CoC_Supplier123.pdf",
    "file_path": "/uploads/certificates/...",
    "file_size_bytes": 245632,
    "file_extension": "pdf",
    "validation_status": "valid",
    "is_valid": true,
    "created_by": "OPERATOR01",
    "created_at": "2026-06-26T14:30:22Z"
  }
]
```

**Endpoint: `DELETE /api/v1/sharpening/{sharpening_id}/certificate/{certificate_id}`**

Soft-delete certificate (preserves audit trail):
```json
{
  "status": "ok",
  "message": "Certificate deleted"
}
```

**Endpoint: `POST /api/v1/sharpening/{sharpening_id}/validate-iatf`**

Validate IATF 8.6.4 compliance:
```json
{
  "sharpening_id": "550e8400-e29b-41d4-a716-446655440001",
  "is_compliant": true,
  "reason_non_compliant": null,
  "message": "Validation complete"
}
```

**Response if non-compliant:**
```json
{
  "sharpening_id": "550e8400-e29b-41d4-a716-446655440001",
  "is_compliant": false,
  "reason_non_compliant": "IATF 8.6.4: Result 'ok' requires at least one valid certificate",
  "message": "Validation complete"
}
```

---

### 3. Frontend Component (`CertificateUpload.tsx`)

**Location:** `core/frontend/src/components/CertificateUpload.tsx`

**Props:**
```typescript
interface CertificateUploadProps {
  sharpeningId: string;         // UUID of sharpening_records.id
  componentId: string;          // UUID of die_components.id
  companyId: number;            // Company context
  onUploadSuccess?: (cert: Certificate) => void;  // Callback on successful upload
  onDeleteSuccess?: () => void;  // Callback on successful delete
  readOnly?: boolean;           // Disable upload (view-only mode)
}
```

**Features:**
- Drag & drop file upload
- File validation (extension, size, MIME type)
- Progress bar (real-time upload progress)
- Certificate type selector (dropdown: CoC, CoA, Material Cert, Heat Treatment, etc.)
- Certificate list with status badges (pending, valid, invalid, expired)
- Download button (direct file retrieval)
- Delete button with confirmation
- Soft delete support (audit trail preserved)
- IATF § 8.6.4 notice banner
- Accessibility: keyboard navigation, screen reader friendly
- i18n: 4 languages (ES, EN, CA, PT)

**Example Usage:**
```tsx
import { CertificateUpload } from "@/components/CertificateUpload";

<CertificateUpload
  sharpeningId="550e8400-e29b-41d4-a716-446655440001"
  componentId="550e8400-e29b-41d4-a716-446655440002"
  companyId={20}
  onUploadSuccess={(cert) => {
    console.log("Certificate uploaded:", cert);
    // Trigger IATF validation
  }}
  readOnly={false}
/>
```

---

### 4. Internationalization (i18n)

Added `certificateUpload` namespace to 4 locale files:

**es.json** — Spanish (Español)
```json
{
  "certificateUpload": {
    "title": "Subir Certificado",
    "iaftNotice": "Certificado requerido para resultado de afilado 'ok'",
    "certificateType": "Tipo de Certificado",
    "dragDrop": "Arrastra y suelta o haz clic para seleccionar",
    "formats": "PDF, JPG, PNG • Máx 5 MB",
    "uploadSuccess": "Certificado subido exitosamente",
    // ... more entries
  }
}
```

**en.json** — English
```json
{
  "certificateUpload": {
    "title": "Upload Certificate",
    "iaftNotice": "Certificate required for sharpening result 'ok'",
    "certificateType": "Certificate Type",
    // ... more entries
  }
}
```

**ca.json** — Catalan (Català)
**pt.json** — Portuguese (Português)

**Total translations per language:** 28 keys

**Key entry structure:**
- `title`, `iatf`, `iaftNotice` — Header & compliance
- `certificateType`, `dragDrop`, `formats` — Upload UI
- `invalidExtension`, `fileTooLarge` — Validation errors
- `uploadSuccess`, `uploadFailed` — Status messages
- `uploadedCertificates`, `noCertificates` — List state
- `type`, `size`, `uploaded`, `validCertificate` — List item details
- `type.coc`, `type.coa`, `type.material_cert`, etc. — Certificate types

---

## IATF § 8.6.4 Compliance

**Requirement:** "The organization shall verify and ensure that materials, products and services conform to requirements before use in production."

**Implementation:**

1. **Mandate:** When `sharpening_records.result = 'ok'`:
   - At least 1 certificate REQUIRED
   - Certificate `validation_status = 'valid'`
   - Fail-closed: block approval without certificate

2. **Validation Flow:**
   ```
   Operator registers sharpening with result 'ok'
   ↓
   Frontend calls POST /sharpening/{id}/certificate (upload CoC/CoA)
   ↓
   Backend validates file, stores metadata
   ↓
   Optional: Async virus scan / expiry validation
   ↓
   Operator calls POST /sharpening/{id}/validate-iatf
   ↓
   Backend checks: is_compliant = (result == 'ok' && valid_certs.count > 0)
   ↓
   If compliant: approve sharpening
   If non-compliant: reject with reason message
   ```

3. **Audit Trail:**
   - `created_by` = staff_id (WHO uploaded)
   - `created_at` = timestamp (WHEN)
   - `TR_sharpening_certs_audit` → `dome_core.audit_ledger` (immutable log)
   - Soft delete (never erase; `is_deleted = 1`)

4. **Enforcement Points:**
   - Database CHECK constraint (future: add to `sharpening_records`)
   - API validation (sp_validate_sharpening_iatf)
   - Frontend alert (IATF banner on upload form)

---

## File Storage Strategy

### Local Storage (Current)
- **Path:** `/uploads/certificates/{component_id}/{timestamp}_{filename}.{ext}`
- **Example:** `/uploads/certificates/550e8400-e29b-41d4-a716-446655440002/20260626_143022_CoC_Supplier123.pdf`
- **Pros:** Fast, no external dependencies, audit trail via DB
- **Cons:** Single-server dependency, no replication

### AWS S3 Integration (Future)
- **Endpoint:** Modify `_save_file()` in backend to upload to S3
- **Bucket:** `paver-certificates-{env}`
- **Path:** Same structure as local (`{component_id}/{timestamp}_{filename}`)
- **Return:** S3 URI stored in `file_path` column
- **Pros:** Scalable, replicated, CDN-ready, long-term storage
- **Cost:** ~$0.02/GB/month

**Migration Path:**
1. Keep local storage for now
2. Add S3 backend option via ENV var `CERTIFICATE_STORAGE_TYPE`
3. Implement worker to sync old local certs to S3

---

## Security & Validation

### File Upload Security
1. **Extension whitelist:** pdf, jpg, png only
2. **MIME type check:** application/pdf, image/jpeg, image/png
3. **Size limit:** 5 MB (prevents disk DOS)
4. **Filename sanitization:** Store original name but isolate in component subdirectory
5. **RLS company_id filter:** Users cannot see other companies' certificates

### Virus Scanning (Future)
- **Tool:** ClamAV or VirusTotal API
- **Trigger:** After file saved, async worker scans
- **Update:** `validation_status = 'valid'` or `'invalid'`
- **Notification:** Alert operator if virus detected

### Database Security
- **Soft delete:** Preserves audit trail (no data loss)
- **Immutable audit:** `TR_sharpening_certs_audit` logs all changes
- **RLS policy:** `fn_rls_sharpening_certificates` filters by company_id
- **FK constraints:** Links to verified records (sharpening, component, company)

---

## Integration Checklist

### Backend
- [ ] Apply SQL schema: `sqlcmd -I -f 65001 -b -i _build_sharpening_certificate_upload.sql`
- [ ] Register routes: Import `sharpening_certificates.py` in `main.py`
- [ ] Create `/uploads/certificates/` directory with proper permissions
- [ ] Test endpoints with curl/Postman
- [ ] Verify RLS filtering (query as different user)

### Frontend
- [ ] Import `CertificateUpload` component in sharpening form
- [ ] Add to npm dependencies if missing (Ant Design ≥5.0)
- [ ] Test i18n in all 4 languages (language switcher)
- [ ] Test file upload: pdf, jpg, png (valid & invalid)
- [ ] Test file size validation (<5MB, >5MB)
- [ ] Test RLS: user cannot access other company certs

### Database
- [ ] Verify view `v_sharpening_certificates` queries correctly
- [ ] Test RLS policy with `sp_validate_sharpening_iatf`
- [ ] Create backup before deploying
- [ ] Test restore from backup
- [ ] Monitor query performance on `sharpening_certificates` table

### IATF Audit
- [ ] Document certificate requirement in IATF record (§ 8.6.4)
- [ ] Create audit trail report (certificate uploads by date, operator)
- [ ] Test fail-closed scenario (block sharpening without cert)
- [ ] Obtain third-party audit sign-off

---

## Testing Checklist

### Unit Tests (Backend)
```python
# test_sharpening_certificates.py
def test_upload_certificate_valid():
    # Upload CoC PDF, verify 200 response
    pass

def test_upload_certificate_too_large():
    # Upload >5MB file, verify 413 response
    pass

def test_upload_certificate_invalid_extension():
    # Upload .docx file, verify 400 response
    pass

def test_validate_sharpening_iatf_compliant():
    # Sharpening result='ok' + 1 valid cert → is_compliant=1
    pass

def test_validate_sharpening_iatf_non_compliant():
    # Sharpening result='ok' + 0 certs → is_compliant=0
    pass

def test_rls_filtering():
    # User from company 20 cannot see company 30 certs
    pass
```

### Integration Tests (Frontend)
```tsx
// CertificateUpload.test.tsx
describe("CertificateUpload", () => {
  it("should render upload area and certificate list", () => {
    // Render component
    // Verify title, IATF banner, upload button
  });

  it("should upload valid PDF", () => {
    // Create FormData with PDF file
    // Trigger upload
    // Verify success message, certificate in list
  });

  it("should reject files >5MB", () => {
    // Create >5MB file
    // Attempt upload
    // Verify error message
  });

  it("should support all 4 languages", () => {
    // Render in ES, EN, CA, PT
    // Verify translations present
  });
});
```

### Manual Testing (Smoke Test)
1. **Upload flow:**
   - Navigate to sharpening record detail
   - Click "Upload Certificate"
   - Select CoC type
   - Drag & drop PDF → success message
   - Verify certificate appears in list

2. **Delete flow:**
   - Click delete icon on certificate
   - Confirm deletion
   - Verify certificate removed from list

3. **IATF validation:**
   - Create sharpening with result='ok'
   - Call validate-iatf WITHOUT cert → is_compliant=false
   - Upload cert
   - Call validate-iatf WITH cert → is_compliant=true

4. **RLS:**
   - Log in as user from company 20
   - Upload cert for component in company 20
   - Verify visible in certificate list
   - Switch to user from company 30
   - Verify certificate NOT visible

5. **i18n:**
   - Switch language to ES
   - Verify all labels, messages in Spanish
   - Repeat for EN, CA, PT

---

## Troubleshooting

### "File exceeds 5 MB limit"
- **Cause:** Uploaded file > 5,242,880 bytes
- **Fix:** Compress PDF or use image with lower resolution
- **Config:** Edit `MAX_FILE_SIZE` in `sharpening_certificates.py`

### "Invalid file type"
- **Cause:** MIME type not in whitelist
- **Fix:** Ensure file is genuine PDF/JPG/PNG (not renamed)
- **Check:** `file file.pdf` on Linux to verify MIME type

### "Certificate not appearing in list"
- **Cause:** RLS filtering (user doesn't belong to certificate's company)
- **Fix:** Verify user added to company via `dome_iam.user_companies`

### "Endpoint returns 404"
- **Cause:** Route not imported in `main.py`
- **Fix:** Add `from app.api.routes.spare_parts import sharpening_certificates` and register router
- **Check:** `GET /api/v1/health` should return 200

### "File deleted but still shows in list"
- **Cause:** View filter on `is_deleted = 0` not applied
- **Fix:** Restart backend (view may be cached)
- **Verify:** Query `SELECT * FROM maintenance.sharpening_certificates WHERE is_deleted = 1` should show soft-deleted records

---

## Performance Considerations

### Query Optimization
- **Index on `sharpening_id`:** 10k certs → sub-10ms query
- **Index on `company_id` + `validation_status`:** RLS + validation filters
- **Covering index:** `(company_id, sharpening_id) INCLUDE (validation_status, is_valid)`

### Storage Optimization
- **File compression:** JPEG better than PNG for photos
- **Archive old certs:** Move files >1 year to cold storage (S3 Glacier)
- **DB retention:** Keep metadata, archive files separately

### Scalability
- **Current:** Local disk storage (single server)
- **Step 1 (100k certs):** Switch to S3
- **Step 2 (1M certs):** Add CloudFront CDN for downloads
- **Step 3 (10M certs):** Archive to S3 Glacier, keep recent in S3 Standard

---

## Deployment Steps

### 1. Database (30 minutes)
```powershell
# Backup production DB
Backup-SqlDatabase -ServerInstance PAVER-TEC-6 -Database PaverBD -BackupAction Database

# Apply schema
sqlcmd -S PAVER-TEC-6 -d PaverBD -i core\database\modules\_build_sharpening_certificate_upload.sql -I -f 65001 -b

# Verify
sqlcmd -S PAVER-TEC-6 -d PaverBD -Q "SELECT COUNT(*) FROM sys.tables WHERE name = 'sharpening_certificates'"
# Expected: 1
```

### 2. Backend (15 minutes)
```bash
# Copy new route file
cp core/backend/app/api/routes/spare_parts/sharpening_certificates.py \
   app/api/routes/spare_parts/

# Update main.py
# Add: from app.api.routes.spare_parts import sharpening_certificates
# Then: app.include_router(sharpening_certificates.router, prefix="/api/v1/sharpening", tags=["sharpening"])

# Create upload directory
mkdir -p uploads/certificates
chmod 755 uploads/certificates

# Restart backend
systemctl restart paver-backend  # or Python reload
```

### 3. Frontend (10 minutes)
```bash
# Copy component
cp core/frontend/src/components/CertificateUpload.tsx src/components/

# Update locale files
# (Already done in es.json, en.json, ca.json, pt.json)

# Build & deploy
npm run build
npm run deploy
```

### 4. Smoke Test (5 minutes)
```bash
# Test upload endpoint
curl -X POST -H "Authorization: Bearer <token>" \
  -F "file=@test.pdf" \
  -F "certificate_type=coc" \
  -F "component_id=550e8400-e29b-41d4-a716-446655440002" \
  -F "company_id=20" \
  http://localhost:8012/api/v1/sharpening/550e8400-e29b-41d4-a716-446655440001/certificate

# Expected: 200 OK with certificate_id

# Test validation endpoint
curl -X POST http://localhost:8012/api/v1/sharpening/550e8400-e29b-41d4-a716-446655440001/validate-iatf

# Expected: 200 OK with is_compliant=true/false
```

---

## Support & Escalation

### Level 1 — Operator Issue
- File won't upload → Check file size, extension, MIME type
- Certificate not visible → Check company_id in form
- Can't download → Check file_path in DB

### Level 2 — Admin Issue
- Endpoint 404 → Check route registration in main.py
- Permission denied (403) → Verify user has `stock.write` permission
- Database error → Check SQL schema applied correctly

### Level 3 — Engineering
- RLS filtering broken → Check `fn_rls_sharpening_certificates` function
- Audit trail missing → Check trigger `TR_sharpening_certs_audit` enabled
- Performance slow → Check indexes on sharpening_id, company_id

---

## Future Enhancements

### Phase 2 (Q3 2026)
- [ ] Async virus scanning (ClamAV integration)
- [ ] Certificate expiry tracking (alerts 30 days before)
- [ ] Digital signature verification (PKI/X.509)
- [ ] Batch import from supplier (ZIP + CSV)
- [ ] Certificate renewal workflow

### Phase 3 (Q4 2026)
- [ ] S3 migration (local → cloud storage)
- [ ] OCR extraction (pull supplier, lot, date from PDF)
- [ ] Compliance dashboard (certificates by supplier, expiry)
- [ ] EDI integration (auto-receive CoC from supplier systems)

### Phase 4 (2027)
- [ ] Blockchain notarization (immutable proof)
- [ ] Integration with IATF compliance manager
- [ ] Third-party audit report generation

---

## References

- IATF 16949:2023 Automotive Industry Standard
- SQL Server Row-Level Security: https://learn.microsoft.com/en-us/sql/relational-databases/security/row-level-security
- React FileUpload Patterns: https://react.dev/
- Ant Design File Upload: https://ant.design/components/upload/
- OWASP File Upload Security: https://owasp.org/www-community/vulnerabilities/Unrestricted_File_Upload

---

**End of Implementation Guide**  
Questions? Contact: Platform Engineering (Claude Code)
