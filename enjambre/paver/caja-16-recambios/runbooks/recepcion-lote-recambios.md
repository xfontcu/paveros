# Runbook — Recepción lote recambios proveedor

**Caja**: paver/caja-16-recambios
**Frecuencia**: cada vez llega envío proveedor
**Compliance**: IATF 16949 §8.5.2 trazabilidad + VDA 2 PPAP + MDCT v6.3
**Última revisión**: 2026-05-30 por Experto 19 Recambios + 41 MDCT

## Pre-recepción (cuando supplier confirma envío)

1. Caja-05 Compras notifica via mesh: `recambios.shipment-incoming`
2. Caja-16 prepara recepción:
   - Genera lote_id provisional
   - Reserva ubicación stock física (caja-17 Stock)
3. Imprime checklist papel BCP-FORM-02 (backup) + QR para tablet

## Recepción física (operario L3+)

### Paso 1 — Verificación física (zero-typing)

1. Operario abre app móvil PaverOS → modo "Recepción"
2. Escanea QR del albarán supplier (cámara → `paverbd-vision` decodifica)
3. Sistema vincula con purchase_order_id pendiente

### Paso 2 — Conteo por componente

4. Para cada item del envío:
   - Escanea QR/código del item
   - `paverbd-vision` lee smart-code MDCT estampado pieza
   - Si no smart-code visible → operario foto + sistema OCR via paverbd-vision
   - `paverbd-sku-classifier` propone match en master.spare_parts
   - Operario confirma o corrige

### Paso 3 — Inspección visual calidad

5. Operario inspecciona:
   - Daños transporte (sí/no + foto si sí)
   - Identificación correcta (sí/no)
   - Cantidad recibida vs PO (input numérico via teclado numérico tablet)
6. Caja-19 GMAO-Utillaje notificada si componente reemplazo OT pendiente

### Paso 4 — Smart-code MDCT (constitucional Director)

7. **OBLIGATORIO** asignar smart-code formato POSICIÓN-TROQUEL-REVISIÓN-LOTE
   - Ejemplo: A001-M2395-00-L240530
   - Lote = fecha recepción YYMMDD
8. Si componente NO tiene smart-code estampado → operario marca con grabadora láser caja-15

### Paso 5 — Aceptación inspector calidad (si requerido)

9. Si componente PPAP-controlled (VDA 2):
   - caja-09 Calidad notificada
   - Inspector L4+ verifica con instrumentos (caja-21 Metrología)
   - Firma WebAuthn aceptación
   - Si rechaza → reorder + claim supplier (caja-22 Postventa)

## Post-recepción digital

10. Sistema graba `stock_movements`:
    - movement_type = 'input'
    - lot_id + smart_code + work_order_id (si reservado)
    - audit_ledger event firmado hash chain
11. Stock actualizado caja-17
12. Si componente cubre alerta BCP previa → action_item P1 cerrado
13. Caja-05 Compras notificada `received` → cierre PO + payment trigger

## Compliance evidence auto-generado

- IATF 8.5.2: smart-code persiste cadena trazabilidad
- VDA 2: PPAP signature inspector
- ISO 9001 §8.5.5: preservación firmada
- Audit ledger cadena hash inmutable
- Cosign signature en `compliance/iatf_evidence/<date>-recepcion-lote-XXX.json`

## Si supplier no homologado (excepción)

- Caja-26 Auditor externo notificada
- Director ROL47 firma override temporal
- PPAP urgente programado caja-09 Calidad
- Documentar excepción IATF (cláusula 8.4)
