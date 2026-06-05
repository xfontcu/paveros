---
name: smart-code-obligatorio-pieza
description: CONSTITUCIONAL Director 2026-05-25 — toda pieza/componente DEBE tener la codificación smart-code MDCT 4.3.35 visible. Sin smart-code no se considera identificable.
metadata: 
  node_type: memory
  type: feedback
  originSessionId: 22a4d20f-b3e7-49f9-b32c-e2d1806723c0
---

**Regla constitucional**: Cada pieza (componente de troquel) tiene que tener la codificación **smart-code** MDCT 4.3.35 visible. El smart-code es la identidad funcional de la pieza, no un campo opcional.

**Why**: Director 2026-05-25 sesión M-1234/M-2395 — "grabate a fuego que la pieza tiene que tener la codificación smart-code". Sin smart-code no hay trazabilidad IATF, no hay grabado posible (MDCT 4.3.35), no hay sistema de recambio reconocible. Es contractual con proveedores y obligatorio en IATF 16949.

**How to apply**:

Formato smart-code **4 segmentos** para `engineering.die_components` (definición):
```
Posición - DescripciónCamelCase - Revisión - NºTroquel
1100     - PostizoMatriz        - //       - 1234
```

Reglas de los 4 segmentos:
- **Posición**: código numérico 4 dígitos según MDCT 4.3.1 (1000-3999) — Posición Field2 Recanvis o prefijo Definition
- **Descripción**: campo Field3 Recanvis convertido a CamelCase (sin espacios). Si vacío → `_` placeholder
- **Revisión**: `//` si pieza original (Field4 Recanvis vacío), sino el texto VISI
- **NºTroquel**: Util Nº sin prefijo `M-` (ej. `M-2395` → `2395`)

**Lote** se añade en `engineering.spare_parts` (instancia física) al fabricar:
```
1100-PostizoMatriz-//-1234-00   ← 5 segmentos en spare_parts, lote=00 primera fabricación
```

Aplicar en:
- Frontend `pages/ComponentDetail.tsx` — header con smart-code prominente
- Frontend `pages/ComponentList.tsx` — columna principal smart-code
- Frontend wizard `/visi/import` — columna preview muestra smart-code antes de importar
- BD `engineering.die_components.smart_code_canonical` (V481 pendiente — columna NVARCHAR(100) + trigger)
- Cualquier export/dashboard de componentes

Si una pieza no tiene smart-code construible (falta Posición o Util Nº), NO se considera importable.

Ver también [[paverbd-manual-mdct-v63]] (sección 4.3.35) · [[session-2026-05-25-mdct-visi-v474-v479]]
