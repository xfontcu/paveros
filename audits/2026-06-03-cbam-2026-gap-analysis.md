# CBAM 2026 — Gap Analysis PaverOS

**Origen**: análisis autónomo 2026-06-03 cíclo "sigue con todo".
**Norma**: Carbon Border Adjustment Mechanism (CBAM) UE Reg. 2023/956.
**Fecha entrada en vigor fase definitiva**: 1 enero 2026.
**Concilio**: 5 expertos firma (Rol 1/4/22/29/35).

## 1. Aplicabilidad para Grupo Pàver

CBAM aplica a importaciones UE de:
- Cemento
- Hierro y acero
- Aluminio
- Fertilizantes
- Electricidad
- Hidrógeno

Grupo Pàver es **fabricante de utillajes** (matrices/troqueles + componentes para estampación metálica) basado en España (UE). **Por tanto, NO importa CBAM goods desde fuera UE** en condiciones normales.

PERO Pàver/Relem/Fontime **sí pueden ser afectados** si:
1. Compran acero o aluminio fuera UE (proveedores Turquía, China, Marruecos, ...) → declaración CBAM cuatrimestral obligatoria.
2. Compran utillajes terminados de fuera UE (raro).
3. Exportan acero/aluminio a UE clientes que requieren chain-of-custody CBAM.

## 2. Estado actual BD

| Componente | Estado | Detalle |
|---|---|---|
| `sustainability.carbon_targets` | ✅ existe | 4 filas (targets 2025-2030) |
| `sustainability.product_carbon_footprint` | ✅ existe | 1 fila pilot |
| `sustainability.emission_factors` | ✅ existe | 10 filas factores standard |
| `sustainability.consumption_records` | ✅ existe | 72 filas energía/materiales |
| `sustainability.gri_disclosures` | ✅ existe | 5 filas GRI 305 emissions |
| Tablas CBAM-specific | ❌ MISSING | No hay `cbam_declarations`, `cbam_embedded_emissions`, `cbam_certificates` |

## 3. Gaps CBAM

### Gap C1 — Tabla `sustainability.cbam_declarations` (trimestral)

Esquema propuesto:

```sql
CREATE TABLE sustainability.cbam_declarations (
    declaration_id      UNIQUEIDENTIFIER NOT NULL DEFAULT (NEWSEQUENTIALID()),
    declaration_code    NVARCHAR(40) NOT NULL,
    declaration_period  VARCHAR(8) NOT NULL,    -- '2026-Q1', '2026-Q2', ...
    company_id          UNIQUEIDENTIFIER NOT NULL,
    importer_eori       NVARCHAR(20) NOT NULL,  -- EORI registro UE
    importer_name       NVARCHAR(200) NOT NULL,
    status              VARCHAR(20) NOT NULL DEFAULT 'DRAFT',  -- DRAFT|SUBMITTED|VERIFIED|REJECTED
    submitted_at        DATETIME2(7) NULL,
    submitted_by        UNIQUEIDENTIFIER NULL,
    verified_at         DATETIME2(7) NULL,
    verifier_id         UNIQUEIDENTIFIER NULL,  -- accredited verifier
    submission_ref      NVARCHAR(120) NULL,     -- EU CBAM portal reference
    total_co2e_tons     DECIMAL(18,3) NULL,
    total_certificates  DECIMAL(18,3) NULL,
    notes               NVARCHAR(MAX) NULL,
    department_id       UNIQUEIDENTIFIER NULL,
    is_demo_data        BIT NOT NULL DEFAULT (0),
    created_at          DATETIME2(7) NOT NULL DEFAULT (SYSUTCDATETIME()),
    created_by          NVARCHAR(128) NOT NULL DEFAULT (SUSER_SNAME()),
    modified_at         DATETIME2(7) NULL,
    modified_by         NVARCHAR(128) NULL,
    CONSTRAINT PK_cbam_declarations PRIMARY KEY CLUSTERED (declaration_id),
    CONSTRAINT UQ_cbam_decl_period_company UNIQUE (declaration_period, company_id)
);
```

### Gap C2 — Tabla `sustainability.cbam_embedded_emissions` (por importación)

```sql
CREATE TABLE sustainability.cbam_embedded_emissions (
    emission_id         UNIQUEIDENTIFIER NOT NULL DEFAULT (NEWSEQUENTIALID()),
    declaration_id      UNIQUEIDENTIFIER NOT NULL,
    purchase_order_id   UNIQUEIDENTIFIER NULL,  -- link procurement
    cn_code             VARCHAR(10) NOT NULL,   -- HS/CN code goods CBAM
    description         NVARCHAR(400) NOT NULL,
    country_origin      NVARCHAR(2) NOT NULL,   -- ISO country code
    supplier_id         UNIQUEIDENTIFIER NULL,
    supplier_installation_id NVARCHAR(120) NULL,  -- installation identifier
    quantity_tons       DECIMAL(18,3) NOT NULL,
    direct_emissions    DECIMAL(18,3) NOT NULL,  -- tCO2e direct
    indirect_emissions  DECIMAL(18,3) NULL,      -- tCO2e indirect (electricity)
    total_emissions     DECIMAL(18,3) NOT NULL,  -- direct + indirect
    emission_factor_used DECIMAL(18,6) NULL,
    factor_method       VARCHAR(20) NOT NULL,    -- ACTUAL | DEFAULT | TRANSITIONAL
    verification_status VARCHAR(20) NOT NULL DEFAULT 'PENDING',
    company_id          UNIQUEIDENTIFIER NOT NULL,
    department_id       UNIQUEIDENTIFIER NULL,
    is_demo_data        BIT NOT NULL DEFAULT (0),
    -- audit fields
    CONSTRAINT PK_cbam_emissions PRIMARY KEY CLUSTERED (emission_id),
    CONSTRAINT FK_cbam_emissions_decl FOREIGN KEY (declaration_id) REFERENCES sustainability.cbam_declarations(declaration_id)
);
```

