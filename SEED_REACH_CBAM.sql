-- SEED REACH/RoHS Declarations (5 pilot records)
SET QUOTED_IDENTIFIER ON
SET ANSI_NULLS ON

DECLARE @CompanyIdGrupoPaver UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM box00_adn.companies WHERE code = '10');
DECLARE @CompanyIdPaver UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM box00_adn.companies WHERE code = '20');
DECLARE @Now DATETIME2 = SYSUTCDATETIME();

IF @CompanyIdGrupoPaver IS NULL OR @CompanyIdPaver IS NULL
BEGIN
    RAISERROR('ERROR: Company IDs not found', 16, 1);
    RETURN;
END

INSERT INTO compliance.reach_rohs_declarations (
  id, declaration_code, supplier_id, product_id, raw_material_id, declaration_type,
  declaration_date, valid_until, compliant, svhc_present, svhc_threshold_exceeded,
  lead_free, cadmium_free, mercury_free, hex_chromium_free, pbb_free, pbde_free,
  notes, company_id, is_active, created_at, created_by
) VALUES
  (NEWID(), 'DECL-SUP-001', NULL, NULL, NULL, 'RoHS_Substance', '2026-05-15', '2027-06-15', 1, 0, 0, 1, 1, 1, 0, 1, 1, 'Structural steel passivated. Cr(VI) <1000ppm per RoHS exemption.', @CompanyIdPaver, 1, @Now, 'admin@paver.es'),
  (NEWID(), 'DECL-SUP-002', NULL, NULL, NULL, 'RoHS_Substance', '2026-04-10', '2027-06-15', 1, 0, 0, 1, 1, 1, 1, 1, 1, 'Spring steel 50CrV4 tempered. RoHS compliant.', @CompanyIdGrupoPaver, 1, @Now, 'admin@paver.es'),
  (NEWID(), 'DECL-SUP-003', NULL, NULL, NULL, 'BOTH', '2026-03-01', '2027-06-15', 1, 1, 0, 1, 1, 1, 1, 1, 1, 'Stainless 316L with Cr(VI) passivation. Art. 57f exemption.', @CompanyIdPaver, 1, @Now, 'admin@paver.es'),
  (NEWID(), 'DECL-SUP-004', NULL, NULL, NULL, 'REACH_SVHC', '2026-02-15', '2027-06-15', 1, 0, 0, 1, 1, 1, 1, 1, 1, 'Aluminum 7075-T6. SVHC-free. RoHS 2.0 compliant.', @CompanyIdGrupoPaver, 1, @Now, 'admin@paver.es'),
  (NEWID(), 'DECL-SUP-005', NULL, NULL, NULL, 'REACH_SVHC', '2026-01-10', '2027-06-15', 1, 0, 0, 1, 1, 1, 1, 1, 1, 'Elastomer seals EPDM/FKM. SVHC-free formulation.', @CompanyIdPaver, 1, @Now, 'admin@paver.es')

SELECT 'REACH CBAM seeded: ' + CAST(COUNT(*) AS VARCHAR(10)) + ' declarations' FROM compliance.reach_rohs_declarations
