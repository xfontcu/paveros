# RB02 — Consumo de Recambio por OT de Mantenimiento

## Proposito

Registrar el consumo de un recambio al usarlo en una orden de trabajo,
decrementando stock en BD de forma atomica y trazable.

## Alcance

Toda salida de almacen de recambios vinculada a una OT de mantenimiento o produccion.

## Responsabilidades

- Ejecutor: Tecnico Almacen Recambios (escaneo QR)
- Validacion: automatica (constraint stock >= 0)
- Registro BD: automatico al confirmar escaneo

## Proceso

### Paso 1 — Vincular a OT

Escanear QR de la OT en frontend `/almacen/consumo`.
El sistema muestra la OT con lista de materiales previstos (si existe BOM).

### Paso 2 — Escanear recambio

Escanear QR de la pieza a consumir.
Sistema verifica: stock_quantity >= qty_requested.

Si stock insuficiente:
- Alerta inmediata en frontend
- IA lanza propuesta reposicion urgente (`ai.proposals`)
- Operario puede consumir de "reserva BCP" si existe

### Paso 3 — Confirmar cantidad

Slider para cantidad (no texto libre). Default: 1.

### Paso 4 — Transaccion BD atomica

```sql
BEGIN TRANSACTION;

-- Verificar stock actualizado (optimistic lock V394)
DECLARE @current_stock INT;
SELECT @current_stock = stock_quantity
FROM recambios.spare_parts WITH (UPDLOCK)
WHERE id = @spare_part_id;

IF @current_stock < @qty_requested
    THROW 50001, 'Stock insuficiente', 1;

UPDATE recambios.spare_parts
SET stock_quantity = stock_quantity - @qty_requested,
    last_consumed_at = GETDATE()
WHERE id = @spare_part_id;

INSERT INTO recambios.consumption_log (
    spare_part_id, work_order_id, qty_consumed,
    consumed_by_staff_id, consumed_at, company_id
) VALUES (@spare_part_id, @wo_id, @qty_requested,
    @staff_id, GETDATE(), @company_id);

COMMIT;
```

### Paso 5 — Verificacion reposicion automatica

Post-consumo el sistema evalua:
```
IF stock_quantity <= reorder_point THEN
    INSERT ai.proposals (tipo=REORDER_NEEDED, urgency=calcular)
```

## Casos especiales

- Consumo de ultima unidad: alerta CRITICA inmediata
- Consumo de recambio sin OT (urgencia): permitido con justificacion seleccionable
- Consumo de recambio no aprobado PPAP: BLOQUEADO (constraint BD)

## Referencias

- `recambios.spare_parts`, `recambios.consumption_log`
- ADR-014 (optimistic lock)
- V590 BCP stock minimo criticos