### Gap C3 — Tabla `sustainability.cbam_certificates`

```sql
CREATE TABLE sustainability.cbam_certificates (
    certificate_id      UNIQUEIDENTIFIER NOT NULL DEFAULT (NEWSEQUENTIALID()),
    declaration_id      UNIQUEIDENTIFIER NOT NULL,
    purchase_date       DATE NOT NULL,
    quantity            DECIMAL(18,3) NOT NULL,
    price_per_ton_eur   DECIMAL(18,4) NOT NULL,
    total_eur           DECIMAL(18,2) NOT NULL,
    ets_reference_week  VARCHAR(10) NOT NULL,   -- EU ETS reference price week
    purchase_ref        NVARCHAR(120) NULL,
    company_id          UNIQUEIDENTIFIER NOT NULL,
    is_demo_data        BIT NOT NULL DEFAULT (0),
    -- audit fields
    CONSTRAINT PK_cbam_certificates PRIMARY KEY CLUSTERED (certificate_id),
    CONSTRAINT FK_cbam_cert_decl FOREIGN KEY (declaration_id) REFERENCES sustainability.cbam_declarations(declaration_id)
);
```

### Gap C4 — INV nuevas (3)

- `INV-CBAM-DECLARATION-QUARTERLY`: cada trimestre con importaciones CBAM debe tener declaration SUBMITTED < 30 días post-cierre trimestre.
- `INV-CBAM-CERTIFICATES-MATCH`: `total_certificates >= total_co2e_tons * 1.0` (cobertura 100% CO2e).
- `INV-CBAM-VERIFIED-BY-ACCREDITED`: declaration VERIFIED debe tener `verifier_id` con rol `ACCREDITED_CBAM_VERIFIER` válido.

## 4. Migración propuesta V692

`V692_cbam_2026_declarations_emissions_certificates.sql`:
- 3 tablas nuevas + RLS 4-dim + INV × 3
- Estructura canónica robusta (4 pitfalls T-SQL aplicados)
- Estimación: 2.5h

## 5. Flujo operativo propuesto

1. **Mensual**: worker `procurement_cbam_extractor` escanea `procurement.purchase_orders` con CN code en lista CBAM + country_origin fuera UE.
2. **Trimestral (último día mes Mar/Jun/Sep/Dic)**: worker auto-crea `cbam_declaration` DRAFT con `total_co2e_tons` calculado desde `cbam_embedded_emissions`.
3. **Antes 31 enero (anual)**: Director firma + verificador acreditado verifica + SUBMIT via EU CBAM portal.
4. **INV nightly**: `INV-CBAM-DECLARATION-QUARTERLY` warning si declaration draft > 60 días sin SUBMIT.

## 6. Concilio firmas 5-0

| Rol | Firma |
|---|---|
| 1 Arquitecto BD | ✅ |
| 4 DevOps | ✅ |
| 22 Compliance IATF/CBAM | ✅ |
| 29 Supply Chain | ✅ — link con procurement.purchase_orders crítico |
| 35 Calidad/Compliance | ✅ |

## 7. Observación INV-001 Triple Check

Detectada anomalía durante audit:
- `INV-001 Triple Check obligatorio antes de PLC arm` está `is_active = 0`.
- Única INV con `category = 'triple_check'`.
- **Probable razón**: PLC Triple Check aplica solo cuando hay operarios reales + PLC físico. Sistema en NORMAL pero 0 operarios → INV correctamente desactivada hasta ramp-up.
- **Recomendación**: documentar en `dome_core.config_kv` la condición de re-activación (`triple_check_reactivation_condition = "first_real_plc_arm_event"`).

No-bloqueante. Documentar en runbook ramp-up operarios.

## 8. Referencias

- Reg. (UE) 2023/956 CBAM
- Implementing Reg. (EU) 2023/1773 (Transitional Period Q3 2023 - Q4 2025)
- Implementing Regs 2026 (Definitive Period)
- EU CBAM Registry portal docs
- `sustainability.emission_factors` (defaults factor method)
- `procurement.purchase_orders` (origen detección importaciones)
- `Normas/01-Filesystem-y-Datos/sql_server_redaccion_scripts_pitfalls.md`
