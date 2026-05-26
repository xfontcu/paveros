# Known issues PRODUCTIVA — requieren intervención humana

## 1. FK `FK_payment_entries_invoice_id` not_trusted

**Estado**: Aceptado como not-trusted. NO auto-resolver desde código.

**Detalle**:
- Tabla: `commercial.payment_entries`
- Fila huérfana: `id = 14763986-1CF0-453E-A582-781EFE3632C8`
- `invoice_id` apunta a `A0000001-0001-4000-8001-000000000008` (factura no existe en `commercial.internal_invoices`)
- Importe: **208.120,00 €**
- Reference: `SEPA-GES-20260420-001`
- Fecha pago: 2026-04-20

**Por qué no se auto-corrige**:
- Es un pago contable real. NULL-out del invoice_id sin justificación contable rompería trazabilidad SEPA y podría causar discrepancias en cuadre con banco.
- Posibilidades:
  1. La factura fue borrada por error y debe restaurarse.
  2. El payment_entry fue importado antes de su factura (timing race) — la factura podría regenerarse.
  3. Error de tipeo en el invoice_id del SEPA.

**Acción requerida**:
- **Responsable**: Equipo contable + Finanzas
- **Plazo**: Antes del próximo cierre mensual
- **Resolución posible**:
  ```sql
  -- Opción A: Restaurar factura desde backup contable externo
  INSERT INTO commercial.internal_invoices (id, ...) VALUES ('A0000001-0001-4000-8001-000000000008', ...);
  -- Opción B: Reasignar pago a factura correcta
  UPDATE commercial.payment_entries SET invoice_id = '<id_correcto>' WHERE id = '14763986-...';
  -- Opción C: NULL-out con justificación contable
  UPDATE commercial.payment_entries SET invoice_id = NULL, notes = 'Huerfano histórico — anulado YYYY-MM-DD por <responsable>' WHERE id = '14763986-...';
  ```
- Tras resolver, ejecutar:
  ```sql
  ALTER TABLE commercial.payment_entries WITH CHECK CHECK CONSTRAINT FK_payment_entries_invoice_id;
  ```

**Actualización 2026-05-11**: investigación V277 detectó que la fila huérfana SÍ tiene match en `commercial.invoices` (no `internal_invoices`). El FK actual apunta a tabla incorrecta. V277 lista para aplicar redirige FK a `commercial.invoices`:
```
! sqlcmd -S "PAVER-TEC-6" -d PaverBD -E -i "F:\PaverBD\production\database\migrations\regenerated_v227_v233\V277_fix_payment_entries_fk_target.sql" -b
```

## 2. Huérfanos detectados por V279 (FKs nuevas)

V279 creó 85 FKs nuevas. 2 tablas con huérfanos NO se forzaron (cero parches):

### 2.1 `master.press_adjustments.of_id` — 5 huérfanos
Apuntan a OFs que ya no existen en `maintenance.manufacturing_orders`. Probable causa: OFs canceladas + purged, dejando ajustes registrados sin parent. Investigar: ¿los ajustes son legítimos históricos (preservar) o pueden NULL-out?

Query diagnóstico:
```sql
SELECT pa.* FROM master.press_adjustments pa
WHERE pa.of_id IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM maintenance.manufacturing_orders mo WHERE mo.id = pa.of_id);
```

### 2.2 `commercial.internal_invoices.of_id` — 2 huérfanos
2 facturas internas inter-company referencian OFs que ya no existen. Probable causa similar.

**Acción**: equipo contable/producción decide preservar vs NULL-out con justificación documentada.
