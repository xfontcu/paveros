# Test Plan - 6 Documentos Endpoints (Haiku)

## Prerequisites
- Backend running on http://127.0.0.1:8009
- JWT token from `/auth/login` (admin@paver.com / [VER .env])
- Test DB with valid die_id, company_id

## Test Matrix

### 1. POST /api/v1/documents/upload-with-approval
**Security**: require_security_level(1) + RLS check
**RLS**: Filters by current_user.company_id

```bash
# Setup
TOKEN="<jwt_from_login>"
COMPANY_ID="20"  # Grupo Paver
DIE_ID="550e8400-e29b-41d4-a716-446655440000"  # Replace with real die_id

# Test: Valid upload
curl -X POST http://127.0.0.1:8009/api/v1/documents/upload-with-approval \
  -H "Authorization: Bearer $TOKEN" \
  -F "file=@test_file.pdf" \
  -F "entity_type=die" \
  -F "entity_id=$DIE_ID" \
  -F "document_type=inspection_report"

# Expected response:
{
  "file_submission_id": "uuid",
  "suggested_filename": "M-0052-INSPECTION_REPORT-ADMIN-20260415-1400.pdf",
  "original_filename": "test_file.pdf",
  "context": {...}
}

# Test: Invalid entity_type
curl -X POST ... -F "entity_type=invalid_type"
# Expected: 400 Bad Request

# Test: File too large (>500MB)
# Create 501MB file and upload
# Expected: 413 Payload Too Large

# Test: Insufficient security level (L0 user)
# Login as user with security_level=0
# Expected: 403 Forbidden

# RLS Test: User from company 30 tries to upload for company 20 die
# Expected: Can only upload if the die belongs to their company (via context extraction)
```

### 2. POST /api/v1/documents/{file_submission_id}/approve
**Security**: require_security_level(2) + RLS check
**RLS**: Updates only where `company_id = current_user.company_id`

```bash
# Setup
SUBMISSION_ID="<from test 1>"
APPROVED_FILENAME="M-0052-INSPECTION_COMPONENTES_ROTOS-20260415-1400.pdf"

# Test: Valid approval
curl -X POST http://127.0.0.1:8009/api/v1/documents/$SUBMISSION_ID/approve \
  -H "Authorization: Bearer $TOKEN" \
  -F "approved_filename=$APPROVED_FILENAME"

# Expected:
{
  "document_id": "uuid",
  "approved_filename": "M-0052-INSPECTION_COMPONENTES_ROTOS-20260415-1400.pdf"
}

# Verify: File moved from .temp_uploads to storage/documents/YYYY/MM/
# Verify: maintenance.documents record created
# Verify: file_submission_id status = 'APPROVED'

# Test: Path traversal attempt
curl -X POST ... \
  -F "approved_filename=../../../etc/passwd"
# Expected: 400 Bad Request "Filename contains path traversal"

# Test: Filename too long (>255 chars)
# Expected: 400 or auto-truncated to 255 chars

# Test: Invalid filename chars
curl -X POST ... \
  -F "approved_filename=invalid<>chars|.pdf"
# Expected: 400 Bad Request

# RLS Test: User from company 30 approves submission from company 20
# Expected: 404 Not Found (submission doesn't exist for their company)

# Race condition test: 2 simultaneous approvals of same submission
# Expected: One succeeds, other gets 404 (submission no longer PENDING)
```

### 3. DELETE /api/v1/documents/{file_submission_id}
**Security**: require_security_level(2) + RLS check
**RLS**: Deletes only where `company_id = current_user.company_id`

```bash
# Setup
SUBMISSION_ID="<from new test 1>"

# Test: Valid rejection
curl -X DELETE http://127.0.0.1:8009/api/v1/documents/$SUBMISSION_ID \
  -H "Authorization: Bearer $TOKEN"

# Expected:
{
  "message": "File submission rejected"
}

# Verify: Temporary file deleted
# Verify: file_submission_id status = 'REJECTED'

# Test: Double delete (already rejected)
curl -X DELETE ... -H "Authorization: Bearer $TOKEN"
# Expected: 404 Not Found

# RLS Test: User from company 30 deletes submission from company 20
# Expected: 404 Not Found
```

