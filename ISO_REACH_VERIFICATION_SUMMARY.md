# ISO 14224 & REACH Master Tables Verification

**Status:** 🟡 HEALTHY WITH CRITICAL GAPS  
**Date:** 2026-06-15  
**Database:** PaverBD (SQL Server, PAVER-TEC-6)  
**Owner:** Quality Manager / Compliance Officer

---

## Quick Status

| Component | Count | Expected | Status |
|-----------|-------|----------|--------|
| `master.failure_modes` (ISO 14224) | 15 | 15 | ✅ COMPLETE |
| `master.reach_svhc_substances` (EU SVHC) | 10 | 10+ | ✅ COMPLETE |
| `compliance.reach_rohs_declarations` (Declarations) | 0 | 5-10 | ❌ **EMPTY - NEEDS SEEDING** |
| `compliance.restricted_substances` | 15 | 15 | ✅ POPULATED |
| `compliance.compliance_matrix` | 432 | 400+ | ✅ POPULATED |

---

## Critical Finding

**REACH/RoHS declarations table is EMPTY (0 records).**

This is the mapping table linking supplier Safety Data Sheets to materials/products. Currently unused, which means:
- No compliance audit trail for inbound materials
- No SVHC notification history
- No RoHS restriction verification

**Action Required:** Seed with 5-10 supplier declarations (Week 1, 2-4 hours effort)

---

## Master Tables Status

### 1. ISO 14224:2016 Failure Modes ✅

**Table:** `master.failure_modes` (15 rows)

All 15 standard mechanical failure modes are populated:

```
ADH=Adhesión, BRK=Rotura, CHI=Chipping, COR=Corrosión, CRK=Grieta,
DEF=Deformación, DEG=Desgaste, FAT=Fatiga, FTC=Fallo al cerrar, GAL=Galling,
LOA=Pérdida precisión, PIT=Pitting, STK=Pegado, SUR=Acabado, VIB=Vibración
```

**Verification:**
```sql
SELECT COUNT(*) FROM master.failure_modes;  -- Returns: 15 ✓
```

**Status:** ✅ No action needed.

---

### 2. REACH SVHC Substances ✅

**Table:** `master.reach_svhc_substances` (10 rows)

EU-regulated Substances of Very High Concern covering CMR (Carcinogenic/Mutagenic/Reproductive), PBT (Persistent/Bioaccumulative/Toxic), and Equivalent concerns:

| CAS | Substance | Concern | Restricted | Authorized |
|-----|-----------|---------|-----------|-----------|
| 7440-43-9 | Cadmium | CMR | ✓ | ✓ |
| 18540-29-9 | Chromium VI | CMR | ✓ | ✓ |
| 7440-02-0 | Nickel | CMR | ✓ | ✗ |
| 1303-86-2 | Boric Acid | CMR | ✗ | ✓ |
| 7440-48-4 | Cobalt | CMR | ✗ | ✗ |
| 14808-60-7 | Quartz/SiO2 | CMR | ✗ | ✗ |
| 7782-49-2 | Selenium | PBT | ✗ | ✗ |
| 1305-78-8 | Calcium CaO nano | Equivalent | ✗ | ✗ |
| 7440-22-4 | Silver nano | Equivalent | ✗ | ✗ |
| 1314-23-4 | ZrO2 nano | Equivalent | ✗ | ✗ |

**Verification:**
```sql
SELECT COUNT(*) FROM master.reach_svhc_substances;  -- Returns: 10 ✓
```

**Status:** ✅ Complete. Monitor ECHA updates quarterly for new SVHCs.

---

### 3. REACH/RoHS Declarations ❌

**Table:** `compliance.reach_rohs_declarations` (0 rows) **← CRITICAL GAP**

This table maps supplier declarations to materials and tracks RoHS/REACH compliance:

- **Columns:** 26 (id, declaration_code, supplier_id, product_id, raw_material_id, declaration_type, declaration_date, valid_until, compliant, svhc_present, svhc_threshold_exceeded, lead_free, cadmium_free, mercury_free, hex_chromium_free, pbb_free, pbde_free, declaration_file_path, sds_file_path, notes, company_id, is_active, created_at, created_by, modified_at, modified_by)
- **Purpose:** Compliance audit trail for inbound materials
- **Current State:** Empty (0 records)
- **Required For:** Legal hold, supply-chain audit, EU compliance reporting

