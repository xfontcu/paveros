---
name: feedback-ias-locales-bajo-ingenieria
description: Director 2026-06-01 PERMANENTE - todas las IAs locales del sistema viven bajo la carpeta Ingenieria (departamento dueno de la infraestructura IA). Aplica combinado con DRY-no-duplicar.
metadata: 
  node_type: memory
  type: feedback
  originSessionId: 2fadb703-9d1e-4c3d-84bd-bafcd22c1841
---

# IAs locales TODAS bajo Ingenieria (Director 2026-06-01 PERMANENTE)

**Regla**: TODAS las IAs locales del Grupo Paver viven dentro de un unico arbol bajo el departamento `Ingenieria`. No hay carpetas `_IA-Local-*` desperdigadas por otros departamentos.

**Why** (Director 2026-06-01): tras decidir DRY constitucional (no duplicar nombres ni contenido), el Director confirma que las IAs locales -responsabilidad de Ingenieria- viven todas en un solo arbol bajo `Ingenieria/IAs/`. Esto:

1. Cumple DRY (una sola carpeta `IAs/` en todo el monorepo).
2. Refleja la responsabilidad organizativa: Ingenieria es el dueno de la infraestructura IA.
3. Facilita la gobernanza del mesh: un solo nodo de coordinacion + visibility total.
4. Coherente con [[paveros-arquitectura-enjambre-objetivo]] y [[feedback-ia-secundaria-todas-cajas-tier-completo]] (TIER 0+1 obligatorio donde se necesite, pero gestionado desde Ingenieria).

**How to apply**:

1. **Estructura unica `GrupPaver/departamentos/Ingenieria/IAs/`** con jerarquia interna:
   ```
   GrupPaver/
   |- departamentos/
   |  |- Ingenieria/
   |  |  |- IAs/
   |  |  |  |- README.md
   |  |  |  |- _IA-Grupo-32b/                (modelo principal del Grupo)
   |  |  |  |- Empresas/
   |  |  |  |  |- IA-Paver/
   |  |  |  |  |- IA-Relem/
   |  |  |  |  \- IA-Fontime/
   |  |  |  |- Cajas/                         (por dominio departamental)
   |  |  |  |  |- IA-Administracion/
   |  |  |  |  |- IA-Calidad/
   |  |  |  |  |- IA-Ingenieria/              (la del propio depto)
   |  |  |  |  |- IA-Produccion/
   |  |  |  |  \- ...
   |  |  |  |- Subcajas/                      (por dominio especifico)
   |  |  |  |  |- IA-Recambios/
   |  |  |  |  |- IA-Mantenimiento-Troqueles/
   |  |  |  |  |- IA-Mecanizados/
   |  |  |  |  |- IA-Comercial/
   |  |  |  |  |- IA-Compras/
   |  |  |  |  \- ...
   |  |  |  \- mesh-topology.yaml             (toda la topologia mesh en un solo archivo)
   ```

2. **NO crear carpetas `_IA-Local-*` fuera de este arbol**. Si una caja necesita "su" IA, se referencia logicamente desde `IAs/Cajas/IA-<dominio>/` pero el contenido vive ahi, no replicado.

3. **mesh-topology.yaml** unico para todo el Grupo: lista todos los peers, modelos, heartbeats, federated. Single source of truth.

4. **Excepcion documentada**: `enjambre/<empresa>/caja-NN-<dominio>/modelos-ia/` (estructura ya constitucional de las 88 cajas fisicas del enjambre) sigue como esta por ser arquitectura mesh distribuida (ADR-025) y no monorepo organizativo. El `GrupPaver/Ingenieria/IAs/` es la vista de **gobernanza organizativa**; `enjambre/` es la vista de **arquitectura fisica**.

5. **Aplicacion retroactiva al GrupPaver 2026-06-01**:
   - La version actual con `_IA-Local-Ingenieria/` ya en su sitio dentro de Ingenieria es la base correcta.
   - Las `09-IA-Local/` que poblamos en subcajas (Recambios, Mecanizados, etc.) deben moverse a `GrupPaver/departamentos/Ingenieria/IAs/Subcajas/IA-<nombre>/`.
   - Las IAs de Calidad, Administracion, Produccion (que no se llegaron a crear porque la directiva era "solo Ingenieria tiene IAs") ahora se diseñan dentro de `IAs/Cajas/IA-<nombre>/`.

Ver tambien:
- [[feedback-dry-constitucional-no-duplicar]] - DRY constitutional
- [[paveros-arquitectura-enjambre-objetivo]] - arquitectura enjambre
- [[feedback-ia-secundaria-todas-cajas-tier-completo]] - TIER 0+1
- [[feedback-enjambre-mesh-aprendizaje-bidireccional-seguridad]] - mesh ADR-036
