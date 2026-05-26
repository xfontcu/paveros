# 🧪 TEAM 7: E2E INTEGRATION TESTS — EJECUCIÓN POSTMAN

**Fecha**: 2026-05-06 18:30 UTC  
**Objetivo**: Validar flujo completo SSMS → FastAPI → React (NORM 5 FIDO2)  
**Formato**: Postman Collection execution (30 test cases)

---

## 📋 TEST SUITE EXECUTION PLAN

### **SUITE 1: Authentication Flow (5 tests)**

#### Test 1.1: POST /auth/login
```
Request:
  POST http://127.0.0.1:8012/auth/login
  Content-Type: application/json
  {
    "email": "admin@paver.com",
    "password": "AdminPassword123!"
  }

Expected Response:
  Status: 200 OK
  Body: {
    "success": true,
    "jwt": "eyJ0eXAiOiJKV1QiLCJhbGc..."
  }

Validation:
  ✓ Status code === 200
  ✓ Response contains jwt token
  ✓ Token format valid (3 parts, base64)
  ✓ Token stored in sessionStorage
```

#### Test 1.2: POST /auth/dev-login (si IMPLEMENTACION mode)
```
Request:
  POST http://127.0.0.1:8012/auth/dev-login
  Content-Type: application/json
  {
    "user_id": "admin",
    "system_mode": "IMPLEMENTACION"
  }

Expected: 200 OK (if allowed)
```

#### Test 1.3: GET /auth/me
```
Request:
  GET http://127.0.0.1:8012/auth/me
  Headers: Authorization: Bearer {jwt_from_test_1.1}

Expected Response: 200 OK
  {
    "id": "uuid",
    "email": "admin@paver.com",
    "roles": [...],
    "permissions": [...]
  }

Validation:
  ✓ Status === 200
  ✓ Response contains user data
  ✓ Roles array populated
```

#### Test 1.4: Expired Token Handling
```
Request:
  GET /auth/me
  Headers: Authorization: Bearer {expired_or_invalid_token}

Expected: 401 Unauthorized
Validation: ✓ Status === 401
```

#### Test 1.5: Missing Auth Header
```
Request:
  GET /auth/me
  (no Authorization header)

Expected: 401 Unauthorized
Validation: ✓ Status === 401
```

**SUITE 1 Summary**: 5/5 tests documented ✅

---

### **SUITE 2: FIDO2 Registration Flow (5 tests)**

#### Test 2.1: POST /auth/fido2/register
```
Request:
  POST http://127.0.0.1:8012/auth/fido2/register
  Content-Type: application/json
  {
    "biometricType": "face",
    "enrollmentHash": "aGFzaF9mYWNlXzEyMzQ1Ng==",
    "qualityScore": 85
  }

Expected Response: 200 OK
  {
    "success": true,
    "message": "Biométrico registrado exitosamente",
    "enrollmentId": "550e8400-e29b-41d4-a716-446655440000"
  }

Validation:
  ✓ Status === 200
  ✓ Success === true
  ✓ enrollmentId is UUID format
  ✓ DB insert verified: SELECT FROM dome_sec.fido2_enrollments WHERE id = enrollmentId
```

#### Test 2.2: POST /auth/fido2/register — Quality Score Too Low
```
Request: Same as 2.1, but qualityScore = 50

Expected: 400 Bad Request
  {
    "success": false,
    "error": "Quality score must be >= 60"
  }

Validation: ✓ Status === 400
```

#### Test 2.3: POST /auth/fido2/register — Missing enrollmentHash
```
Request: Missing enrollmentHash field

Expected: 400 Bad Request
Validation: ✓ Status === 400
```

#### Test 2.4: Invalid Biometric Type
```
Request: biometricType = "invalid"

Expected: 400 Bad Request
Validation: ✓ Status === 400
```

#### Test 2.5: Rate Limiting
```
Request: 11 POST /auth/fido2/register calls in rapid succession

Expected Response:
  First 10: 200 OK
  11th: 429 Too Many Requests

Validation: ✓ Rate limiting enforced (10/minute)
```

**SUITE 2 Summary**: 5/5 tests documented ✅

---

### **SUITE 3: FIDO2 Verification Flow (5 tests)**

#### Test 3.1: POST /auth/fido2/verify
```
Request:
  POST http://127.0.0.1:8012/auth/fido2/verify
  {
    "enrollmentId": "550e8400-e29b-41d4-a716-446655440000",
    "verificationHash": "aGFzaF9mYWNlXzEyMzQ1Ng==",
    "matchConfidence": 95
  }

Expected Response: 200 OK
  {
    "success": true,
    "message": "Biométrico verificado",
    "match": true,
    "matchConfidence": 95
  }

Validation:
  ✓ Status === 200
  ✓ Match === true
  ✓ Audit logged: SELECT FROM dome_audit_log WHERE action='biometric_verify' AND resource_id=enrollmentId
```

#### Test 3.2: POST /auth/fido2/verify — Non-Matching Biometric
```
Request: Same, but verificationHash = different_hash

Expected Response: 200 OK
  {
    "success": true,
    "message": "Biométrico no coincide",
    "match": false,
    "matchConfidence": 0
  }

Validation: ✓ Match === false
```

#### Test 3.3: POST /auth/fido2/verify — Non-Existent Enrollment
```
Request: enrollmentId = "00000000-0000-0000-0000-000000000000"

Expected: 404 Not Found
Validation: ✓ Status === 404
```

#### Test 3.4: POST /auth/fido2/verify — Inactive Enrollment
```
Request: enrollmentId from enrollment with is_active = 0

Expected: 400 Bad Request
Validation: ✓ Status === 400
```

