# REGISTRO DE CONVERSACIÓN PAVER OMEGA OS - 12 DE MARZO DE 2026
# ================================================================================
# AGENTE: Claude Code (Opus 4.6)
# OBJETIVO: Análisis completo y decisión estratégica de recrear BD desde cero (v27)
# ESTADO: Análisis completado. Pendiente de ejecución.
# ================================================================================

## 1. Contexto Inicial
El usuario solicita construir la capa de aplicación (FastAPI + React) para PaverBD, empezando por el módulo GMAO con troqueles como piedra angular. Se pide que la BD tenga excelencia máxima cumpliendo todos los requisitos documentados.

## 2. Stack Tecnológico Decidido
- **Backend**: FastAPI (Python)
- **Frontend**: React (responsive: PC, Tablet, Móvil)
- **BD**: SQL Server (mantener motor existente)
- **Módulo inicial**: GMAO (Caja 16) con troqueles como centro

## 3. Documentación Analizada
Se han leído y analizado TODOS los archivos de requisitos en F:\PaverBD:
- LA_BIBLIA_PAVER_OMEGA.txt (4 Pilares, PGO, Error Cero)
- CONSTITUCION_PAVER.txt (Leyes innegociables, 50 años, TISAX)
- Decalogo_Base_Datos_Perfecta.md (UUID, Add-Only, RLS, Binario Cero)
- Libro_Maestro_PaverBD_Omega_OS.txt (41 Cajas, 42 Motores, CHR)
- DEFINICION_DATOS_COMPONENTES.md (Smart Coding V6.4, BOM, RUR)
- DEFINICION_DATOS_CADENA_VALOR.md (Clientes, Ofertas, Piezas, Troqueles)
- PROMPT_Definicion_Troquel.md (Parámetros geométricos, prensa)
- PROMPT_Recambios_Troqueles.txt (23 tablas, costes, Planner, 16 SPs)
- Filosofia_BaseDatos_Paver_Omega.txt (Principios, Roles, TISAX L4)
- PROMPT_Definicion_Cadena_Valor.md (Herencia cascada)
- Arquitectura_Molecular_PaverOS_Completo.md (41 Cajas, 42 Motores)
- Jerarquia_Molecular_V26_Omega.txt (Cúpula V26, 3 modos, 5 niveles)

## 4. Inventario v26 SQL Server
- **45 archivos SQL** en v26_despliegue (~13.460 líneas)
- **39 archivos** en 01_Esquema_Molecular_Cajas
- **4 archivos** en 03_NEXUS_Despliegue_Maestro (deploys certificados)
- **2 archivos** en 05_Validacion_QA (tests de sintaxis)

## 5. Diagnóstico de v26
### Problemas detectados:
1. Construida incrementalmente (inconsistencias de naming)
2. 4 versiones del deploy (confusión sobre cuál es la verdad)
3. Refuerzos apilados (041-048) como parches
4. Naming mixto (PascalCase + snake_case + camelCase)
5. Sin capa de aplicación en mente
6. Motores como stored procedures (acoplamiento BD-lógica)

## 6. Decisión: RECREAR BD DESDE CERO (Estrategia Phoenix)
### Arquitectura v27:
```
SQL Server (Almacenamiento puro)
    → Esquema, FK, índices, RLS, triggers inmutabilidad
FastAPI (Cerebro / Motores)
    → Lógica de negocio, validaciones, Smart Coding, costes
React Frontend (Interfaz)
    → UI responsive, Input Zero, legible a 5 metros
```

### Diferencias clave v26 → v27:
- Lógica de negocio: SQL Stored Procs → FastAPI Python
- Validación: Triggers → FastAPI validators + CHECK (doble capa)
- Smart Coding: SP en SQL → Algoritmo Python con tests
- Planner sync: Power Automate → FastAPI + Microsoft Graph API
- Frontend: No existe → React responsive
- Seguridad: RLS → RLS + JWT + RBAC en API
- Deploy: Scripts monolíticos → Migraciones Alembic
- Tests: 1 archivo sintaxis → Suite pytest completa

## 7. Plan de Ejecución (8 Fases)
| Fase | Contenido | Prioridad |
|------|-----------|-----------|
| Fase 0 | ADN (identidad molecular, multi-empresa, seguridad base) | Cimiento |
| Fase 1 | GMAO Core (troqueles, componentes, Smart Coding, BOM) | Nuclear |
| Fase 2 | Órdenes de Trabajo (WO, ciclo de vida, costes) | Operativo |
| Fase 3 | Stock (inventario, movimientos, alertas, POs) | Logístico |
| Fase 4 | Cadena de Valor (clientes, ofertas, piezas, herencia) | Comercial |
| Fase 5 | Costes (CHR, desglose componente, historial precios) | Financiero |
| Fase 6 | Planner (tareas, buckets, sync M365) | Integración |
| Fase 7 | Reporting (vistas BI, KPIs, dashboards) | Analítica |
| Fase 8 | Blindaje (RLS completo, honey tables, auditoría) | Fortificación |

## 8. Requisitos Consolidados (14 Dominios)
Se extrajeron requisitos técnicos concretos de:
1. Troqueles (identidad, geométricos, auditoría, multi-tenancy)
2. Componentes (Smart Coding V6.4, categorías, propiedades, logística)
3. Cadena de Valor (CRM, ofertas, piezas, herencia cascada)
4. GMAO/Mantenimiento (WO, trazabilidad componentes, predictivo)
5. Planner Integration (tareas, buckets, labels, checklists, sync)
6. Cost Management (desglose, historial precios, costes WO)
7. Seguridad y Auditoría (Add-Only, TISAX L4, 45 roles)
8. Master Data (13 tablas maestras, gobernanza INPUT ZERO)
9. Arquitectura (SQL Server, naming, performance)
10. Reporting (10 vistas requeridas, 5 KPIs)
11. Stored Procedures (7 inventario, 3 smart coding, 4 costes, 2 planner)
12. Constraints y Validaciones (10 reglas de dominio, 6 unicidad)
13. Procedimientos Operativos (ciclos de vida WO, spare, componente, stock)
14. Integraciones (ERP, Planner, IoT, Event Bus)

## 9. Próximo Paso
Arrancar Fase 0 + Fase 1: ADN + GMAO Core
- Esquema SQL Server (identidad + troqueles + componentes + BOM)
- FastAPI backend (CRUD + Smart Coding + validaciones PGO)
- React frontend (dashboard GMAO + gestión troqueles)

# FIN DEL REGISTRO - AFINACIÓN A CERO CERO.
