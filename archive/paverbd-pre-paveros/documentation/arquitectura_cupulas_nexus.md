# Arquitectura: Cúpulas Cuánticas + Nexus Boxes

## 1. CONCEPTUAL - Cómo funciona

```
                    ┌─────────────────────────────────────┐
                    │   USUARIO EN SESIÓN JWT             │
                    │  - user_id                          │
                    │  - company_id (empresa)             │
                    │  - security_level (L0-L5)           │
                    │  - rol (admin, operador, etc)       │
                    └──────────────┬──────────────────────┘
                                   │
                      ┌────────────▼────────────┐
                      │  SESSION_CONTEXT SET   │
                      │  (Middleware)          │
                      └────────────┬────────────┘
                                   │
          ┌────────────────────────┼─────────────────────────┐
          │                        │                         │
    ┌─────▼─────┐         ┌──────▼──────┐         ┌────────▼────────┐
    │ CÚPULA 1  │         │ CÚPULA 2    │  ...    │ CÚPULA 17       │
    │(Seguridad)│         │(Finanzas)   │         │(Sostenibilidad) │
    └─────┬─────┘         └──────┬──────┘         └────────┬────────┘
          │                      │                        │
          ├─ scope_id (UUID)    ├─ scope_id             ├─ scope_id
          ├─ Permisos           ├─ Presupuestos         ├─ Reportes ESG
          ├─ Auditoría          ├─ Aprobaciones         ├─ Certificados
          └─ RLS Policies       └─ Límites              └─ Compliance
                                                    
          ┌──────────────────────────────────────────┐
          │  NEXUS BOXES (Jerárquicas)               │
          │                                          │
          │  ┌─ Empresa 20 (Paver)                  │
          │  │  ├─ Dpto Producción                  │
          │  │  │  ├─ Máquina PRENSA-001            │
          │  │  │  ├─ Máquina PRENSA-002            │
          │  │  │  └─ Troquel M-0052                │
          │  │  ├─ Dpto Ingeniería                  │
          │  │  │  ├─ Troquel M-0052                │
          │  │  │  ├─ Componente CARCASA-A          │
          │  │  │  └─ Componente NÚCLEO-B           │
          │  │  └─ Dpto Mantenimiento               │
          │  │     └─ OT-2026-001, OT-2026-002      │
          │  └─ Empresa 30 (Relem)                  │
          │     ├─ Dpto Producción                  │
          │     └─ Máquinas, Troqueles...           │
          └──────────────────────────────────────────┘
```

---

## 2. TABLA: Mapeo Cúpulas → Schemas SQL

| # | Cúpula | Schema | Scope | Función | Permisos |
|---|--------|--------|-------|---------|----------|
| 1 | **Seguridad** | `dome_iam` | dome_security | Autenticación, Logs, MFA | L5 (admin) |
| 2 | **Gobernanza** | `dome_core` | dome_governance | Roles, DOME ciclos, Gates | L4 (supervisor) |
| 3 | **Cuántica** | `dome_quantum` | dome_quantum | Cascadas multiverse, predicción | L3+ (operador avanzado) |
| 4 | **Finanzas** | `commercial` | commercial_finance | Presupuestos, Aprobaciones | L3 (comprador) |
| 5 | **Calidad** | `quality` | quality_control | SPC, AQL, Inspecciones | L2 (revisor) |
| 6 | **RRHH** | `rrhh` | hr_department | Personas, Competencias, IFC | L2 (jefe dpto) |
| 7 | **Logística** | `logistics` | supply_chain | Proveedores, Entregas | L2 (logística) |
| 8 | **Ingeniería** | `engineering` | engineering_office | Troqueles, Componentes, VISI | L2 (ingeniero) |
| 9 | **Producción** | `production` | production_floor | OFs, OTs, Fases, Máquinas | L2 (operador) |
| 10 | **Mantenimiento** | `maintenance` | maintenance_ops | Equipos, Recambios, Documentos | L2 (mecánico) |
| 11 | **Conocimiento** | `rdi` | knowledge_base | Lecciones, Patentes, Diseños | L1 (lector) |
| 12 | **Comercial** | `commercial` | sales_channel | Clientes, Cotizaciones, Pedidos | L2 (vendedor) |
| 13 | **Cumplimiento** | `compliance` | regulatory | GDPR, Auditorías, Retención | L4 (legal) |
| 14 | **Sustentabilidad** | `sustainability` | esg_reporting | Huella, Energía, Reciclaje | L2 (ambiental) |
| 15 | **Trazabilidad** | `nexus` | digital_thread | IoT, Ciclo vida, Eventos | L1 (broadcast) |
| 16 | **Inteligencia** | `ai` | machine_learning | Modelos, Análisis, Predicciones | L3 (data scientist) |
| 17 | **PGO/Kaizen** | `pgo_system` | organizational_culture | 5S, Sugerencias, Reconocimientos | L1 (todos) |

---

## 3. ÁRBOL JERÁRQUICO: Nexus Boxes

