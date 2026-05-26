# PaverBD Omega v27 - Guia de Instalacion Portable

> Sistema GMAO del Grupo Paver para fabricacion de troqueles y matrices de estampacion.
> Fecha: 2026-03-19

---

## 1. Requisitos Previos

| Software | Version minima | Descarga |
|----------|---------------|----------|
| Python | 3.11+ | https://www.python.org/downloads/ |
| Node.js | 18+ (LTS) | https://nodejs.org/ |
| SQL Server | 2022 Express/Dev | https://www.microsoft.com/sql-server |
| ODBC Driver 17 | Ultimo | https://learn.microsoft.com/sql/connect/odbc/download-odbc-driver-for-sql-server |
| Ollama | Ultimo | https://ollama.com/download |

### Verificar que todo esta instalado

```cmd
python --version       &:: debe mostrar 3.11+
node --version         &:: debe mostrar 18+
npm --version          &:: debe mostrar 9+
sqlcmd -?              &:: debe responder con ayuda
ollama --version       &:: debe mostrar version
```

### Notas importantes

- SQL Server debe tener **Windows Authentication** habilitado (Trusted_Connection=yes).
- Si se usa SQL Authentication, configurar DB_USER y DB_PASSWORD en `.env`.
- Ollama necesita el modelo base `qwen2.5-coder:7b` (4.7 GB, cabe en GPU de 8 GB).
- La carpeta `production/` es autocontenida: copiar entera al nuevo PC.

---

## 2. Base de Datos

### 2.1 Crear la base de datos

```cmd
sqlcmd -S localhost -E -Q "IF DB_ID('PaverBD') IS NULL CREATE DATABASE PaverBD;"
```

### 2.2 Ejecutar migraciones en orden estricto

Ejecutar cada archivo SQL **en este orden exacto** con `sqlcmd -S localhost -E -d PaverBD -i <archivo>`:

```cmd
cd production\database

REM === Fase 0: Estructura base ===
sqlcmd -S localhost -E -d PaverBD -i 00_fase0_adn.sql
sqlcmd -S localhost -E -d PaverBD -i 00_fase0_adn_v27.sql
sqlcmd -S localhost -E -d PaverBD -i 01_fase1_gmao_core.sql
sqlcmd -S localhost -E -d PaverBD -i 02_seed_m2303_components.sql
sqlcmd -S localhost -E -d PaverBD -i 03_seed_dome_permissions.sql
sqlcmd -S localhost -E -d PaverBD -i 04_migration_password_hash.sql
sqlcmd -S localhost -E -d PaverBD -i 05_migration_simulation_shadow.sql
sqlcmd -S localhost -E -d PaverBD -i 06_migration_concilio.sql
sqlcmd -S localhost -E -d PaverBD -i 07_migration_phases_documents.sql
sqlcmd -S localhost -E -d PaverBD -i 08_migration_rrhh.sql
sqlcmd -S localhost -E -d PaverBD -i 09_migration_nexus_cupula_polymorph.sql
sqlcmd -S localhost -E -d PaverBD -i 10_migration_audit_fixes.sql
sqlcmd -S localhost -E -d PaverBD -i 11_migration_pgo_rrhh_v2.sql
sqlcmd -S localhost -E -d PaverBD -i 11b_migration_pgo_rrhh_v2_fix.sql
sqlcmd -S localhost -E -d PaverBD -i 12_migration_excelencia_absoluta.sql
sqlcmd -S localhost -E -d PaverBD -i 13_migration_formacion_chr.sql
sqlcmd -S localhost -E -d PaverBD -i 14_migration_phase_time_cost.sql
sqlcmd -S localhost -E -d PaverBD -i 15_migration_mes_connectivity.sql
sqlcmd -S localhost -E -d PaverBD -i 16_migration_standard_phases.sql
sqlcmd -S localhost -E -d PaverBD -i 17_migration_remap_obsolete_phases.sql
sqlcmd -S localhost -E -d PaverBD -i 18_migration_overlap_phases.sql
sqlcmd -S localhost -E -d PaverBD -i 19_migration_acabado_phases.sql
sqlcmd -S localhost -E -d PaverBD -i 20_migration_machines.sql
sqlcmd -S localhost -E -d PaverBD -i 21_migration_machine_rate_snapshot.sql
sqlcmd -S localhost -E -d PaverBD -i 22_migration_phase_context_fields.sql
sqlcmd -S localhost -E -d PaverBD -i 23_migration_mtm_quality_telemetry.sql
sqlcmd -S localhost -E -d PaverBD -i 24_migration_cupula_hardening.sql
sqlcmd -S localhost -E -d PaverBD -i 25_migration_event_worker.sql
sqlcmd -S localhost -E -d PaverBD -i 27_migration_rrhh_core.sql
sqlcmd -S localhost -E -d PaverBD -i 28_migration_ifc_biometric.sql
sqlcmd -S localhost -E -d PaverBD -i 29_migration_cost_gate.sql
sqlcmd -S localhost -E -d PaverBD -i 30_migration_nexus_telemetry.sql
sqlcmd -S localhost -E -d PaverBD -i 31_migration_products.sql
sqlcmd -S localhost -E -d PaverBD -i 32_migration_object_index_box_binding.sql
sqlcmd -S localhost -E -d PaverBD -i 33_migration_temporal_tables.sql
sqlcmd -S localhost -E -d PaverBD -i 34_migration_manufacturing_templates.sql
sqlcmd -S localhost -E -d PaverBD -i 35_migration_cimientos_excelencia.sql

REM === Nuevas migraciones v1.0 ===
sqlcmd -S localhost -E -d PaverBD -i 001_cimientos_excelencia.sql
sqlcmd -S localhost -E -d PaverBD -i 002_ot_universal_imagenes_trazabilidad.sql
sqlcmd -S localhost -E -d PaverBD -i 003_knowledge_meetings.sql
sqlcmd -S localhost -E -d PaverBD -i 004_ingenieria_avanzada.sql

REM === Fase 2: Módulos funcionales v1.0 ===
sqlcmd -S localhost -E -d PaverBD -i 005_modulo_comercial.sql
sqlcmd -S localhost -E -d PaverBD -i 006_modulo_calidad.sql
sqlcmd -S localhost -E -d PaverBD -i 007_modulo_produccion.sql
sqlcmd -S localhost -E -d PaverBD -i 008_docvault.sql
sqlcmd -S localhost -E -d PaverBD -i 009_integracion_sage.sql
sqlcmd -S localhost -E -d PaverBD -i 010_m365_almacenes_chronos.sql
sqlcmd -S localhost -E -d PaverBD -i 011_vision_artificial.sql
```

### 2.3 Ejecutar seeds opcionales

```cmd
sqlcmd -S localhost -E -d PaverBD -i seeds\machines_seed.sql
sqlcmd -S localhost -E -d PaverBD -i seeds\machines_categories_update.sql
```

### 2.4 Verificar instalacion BD

```cmd
sqlcmd -S localhost -E -d PaverBD -Q "SELECT COUNT(*) AS tablas FROM sys.tables;"
sqlcmd -S localhost -E -d PaverBD -Q "SELECT COUNT(*) AS triggers FROM sys.triggers WHERE is_disabled = 0;"
sqlcmd -S localhost -E -d PaverBD -Q "SELECT COUNT(*) AS vistas FROM sys.views;"
sqlcmd -S localhost -E -d PaverBD -Q "SELECT s.name AS [schema], COUNT(*) AS tablas FROM sys.tables t JOIN sys.schemas s ON t.schema_id = s.schema_id GROUP BY s.name ORDER BY s.name;"
```

Resultado esperado: ~160+ tablas, 45+ triggers, 28+ vistas, 12+ schemas.

---

## 3. Backend (FastAPI + Python)

### 3.1 Instalar dependencias

```cmd
cd production\backend
python -m venv venv
venv\Scripts\activate
pip install -r requirements.txt
```

### 3.2 Configurar .env

Crear o editar `production\backend\.env`:

```env
ENVIRONMENT=development
DB_SERVER=localhost
DB_NAME=PaverBD
JWT_SECRET=tu-secreto-minimo-32-caracteres-aqui-cambiar
DEBUG=true
LOG_LEVEL=INFO
```

Para SQL Authentication (si no usas Windows Auth):
```env
DB_USER=sa
DB_PASSWORD=tu_password
```

### 3.3 Arrancar backend