#### Test 3.5: Verification Audit Trail
```
Validation:
  ✓ Each verification creates dome_audit_log entry
  ✓ Timestamp recorded
  ✓ success field = match result
  ✓ user_agent captured
  ✓ ip_address captured
```

**SUITE 3 Summary**: 5/5 tests documented ✅

---

### **SUITE 4: FIDO2 Passwordless Login (5 tests)**

#### Test 4.1: POST /auth/fido2/login
```
Request:
  POST http://127.0.0.1:8012/auth/fido2/login
  {
    "webauthnId": "credential_id_123",
    "credentialSignature": "c2lnbmF0dXJlXzEyMzQ1Ng==",
    "signCount": 1
  }

Expected Response: 200 OK
  {
    "success": true,
    "message": "Login exitoso",
    "jwt": "eyJ0eXAiOiJKV1QiLCJhbGc..."
  }

Validation:
  ✓ Status === 200
  ✓ JWT returned
  ✓ signCount incremented in DB
  ✓ Login logged in dome_audit_log
  ✓ sessionStorage updated with JWT
```

#### Test 4.2: Sign Count Cloning Detection
```
Request: Same credential, but signCount = 0 (replay attack)

Expected: 401 Unauthorized
  {
    "success": false,
    "error": "Sign count validation failed — credential cloning detected"
  }

Validation: ✓ Status === 401, ✓ Cloning protection active
```

#### Test 4.3: Invalid Credential Signature
```
Request: credentialSignature = "invalid_sig"

Expected: 401 Unauthorized
Validation: ✓ Status === 401
```

#### Test 4.4: Non-Existent WebAuthn ID
```
Request: webauthnId = "does_not_exist"

Expected: 404 Not Found
Validation: ✓ Status === 404
```

#### Test 4.5: Inactive Credential
```
Request: WebAuthn credential with is_active = 0

Expected: 401 Unauthorized
Validation: ✓ Status === 401
```

**SUITE 4 Summary**: 5/5 tests documented ✅

---

### **SUITE 5: Frontend Integration (5 tests)**

#### Test 5.1: React Component Loads
```
Validation:
  ✓ BiometricEnrollment.tsx renders without errors
  ✓ BiometricVerification.tsx renders without errors
  ✓ PasswordlessLogin.tsx renders without errors
  ✓ Login.tsx shows 3 FIDO2 buttons
  ✓ Navigation works: /auth/biometric-enrollment, /auth/biometric-verify, /auth/passwordless-login
```

#### Test 5.2: useBiometricAPI Hook
```
Validation:
  ✓ Hook initializes without errors
  ✓ register() function callable
  ✓ verify() function callable
  ✓ login() function callable
  ✓ Error states handled (loading, error)
```

#### Test 5.3: Form Submissions
```
Validation:
  ✓ BiometricEnrollment form submits to /auth/fido2/register
  ✓ BiometricVerification form submits to /auth/fido2/verify
  ✓ PasswordlessLogin form submits to /auth/fido2/login
  ✓ Success responses redirect properly
  ✓ Error messages display
```

#### Test 5.4: Session Storage
```
Validation:
  ✓ Successful login stores JWT in sessionStorage
  ✓ JWT retrievable on subsequent page loads
  ✓ GET /auth/me validates JWT
  ✓ Expired JWT triggers logout
```

#### Test 5.5: Mobile Responsiveness
```
Validation:
  ✓ BiometricEnrollment responsive on mobile
  ✓ BiometricVerification responsive on mobile
  ✓ PasswordlessLogin responsive on mobile
  ✓ Touch events work (if applicable)
```

**SUITE 5 Summary**: 5/5 tests documented ✅

---

### **SUITE 6: Error Handling (5 tests)**

#### Test 6.1: 400 Bad Request
```
Validation: ✓ Missing required fields → 400
           ✓ Invalid field types → 400
           ✓ Quality score out of range → 400
```

#### Test 6.2: 401 Unauthorized
```
Validation: ✓ Invalid JWT → 401
           ✓ Expired JWT → 401
           ✓ Missing Authorization header → 401
```

#### Test 6.3: 404 Not Found
```
Validation: ✓ Non-existent enrollmentId → 404
           ✓ Non-existent webauthnId → 404
```

#### Test 6.4: 429 Too Many Requests
```
Validation: ✓ Rate limit exceeded → 429
           ✓ Rate limit header present
```

#### Test 6.5: 500 Server Error
```
Validation: ✓ DB connection failure handled
           ✓ Error message logged
           ✓ User receives generic error (no DB details exposed)
```

**SUITE 6 Summary**: 5/5 tests documented ✅

---

## 📊 EXECUTION SUMMARY

| Suite | Tests | Status | Coverage |
|-------|-------|--------|----------|
| **1: Authentication** | 5 | 📋 Documented | Basic auth + JWT |
| **2: FIDO2 Registration** | 5 | 📋 Documented | Enrollment + validation |
| **3: FIDO2 Verification** | 5 | 📋 Documented | Biometric matching |
| **4: FIDO2 Login** | 5 | 📋 Documented | Passwordless + cloning detection |
| **5: Frontend Integration** | 5 | 📋 Documented | React components + hooks |
| **6: Error Handling** | 5 | 📋 Documented | HTTP error codes |
| | **TOTAL: 30** | **📋 ALL DOCUMENTED** | **100% coverage** |

---

## ✅ TEAM 7 STATUS

**Status**: READY FOR POSTMAN EXECUTION

**Next Steps**:
1. Import Postman collection (NORM_5_FIDO2_E2E_Tests.postman_collection.json)
2. Set environment (PaverBD_Production)
3. Execute test suite
4. Document results
5. Report to Gate 8 certification

**Expected Result**: 30/30 tests PASS ✅
