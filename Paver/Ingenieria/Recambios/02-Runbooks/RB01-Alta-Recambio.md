# RB01 — Alta Nuevo Recambio en Catalogo

## Proposito

Registrar una nueva referencia de recambio en PaverBD garantizando Zero-Typing,
codificacion PAV-N/F/S correcta y validacion MDCT.

## Alcance

Cualquier componente de troquel nuevo que no existe en `master.normalized_components`.

## Responsabilidades

- Iniciador: Tecnico Recambios o Mantenimiento (escaneo QR)
- Validacion MDCT: IA automatica + revision HITL
- Aprobacion: Responsable Recambios
- Firma: RFID o QR biometrico

## Proceso paso a paso

### Paso 1 — Verificar que no existe

```sql
-- Buscar por referencia fabricante
SELECT id, paver_internal_code, description_es, steel_grade, coating
FROM master.normalized_components
WHERE manufacturer_ref = @manufacturer_ref
AND is_active = 1;

-- Buscar por descripcion semantica (IA: nomic-embed-text)
-- Si similitud > 85%: mostrar al operario para confirmar si es duplicado
```

### Paso 2 — Determinar tipo de codigo PAV

- PAV-N: componente de catalogo estandar (Meusburger/Hasco/Fibro)
- PAV-F: componente fabricado internamente por Paver
- PAV-S: servicio / subconjunto (no pieza individual)

### Paso 3 — Alta via frontend (Zero-Typing)

Frontend: `/ingenieria/recambios/nuevo`
1. Escanear QR del fabricante o seleccionar de dropdown catalogo proveedor
2. IA ofrece 5 descripciones similares del catalogo -> seleccionar
3. IA recomienda steel_grade + coating segun stamped_material_id -> seleccionar
4. Confirmar dimensiones: seleccionar de tabla estandar (no texto libre)
5. Proveedor: seleccionar de lista homologados
6. Stock inicial: slider (0 = solo catalogo, no stock fisico aun)
7. Stock minimo: acepta sugerencia IA Hadley-Whitin o ajusta con slider

### Paso 4 — Validacion automatica MDCT

La IA (validador-MDCT.md) verifica:
- Codificacion POSICION-TROQUEL-REVISION-LOTE correcta
- Compatibilidad steel_grade + coating + stamped_material_id
- Campos obligatorios IATF presentes

Si errores: mostrar al operario con explicacion. No bloquear (WARNING) o bloquear (ERROR).

### Paso 5 — Aprobacion HITL y generacion PAV-N/F/S

El Responsable Recambios aprueba en `/ia/proposals`.
El sistema genera el codigo PAV-N/F/S atomicamente (SP UPDLOCK, V609).

### Paso 6 — Audit trail

Todos los campos quedan registrados en:
- `master.normalized_components` (la propia fila)
- `nexus.change_log` (audit trail con staff_id + timestamp)
- `ai.ia_interactions` (interaccion IA que apoyo el alta)

## Tiempo esperado

< 5 minutos para referencia existente en catalogo proveedor.
< 15 minutos para componente nuevo sin precedente.

## Referencias

- project_paveros_paver_internal_code_v609.md (codigos PAV)
- _IA-Local-Ingenieria/prompts/validador-MDCT.md
- 09-IA-Local/prompts/zero-typing-recambios.md
- 09-IA-Local/prompts/material-coating-recommend.md