```sql
-- Vista: dome_core.v_nexus_hierarchy (20 niveles profundidad)

Empresa (box_id)
  ├─ Departamento (box_id)
  │  ├─ Función (box_id)
  │  │  ├─ Recurso (box_id)
  │  │  │  └─ Sub-recurso (box_id)
  │  │  └─ Proceso (box_id)
  │  └─ Centro de Costo (box_id)
  ├─ Máquina (box_id)
  │  ├─ Componentes de máquina (object_index)
  │  ├─ Programas CNC (object_index)
  │  └─ Logs de operación (object_index)
  ├─ Troquel (box_id)
  │  ├─ Componentes (object_index)
  │  ├─ Instancias montadas (object_index)
  │  ├─ Ciclo de vida (object_index)
  │  └─ Afilados (object_index)
  └─ Orden de Fabricación (box_id)
     ├─ Fase (object_index)
     │  ├─ Sub-fases (object_index)
     │  └─ Trabajadores asignados (object_index)
     └─ Documentos (object_index)
        ├─ Planos
        ├─ Especificaciones
        ├─ Informes QC
        └─ Autorizaciones
```

---

## 4. CUÁNTICA: Cascada Multiverse

```
                    ┌───────────────────────────────┐
                    │  DOME QUANTUM SCOPE           │
                    │  (dome_quantum_scopes)        │
                    └───────────┬───────────────────┘
                                │
        ┌───────────────────────┼───────────────────────┐
        │                       │                       │
   ┌────▼────┐            ┌─────▼─────┐          ┌─────▼─────┐
   │UNIVERSO │            │UNIVERSO   │          │UNIVERSO   │
   │EMPRESA  │            │DPTO       │          │MÁQUINA    │
   │(Paver)  │            │(Produc)   │          │(PRENSA-01)│
   └────┬────┘            └─────┬─────┘          └─────┬─────┘
        │                       │                      │
        ├─ Restricciones:       ├─ Restricciones:     ├─ Restricciones:
        │  ├─ Presupuesto       │  ├─ Capacidad       │  ├─ Presión máx
        │  ├─ Recursos          │  ├─ Personal        │  ├─ Temperatura
        │  ├─ Reglamentos       │  └─ Equipos         │  └─ Velocidad
        │  └─ Sostenibilidad    │                     │
        │                       │                     │
        ├─ Cascada:            ├─ Cascada:           └─ Cascada:
        │  "Si dpto X falla,   │  "Si máquina        "Si presión
        │   redireccionar       │   se cae, usar      excede,
        │   a empresa Y"        │   máquina backup"   parar prensa"
```

**Flujo de datos:**
1. Usuario entra con `company_id=20` (Paver)
2. Middleware crea `SESSION_CONTEXT` (user_id, company_id, security_level)
3. Query a `nexus.object_index` filtra por `box_id` de Paver
4. RLS policy aplica: `WHERE company_id = 20 OR shared_with_company = 20`
5. Si usuario intenta acceder máquina de Relem → **404 (no aparece)**
6. Si usuario intenta INSERTAR en máquina de Relem → **Permission denied**

---

## 5. RELACIONES CRUZADAS: Cúpula → Nexus

```
CÚPULA SEGURIDAD (dome_iam)
  ├─ dome_iam.permissions (scope_id = dome_security)
  │  └─ enlaza con dome_iam.role_permissions
  │     └─ asignadas a dome_iam.roles (admin, operador, etc)
  │        └─ asignadas a staff (user_id)
  │           └─ vinculadas a nexus.object_index (personal del dpto X)
  │
  └─ dome_iam.audit_ledger (scope_id = dome_security)
     └─ registra TODA acción (CREATE, UPDATE, DELETE)
        └─ vinculada a nexus.change_log (quién cambió qué)

CÚPULA FINANZAS (commercial)
  ├─ commercial.quotations (scope_id = commercial_finance)
  │  ├─ vinculada a engineering.dies (troquel M-0052)
  │  ├─ vinculada a product_versions (precio, costo material)
  │  └─ vinculada a nexus.object_index (die_id=box_id)
  │     └─ Cascada: "Si Die está deprecada, no cotizar"
  │
  └─ commercial.invoices (scope_id = commercial_finance)
     └─ vinculada a production.production_orders
        └─ vinculada a nexus.object_index (OF_id=box_id)

CUÁNTICA (dome_quantum)
  ├─ dome_quantum_scopes (empresa, dpto, máquina)
  ├─ dome_quantum_constraints (restricciones por universo)
  ├─ dome_quantum_transitions (cambios de estado)
  └─ dome_quantum_messages
     └─ registra "Si X entonces Y en universo Z"
```

---

## 6. CÓDIGO SQL: Consulta Jerárquica