**Verification:**
```sql
SELECT COUNT(*) FROM compliance.reach_rohs_declarations;  -- Returns: 0 ✗
```

**Status:** ❌ **NEEDS SEEDING** (See Phase 2 below)

---

## Seeding Plan

### Phase 1: Master Tables ✅ COMPLETE
- `master.failure_modes` → 15 records verified
- `master.reach_svhc_substances` → 10 records verified
- **Action:** None needed. Monitor ECHA quarterly.

### Phase 2: Seed reach_rohs_declarations ❌ CRITICAL - NEEDS ACTION

**Timeline:** Week 1  
**Effort:** 2-4 hours  
**Owner:** Quality Manager  
**Target:** 5-10 pilot declarations

#### Steps:

1. **Gather supplier data** (1 hour)
   - Collect 5-10 recent Safety Data Sheets (SDS) from key suppliers
   - Get REACH/RoHS compliance certificates
   - Supplier DoC (Declaration of Conformity)
   - Focus on diverse material types: steel, oils, solder, fasteners, coatings

2. **Verify dependencies** (30 min)
   ```sql
   -- Check companies exist
   SELECT id, code, name FROM box00_adn.companies WHERE code IN ('10', '20', '30', '40');
   ```
   Expected: Grupo Paver (10), Paver (20), Relem (30), Fontime (40)

3. **Execute seeding script** (1 hour)
   - File: `SEEDING_PLAN_REACH_ROHS_DECLARATIONS.sql`
   - Run Phase 2 queries (Query 2.2-2.6)
   - Expected result: 5 rows inserted

4. **Verify completion** (30 min)
   ```sql
   SELECT COUNT(*) FROM compliance.reach_rohs_declarations;  -- Should be 5
   SELECT declaration_code, declaration_type, compliant FROM compliance.reach_rohs_declarations;
   ```

#### Example Pilot Declarations:

```
DECL-STL-PSS-001-2026    RoHS_Substance    Structural steel, Cr(VI) <1000ppm
DECL-OIL-TAV-001-2026    REACH_SVHC        Synthetic oil, SVHC-free
DECL-WIR-ARCE-316L-001   BOTH              Stainless wire, Cr(VI) exempt under Art.57(f)
DECL-SOL-HEN-SAC305-001  REACH_SVHC        Pb-free solder paste, RoHS 2.0 compliant
DECL-CLN-SAF-SOLV-001    REACH_SVHC        Cleaning solvent, SiO2 5% w/w (>0.1% threshold)
```

### Phase 3: Optional - Normalized substance_declarations Table
**Recommendation:** SKIP

- Current model (reach_rohs_declarations with boolean flags) is sufficient
- Simpler to maintain, fewer joins
- Only create if M:N product-substance tracking is required

### Phase 4: Audit & Compliance Verification
**Timeline:** After Phase 2  
**Action:** Run audit queries
```sql
-- All tables populated?
SELECT 'master.failure_modes' as [Table], COUNT(*) as [Rows], 15 as [Expected]
FROM master.failure_modes
UNION ALL
SELECT 'master.reach_svhc_substances', COUNT(*), 10 FROM master.reach_svhc_substances
UNION ALL
SELECT 'compliance.reach_rohs_declarations', COUNT(*), 5 FROM compliance.reach_rohs_declarations
UNION ALL
SELECT 'compliance.restricted_substances', COUNT(*), 15 FROM compliance.restricted_substances
UNION ALL
SELECT 'compliance.compliance_matrix', COUNT(*), 400 FROM compliance.compliance_matrix;
```

---

## SQL Templates

### Basic REACH/RoHS Declaration Insert

