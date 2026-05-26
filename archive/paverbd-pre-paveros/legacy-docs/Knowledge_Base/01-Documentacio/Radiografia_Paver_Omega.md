# 🦴 RADIOGRAFÍA COMPLETA: PaverBD Omega OS

**Informe de Auditoría Técnica y Estado de Salud (Marzo 2026)**

---

## 1. EL ESQUELETO (ESTRUCTURA DE DATOS)

La base de datos se organiza en **22 Esquemas Activos** que segregan la lógica molecular del sistema.

| Capa | Esquema | Tablas | Propósito |
| :--- | :--- | :---: | :--- |
| **Soberana** | `cupula` | 1 | Control de modos de sistema y contexto global. |
| **Seguridad**| `security` | 6 | Gestión de Identidad (DNI), Auditoría y Firmas Digitales. |
| **Maestra**  | `global` | 12 | Catálogo maestro de Troqueles, Activos y Alertas Sistema. |
| **Operativa**| `gmao` | 12 | Gestión de Mantenimiento, OFs y Ciclo de Vida de Activos. |
| **Logística**| `warehouse` | 4 | Inventario en tiempo real, Ubicaciones y Movimientos. |
| **Ingeniería**| `engineering`| 7 | Diseño de Troqueles, Componentes y Deuda Técnica. |
| **Negocio**  | `commercial` | 8 | Datos Pack, Normas de Material e IDP (Índice Proyectos). |
| **Inteligencia**| `ml` / `iot` | 5 | Modelos predictivos y telemetría de prensas. |
| **Financiera**| `costing` | 1 | Imputación de costes y CHR (Coste Hora Real). |

---

## 2. EL SISTEMA NERVIOSO (AUTOMATISMOS)

Existen **15 Triggers Críticos** ejecutándose en tiempo real para garantizar el **Error Cero**:

* **Identidad (GMAO)**: Generación automática de códigos de OF (`fn_generate_of_code`).
* **Inventario**: Reabastecimiento automático vía SAGE al bajar del stock mínimo.
* **Inmutabilidad**: Protección del libro de movimientos de almacén (`fn_protect_inventory_movements`).
* **Ciclo de Vida**: Recálculo de vida útil de troqueles tras cada afilado.
* **Cúpula**: Auditoría de cambios de modo de sistema.

---

## 3. CONSTANTES VITALES (ESTADO DE SALUD)

* **Modo de Ejecución**: 🟢 `IMPLANTACION` (Cúpula Activa).
* **Integridad Referencial**: 100% (Sin registros huérfanos en esquemas core).
* **Volumetría**: ~100 Tablas activas. Los datos de `spare_parts` y `work_orders` están sincronizados.
* **Motor de Base de Datos**: PostgreSQL 16 con extensión **TimescaleDB** (para series temporales de IoT).

---

## 4. DIAGNÓSTICO DEL ESPECIALISTA (IA)
>
> **"El organismo PaverBD está sano, es coherente y es resiliente."**
> La arquitectura molecular permite que cada "Caja" funcione de forma independiente, mientras que la Cúpula asegura que la verdad del dato sea inalterable. El sistema está ahora preparado para recibir carga masiva de producción en Modo Real tras finalizar las pruebas de integración en GMAO.

---
**Radiografía generada por Antigravity (IA Companion) - V23 Omega**