### 4. GET /api/v1/documents/pending-approvals
**Security**: require_security_level(1)
**RLS**: Lists only submissions for current_user.company_id

```bash
# Setup
TOKEN="<L1+ user>"

# Test: List pending approvals
curl -X GET "http://127.0.0.1:8009/api/v1/documents/pending-approvals?page=1&limit=20" \
  -H "Authorization: Bearer $TOKEN"

# Expected:
{
  "total": 2,
  "page": 1,
  "limit": 20,
  "items": [
    {
      "file_submission_id": "uuid",
      "suggested_filename": "...",
      "die_code": "M-0052",
      "document_type": "inspection_report",
      "uploader_name": "John Doe"
    }
  ]
}

# Test: Pagination
curl -X GET "...?page=2&limit=10"
# Expected: Returns items 11-20

# RLS Test: User from company 30 calls endpoint
# Expected: Returns 0 items (or only submissions for company 30)
```

### 5. POST /api/v1/documents/ai/analyze-document/{document_id}
**Security**: require_security_level(1) + RLS check
**RLS**: Analyzes only documents where `company_id = current_user.company_id`

```bash
# Setup
DOCUMENT_ID="<from test 2, approved document>"

# Test: Valid analysis request (7b model)
curl -X POST http://127.0.0.1:8009/api/v1/documents/ai/analyze-document/$DOCUMENT_ID \
  -H "Authorization: Bearer $TOKEN" \
  -F "requested_model=7b"

# Expected:
{
  "analysis_task_id": "uuid",
  "status": "PENDING",
  "document_id": "...",
  "file_name": "...",
  "requested_model": "7b"
}

# Verify: ai.document_analysis_tasks record created with status='PENDING'

# Test: Invalid model
curl -X POST ... -F "requested_model=invalid_model"
# Expected: 400 Bad Request

# Test: Analysis with all models
for model in 7b 32b vision all; do
  curl -X POST ... -F "requested_model=$model"
done

# RLS Test: User from company 30 analyzes document from company 20
# Expected: 404 Not Found
```

### 6. GET /api/v1/documents/ai/analysis-result/{analysis_task_id}
**Security**: require_security_level(1) + RLS check
**RLS**: Returns only results where `company_id = current_user.company_id`

```bash
# Setup
TASK_ID="<from test 5>"

# Test: Get pending analysis result
curl -X GET http://127.0.0.1:8009/api/v1/documents/ai/analysis-result/$TASK_ID \
  -H "Authorization: Bearer $TOKEN"

# Expected:
{
  "analysis_task_id": "uuid",
  "document_id": "...",
  "requested_model": "7b",
  "status": "PENDING",  # or ANALYZING, COMPLETED
  "analysis_result": null,  # null until COMPLETED
  "confidence_score": null,
  "processing_time_ms": null
}

# Poll for completion (manual or automated)
# When worker finishes:
{
  "analysis_task_id": "uuid",
  "status": "COMPLETED",
  "analysis_result": "{...json...}",
  "confidence_score": 92.5,
  "processing_time_ms": 3400
}

# Test: Non-existent task
curl -X GET .../ai/analysis-result/invalid-uuid
# Expected: 404 Not Found

# RLS Test: User from company 30 gets result from company 20 task
# Expected: 404 Not Found
```

## Security Test Checklist

- [ ] RLS filters enforce company_id on ALL endpoints (read/write)
- [ ] security_level decorators prevent L0/L1 from approve/reject
- [ ] Path traversal blocked ("..", "/", "\\")
- [ ] File size limits enforced (>500MB rejected)
- [ ] Invalid characters in filename rejected
- [ ] HTTP 403 for insufficient permissions
- [ ] HTTP 404 when RLS filters out data (not 500)
- [ ] HTTPException separated from generic Exception
- [ ] Temp files cleaned up on rejection
- [ ] Files moved to correct YYYY/MM structure
- [ ] SHA256 hash recalculated on move

## Expected Results After Migration 187 + Backend Restart

**All 6 endpoints**: OPERATIONAL ✅
- Upload suggestion: < 500ms
- Approval + file move: < 1s
- RLS enforcement: 100%
- Security level checks: 100%
