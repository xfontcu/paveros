# V714 Sonnet CC V6.3 obsoleto - 2026-06-03

**Razón obsoleto**: Sonnet CC redactó V714 alineado con **Manual MDCT v6.3 (proveedores externos)**.

Director corrigió 2026-06-03 14:xx: "v714 tiene que leer el manual V6.4, en el se especifica la codificación de los componentes de los troqueles".

**Manual V6.4 ≠ V6.3**:
- V6.3 = contrato externo proveedores (POSICIÓN-Nº TROQUEL-REVISIÓN-LOTE)
- V6.4 = smart-coding INTERNO PaverOS (POS-DescCamel-REV-NTroquel)

**Bugs encontrados V714 Sonnet CC**:
1. Asume formato V6.3 obsoleto vs Director quiere V6.4
2. Asume columna mdct_v63_code sin CREATE (DRY-RUN falló)
3. SCHEMABINDING UDF mal escrito (parser invalidado)

**Reemplazado por**: V714_smart_code_v64_compliance.sql (Opus redactó alineado V6.4 + V481 + smart_code_obligatorio.md).

**Conservado por**: ADR-041 5S filesystem · nunca borrar · memoria feedback_nunca_borrar_mover_a_obsoleto.