```sql
-- Traer TODOS los objetos de empresa 20 (Paver) incluyendo sub-recursos

SELECT 
    oi.object_id,
    oi.object_type,
    oi.entity_id,
    oi.box_id,
    nb.box_name,
    nb.parent_box_id,
    nb.level,
    oi.created_by,
    oi.created_at
FROM nexus.object_index oi
INNER JOIN nexus.nexus_boxes nb ON oi.box_id = nb.id
WHERE 
    -- RLS: Solo objetos de empresa 20
    nb.id IN (
        SELECT id FROM nexus.nexus_boxes 
        WHERE root_box_id = (
            SELECT id FROM nexus.nexus_boxes 
            WHERE box_type = 'empresa' 
            AND entity_id = '20'  -- company_id
        )
    )
    -- RLS: Solo si usuario tiene permiso de lectura en scope
    AND EXISTS (
        SELECT 1 FROM dome_iam.role_permissions rp
        INNER JOIN dome_iam.permissions p ON rp.permission_id = p.id
        WHERE p.scope_id IN (
            SELECT scope_id FROM dome_core.scope_mappings
            WHERE box_id = nb.id
        )
        AND rp.role_id IN (
            SELECT role_id FROM dome_iam.staff_roles
            WHERE staff_id = SESSION_CONTEXT(N'user_id')
        )
    )
ORDER BY nb.level, nb.box_name;
```

---

## 7. TABLA: Distribución de Datos

| Schema | Tablas | Registros Típicos | Box Type | Scope |
|--------|--------|-------------------|----------|-------|
| `dome_iam` | 8 | 150 (roles, permisos) | - | dome_security |
| `dome_core` | 12 | 50 (scopes, gates) | - | dome_governance |
| `dome_quantum` | 6 | 20 (restricciones) | - | dome_quantum |
| `nexus` | 5 | 1,000+ (object_index) | empresa, dpto, máquina | digital_thread |
| `box00_adn` | 6 | 56 (staff, orgs) | empresa, dpto, función | - |
| `engineering` | 9 | 150 (dies, componentes) | troquel, componente | engineering_office |
| `production` | 8 | 500+ (OFs, fases) | of, fase | production_floor |
| `maintenance` | 10 | 1,000+ (documentos, OTs) | work_order, document | maintenance_ops |
| `commercial` | 7 | 300 (clientes, cotizaciones) | customer, quotation | sales_channel |
| `quality` | 6 | 5,000+ (inspecciones) | inspection, nc | quality_control |

---

## 8. FLUJO: Query de Usuario → RLS → Resultado

```
Usuario hace: GET /api/v1/dies (listar troqueles)
               │
               ├─ Middleware:
               │  ├─ Extrae JWT
               │  ├─ Valida firma
               │  ├─ Lee user_id, company_id, security_level
               │  └─ SET SESSION_CONTEXT(user_id, company_id, security_level)
               │
               ├─ Route handler:
               │  ├─ require_security_level(2) → usuario L2? ✓
               │  ├─ get_current_user() → extrae company_id
               │  └─ Construye query:
               │
               ├─ Database.execute_query():
               │  SELECT d.* FROM engineering.dies d
               │  WHERE 
               │    d.company_id = SESSION_CONTEXT(N'company_id')  -- RLS ✓
               │    AND d.is_active = 1
               │  ORDER BY d.created_at DESC
               │
               ├─ SQL Server:
               │  ├─ Evalúa RLS predicate:
               │  │  CREATE SECURITY POLICY engineering_dies_policy
               │  │    ADD FILTER PREDICATE rls_filter_dies(company_id)
               │  │      ON engineering.dies;
               │  │
               │  │  ALTER FUNCTION rls_filter_dies()
               │  │    RETURNS TABLE (company_id GUID)
               │  │    AS RETURN 
               │  │    SELECT SESSION_CONTEXT(N'company_id') AS company_id
               │  │
               │  └─ Retorna SOLO dies de company_id=20
               │
               └─ Frontend:
                  └─ Recibe [M-0052, M-0053, ...] (solo Paver)
                     User 30 (Relem) nunca ve M-0052
```

---

## 9. SEGURIDAD: Capa por Capa

```
┌─────────────────────────────────────────────────────────┐
│ Capa 1: AUTENTICACIÓN (JWT)                             │
│ - Firma HMAC(payload, secret) verifica usuario auténtico│
└─────────────────────────────────────────────────────────┘
                        ↓
┌─────────────────────────────────────────────────────────┐
│ Capa 2: AUTORIZACIÓN (Permisos + Roles)                │
│ - ¿Rol 'operador' tiene 'documents.view'?               │
│ - Scope: ¿Permiso en 'engineering_office' o 'HR'?      │
└─────────────────────────────────────────────────────────┘
                        ↓
┌─────────────────────────────────────────────────────────┐
│ Capa 3: RLS (Row Level Security)                        │
│ - Tabla dies: ¿die.company_id = SESSION_CONTEXT?        │
│ - Tabla staff: ¿staff.department_id en mis boxes?       │
└─────────────────────────────────────────────────────────┘
                        ↓
┌─────────────────────────────────────────────────────────┐
│ Capa 4: ENCRIPTACIÓN (TDE)                              │
│ - Datos en reposo encriptados con AES-256               │
│ - Datos en tránsito: HTTPS/TLS 1.3                      │
└─────────────────────────────────────────────────────────┘
```