```cmd
cd production\backend
venv\Scripts\activate
uvicorn app.main:app --host 0.0.0.0 --port 8002 --reload
```

El backend estara en http://localhost:8002. Docs OpenAPI en http://localhost:8002/docs.

---

## 4. Frontend (React + Vite + TypeScript)

### 4.1 Instalar dependencias

```cmd
cd production\frontend
npm install
```

### 4.2 Configuracion del proxy

El archivo `vite.config.ts` ya esta configurado para hacer proxy de `/api` a `http://localhost:8002`. Si el backend esta en otro puerto, editar la linea `target` en `vite.config.ts`.

### 4.3 Arrancar frontend

```cmd
cd production\frontend
npm run dev
```

El frontend estara en http://localhost:3000.

---

## 5. IA Local (Ollama + paverbd-experts:7b)

### 5.1 Descargar modelo base

```cmd
ollama pull qwen2.5-coder:7b
```

### 5.2 Compilar modelo personalizado

```cmd
cd production\ai
ollama create paverbd-experts:7b -f Modelfile_v1
```

### 5.3 Testear modelo

```cmd
ollama run paverbd-experts:7b "Que schemas tiene PaverBD?"
ollama run paverbd-experts:7b "Que tablas tiene el schema knowledge?"
ollama run paverbd-experts:7b "Explica el concepto de OT universal"
```

Debe responder con informacion correcta sobre los schemas, tablas y conceptos de PaverBD.

---

## 6. Verificacion Completa

### 6.1 Backend

```cmd
curl http://localhost:8002/docs
```

Debe mostrar la pagina de documentacion Swagger/OpenAPI.

### 6.2 Frontend

Abrir http://localhost:3000 en navegador. Debe aparecer la pantalla de login de PaverBD.

### 6.3 Conexion BD

```cmd
sqlcmd -S localhost -E -d PaverBD -Q "SELECT TOP 1 name FROM box00_adn.companies;"
```

Debe devolver "Grupo Paver" o similar.

### 6.4 IA

```cmd
ollama list
```

Debe aparecer `paverbd-experts:7b`.

### 6.5 Test funcional completo

1. Login en frontend con usuario seed (admin / password configurado)
2. Navegar a Troqueles, OFs, Telemetria
3. Verificar que las listas cargan datos
4. Verificar que la IA responde preguntas sobre PaverBD

---

## 7. Estructura de Carpetas

```
production/
  backend/
    app/               # Codigo FastAPI
      config.py        # Configuracion central (pydantic-settings)
      main.py          # Punto de entrada
      routers/         # Rutas API (~337 endpoints)
      workers/         # Event worker asyncio
    .env               # Variables de entorno (NO committear en produccion)
    requirements.txt   # Dependencias Python
    venv/              # Entorno virtual (se genera con pip)
  frontend/
    src/               # Codigo React + TypeScript
    package.json       # Dependencias Node
    vite.config.ts     # Config Vite + proxy API
    node_modules/      # Se genera con npm install
  database/
    00_fase0_adn.sql   # Primera migracion
    ...                # ~40 migraciones en orden
    004_*.sql          # Ultimas migraciones v1.0
    seeds/             # Datos semilla opcionales
  ai/
    Modelfile          # Modelo IA original (v0)
    Modelfile_v1       # Modelo IA actualizado (v1.0)
    build_model_v1.bat # Script de compilacion
  INSTALL.md           # Este archivo
  setup.bat            # Script de instalacion automatica
```

---

## 8. Troubleshooting

| Problema | Solucion |
|----------|----------|
| `ODBC Driver 17 not found` | Instalar ODBC Driver 17 desde Microsoft |
| `JWT_SECRET inseguro` | Cambiar JWT_SECRET en .env (min 32 chars) |
| Puerto 8002 ocupado | Cambiar puerto en `uvicorn` y en `vite.config.ts` proxy target |
| `npm install` falla | Borrar `node_modules` y `package-lock.json`, reintentar |
| sqlcmd no encontrado | Asegurar que SQL Server CLI tools estan en PATH |
| Ollama sin GPU | Funciona en CPU pero mas lento. Verificar drivers NVIDIA |
| Backend no arranca | Verificar que .env tiene JWT_SECRET >= 32 chars y ENVIRONMENT=development |