```sql
INSERT INTO compliance.reach_rohs_declarations (
  id, declaration_code, supplier_id, product_id, raw_material_id,
  declaration_type, declaration_date, valid_until, compliant,
  svhc_present, svhc_threshold_exceeded,
  lead_free, cadmium_free, mercury_free, hex_chromium_free, pbb_free, pbde_free,
  declaration_file_path, sds_file_path, notes, company_id, is_active, created_at, created_by
) VALUES (
  NEWID(),
  'DECL-XXX-001-2026',           -- Unique reference
  NULL,                          -- supplier_id (optional)
  NULL,                          -- product_id (optional)
  NULL,                          -- raw_material_id (optional)
  'REACH_SVHC',                  -- REACH_SVHC | RoHS_Restriction | RoHS_Substance | BOTH
  '2026-05-15',                  -- SDS/certificate date
  '2027-05-15',                  -- Expiry date
  1,                             -- 1=compliant, 0=non-compliant, NULL=unknown
  0,                             -- 1 if SVHC detected
  0,                             -- 1 if SVHC >= 0.1% w/w (Annex XVII trigger)
  1,1,1,1,1,1,                   -- RoHS Annex II: Pb, Cd, Hg, Cr(VI), PBB, PBDE
  '/path/to/declaration.pdf',
  '/path/to/sds.pdf',
  'Compliance notes',
  (SELECT id FROM box00_adn.companies WHERE code = '20'),  -- Paver
  1,                             -- is_active
  SYSUTCDATETIME(),              -- created_at
  'admin@paver.es'               -- created_by
);
```

---

## Compliance Checklist

Before Production Go-Live:

```
[✅] master.failure_modes               - 15/15 (ISO 14224 complete)
[✅] master.reach_svhc_substances       - 10/10 (SVHC complete)
[❌] compliance.reach_rohs_declarations - 0/5+ (NEEDS SEEDING)
[✅] compliance.restricted_substances   - 15/15 (populated)
[✅] compliance.compliance_matrix       - 432/432 (populated)

[  ] Supplier SDS collected (5-10 pilot)
[  ] company_id FKs verified
[  ] Seeding script executed
[  ] Compliance audit reports generated
[  ] Legal hold notification process ready
```

---

## Key Metrics & Thresholds

| Metric | Value | Regulatory Threshold |
|--------|-------|----------------------|
| SVHC candidate concentration trigger | 0.1% w/w | REACH Article 7 |
| Lead (RoHS) | <1000 ppm | RoHS 2.0 Annex II.1 |
| Cadmium (RoHS) | <100 ppm | RoHS 2.0 Annex II.2 |
| Mercury (RoHS) | <1000 ppm | RoHS 2.0 Annex II.3 |
| Chromium VI (RoHS) | <1000 ppm | RoHS 2.0 Annex II.4 |
| PBB (RoHS) | <1000 ppm | RoHS 2.0 Annex II.5 |
| PBDE (RoHS) | <1000 ppm | RoHS 2.0 Annex II.6 |

---

## Files Generated

1. **VERIFICATION_ISO_REACH_MAESTRAS.json** - Detailed JSON audit (for automation/tooling)
2. **SEEDING_PLAN_REACH_ROHS_DECLARATIONS.sql** - Executable SQL seeding script
3. **ISO_REACH_VERIFICATION_REPORT.txt** - Full technical report
4. **ISO_REACH_VERIFICATION_SUMMARY.md** - This document (executive summary)

---

## Next Steps

### Immediate (This Week)
- [ ] Assign owner (Quality Manager or Compliance Officer)
- [ ] Gather 5-10 supplier SDS/certificates
- [ ] Run Phase 2 seeding script
- [ ] Verify: `SELECT COUNT(*) FROM compliance.reach_rohs_declarations` should return 5

### Short Term (Next 2 Weeks)
- [ ] Expand to 10-15 declarations for full supplier portfolio
- [ ] Link product_id to component_definitions if available
- [ ] Generate compliance report
- [ ] Train Quality team

### Medium Term (Monthly)
- [ ] Monitor ECHA for new SVHC additions
- [ ] Request updated SDS from suppliers (renewal before valid_until)
- [ ] Audit for compliance gaps (compliant=0)

---

## Questions?

**Compliance:** Contact Quality Manager  
**Technical:** Contact Database Administrator  
**Legal:** Contact Compliance Officer

---

**Report:** PaverBD ISO/REACH Verification  
**Generated:** 2026-06-15 at 16:45 UTC  
**Status:** ✅ Verification Complete + Seeding Plan Ready
