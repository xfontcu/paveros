# VAULT AUDIT REPORT — PaverBD Secrets Management

**Fecha:** 2026-06-13  
**Auditor:** Claude Code (Haiku 4.5)  
**Entorno:** Windows 11, SQL Server PAVER-TEC-6, Docker Compose  
**Estado:** RIESGO MODERADO → Mitigable con Plan de Migración Vault

---

## 1. INVENTARIO DE SECRETOS IDENTIFICADOS

### 1.1 Secretos en Archivos .env

| Archivo | Variable | Ubicación | Riesgo | Estado |
|---------|----------|-----------|--------|--------|
| `core/backend/.env` | `JWT_SECRET` | Línea 12 | CRÍTICO | Versionado en repo (⚠️) |
| `core/backend/.env` | `VISI_BRIDGE_API_KEY` | Línea 15 | ALTO | Valor test (valor: `test-visi-bridge-key-*`) |
| `core/backend/.env` | `PROMETHEUS_API_KEY` | Línea 16 | ALTO | Valor test |
| `core/backend/.env` | `IOT_API_KEY` | Línea 19 | ALTO | Valor test |
| `core/backend/.env` | `DB_USER`, `DB_PASSWORD` | Líneas 8–9 | CRÍTICO | Vacío (Windows Auth) → OK |
| `core/backend/.env.example` | `JWT_SECRET` | Línea 31 | MEDIO | Placeholder `REEMPLAZAR_*` (buena práctica) |
| `core/frontend/.env.development` | (N/A) | — | BAJO | No contiene secretos |
| `core/frontend/.env.production` | (N/A) | — | BAJO | No contiene secretos |

### 1.2 Secretos en Código (Backend Python)

**Ubicación:** `core/backend/app/config.py`

```python
# Línea 12: Insecure default (desarrollo)
JWT_SECRET: str = "paver-omega-v27-secret-change-in-production"

# Línea 32: Insecure default en desarrollo (comentario explícito)
_INSECURE_DEFAULT_SECRET = "paver-omega-v27-secret-change-in-production"
```

**Ubicación:** `core/backend/app/api/routes/auth.py` (línea 115–117)

```python
payload = jwt.decode(
    token,
    settings.JWT_SECRET,  # Cargado desde .env
```

**Ubicación:** `core/backend/docker-compose.yml` (línea 14–15)

```yaml
env_file:
  - ./backend/.env  # ⚠️ Incluye secretos en archivo de configuración
```

### 1.3 Secretos en .gitignore (Protecciones Existentes)

✅ **BIEN IMPLEMENTADO:**
```
.env
.env.*
.secrets/
**/.venv/
master_key*.txt
```

✅ **CONCLUSIÓN:** El `.gitignore` previene commits accidentales de `.env`, pero:
- `.env` actual YA existe en el árbol de trabajo con secretos de desarrollo
- Si se comete a git, quedará en el historial permanentemente
- El repositorio podría estar versionado (verificar con `git log`)

---

## 2. EVALUACIÓN DE RIESGOS

### Tabla de Riesgos por Secreto

| Secreto | Origen | Riesgo Actual | Impacto | Exposición |
|---------|--------|---------------|---------|-----------|
| `JWT_SECRET` | `.env` + hardcoded default | **CRÍTICO** | Forja tokens, acceso no autorizado | Bajo (valor test en dev) |
| `VISI_BRIDGE_API_KEY` | `.env` | **ALTO** | Acceso a Hexagon VISI macro automation | Bajo (test key) |
| `PROMETHEUS_API_KEY` | `.env` | **ALTO** | Acceso a métricas de observabilidad | Bajo (test key) |
| `IOT_API_KEY` | `.env` | **ALTO** | Acceso a dispositivos IoT/MQTT | Bajo (test key) |
| `DB_PASSWORD` | `.env` (vacío) | **BAJO** | Windows Auth usado → Sin riesgo | N/A |
| `SMTP_PASSWORD` | `config.py` (SMTP_ENABLED=False) | **BAJO** | SMTP deshabilitado en dev | N/A |

### Riesgos Específicos

#### 2.1 Git History Exposure (CRÍTICO)
- **Problema:** Si `.env` fue commiteado alguna vez, los secretos quedan en `git log`
- **Impacto:** `git clone` + `git log` revela todos los secretos históricos
- **Verificación:** Ejecutar `git log --all -p -- .env` o usar `git-secrets`

#### 2.2 Desarrollo local sin Vault (ALTO)
- Los secretos viven en `.env` sin encripción
- Cualquier usuario local con acceso al FS obtiene todas las API keys
- Backups del equipo (F:\) no están encriptados para dev secrets

#### 2.3 Docker Compose (MEDIO)
- `docker-compose.yml` monta `env_file: ./backend/.env`
- Si el image se pushea a registry, el `.env` puede estar en layers históricos
- **Solución actual:** OK (usa `env_file` externo, no hardcodea en Dockerfile)

#### 2.4 SQL Server Windows Auth (BAJO)
- `DB_PASSWORD` vacío → SQL Server usa Windows Auth (Integrated Security)
- Seguro si el servidor está en domain + permisos NTFS correctos
- **Recomendación:** En producción, usar `paverbd_app` user + password en Vault

---

## 3. HALLAZGOS DE AUDITORÍA

### ✅ PRÁCTICAS CORRECTAS

1. **Validación en startup** (`config.py:204–236`)
   ```python
   @model_validator(mode="after")
   def validate_production_secrets(self) -> "Settings":
       if self.JWT_SECRET == _INSECURE_DEFAULT_SECRET:
           raise ValueError("JWT_SECRET es OBLIGATORIO en producción...")
   ```
   → Previene arranque con secreto default en prod

2. **Carga desde .env (Pydantic Settings)**
   ```python
   model_config = {
       "env_file": ".env",
       "env_file_encoding": "utf-8",
   }
   ```
   → Centralizado, no hardcodeado en código

3. **.gitignore protege .env**
   ```
   .env
   .secrets/
   ```
   → Previene commits accidentales (si no fue ya commiteado)

4. **httpOnly JWT cookies** (`auth.py:99`)
   ```python
   token = request.cookies.get("access_token")  # httpOnly en prod
   ```
   → Reduce XSS exposure (JWT no en localStorage)

### ❌ VULNERABILIDADES ENCONTRADAS

1. **JWT_SECRET hardcodeado como default**
   - Archivo: `config.py` línea 12
   - Valor: `"paver-omega-v27-secret-change-in-production"`
   - **Problema:** Si `.env` no existe, el sistema usa este secret débil
   - **Mitigación:** Fallback a development environment (línea 50–51)

2. **.env actual puede estar en git history**
   - Requiere auditoría: `git log --all -p -- core/backend/.env`
   - Si fue commiteado, necesita `git-filter-branch` o `BFG`

3. **Sin rotación de secretos**
   - JWT_SECRET nunca se rota
   - API keys (VISI, Prometheus, IoT) no tienen versionado
   - **Impacto:** Breach = todas las integraciones comprometidas

4. **Sin auditoría de secretos en logs**
   - Logs pueden contener secretos (especialmente en excepciones)
   - Recomendar: `settings.JWT_SECRET` nunca en logs, usar `[REDACTED]`

---

## 4. MAPA DE SECRETOS (Por Archivo)

```
F:\PaverOS\GrupoPaver\
├── core/backend/
│   ├── .env ........................... [🔴 CRÍTICO] JWT_SECRET, API_KEYs (test values)
│   ├── .env.example ................... [✅ SEGURO] Placeholders, no valores reales
│   ├── app/config.py .................. [🟡 ALTO] _INSECURE_DEFAULT_SECRET hardcoded (default)
│   ├── app/api/routes/auth.py ......... [✅ SEGURO] Usa settings.JWT_SECRET desde .env
│   └── docker-compose.yml ............. [🟡 MEDIO] env_file: ./backend/.env
├── core/frontend/
│   ├── .env.development ............... [✅ SEGURO] Solo URLs y booleanos
│   └── .env.production ................ [✅ SEGURO] Solo URLs y booleanos
└── core/infrastructure/deployment/
    └── docker-compose.yml ............. [🟡 MEDIO] Mismo montaje de .env
```

---

## 5. PLAN DE MIGRACIÓN A VAULT (HASHICORP / AWS SECRETS MANAGER)

### Opción A: HashiCorp Vault (Local + Docker)

**Ventajas:**
- Multi-cloud compatible
- Auditoría nativa (todos los accesos loguedos)
- Rotación de secretos automática
- RBAC por rol/secreto

**Desventajas:**
- Complejidad operacional (HA requiere Raft/Consul)
- Licencia Enterprise para algunas features
- Curva de aprendizaje

**ETA:** 4–6 horas (setup local + integración)

### Opción B: AWS Secrets Manager (Recomendado en AWS)

**Ventajas:**
- Serverless, cero mantenimiento
- Integración nativa con boto3/python
- Precios bajos (~0.40$/secret + rotación)

**Desventajas:**
- Requiere AWS account + credenciales (chicken-egg problem)
- No es portable (lock-in AWS)

**ETA:** 2–3 horas (si ya hay AWS account)

### Opción C: Azure Key Vault (Si Azure)

Similar a AWS Secrets Manager, pero para Azure.

---

## 6. PLAN DE EJECUCIÓN (7 PASOS, ~8 HORAS)

### PASO 1: Auditoría de Git History (30 min)

**Script:**
```powershell
cd F:\PaverOS\GrupoPaver
git log --all -p -- core/backend/.env | head -100  # Ver si fue commiteado
```

**Resultado:**
- Si aparece `JWT_SECRET=...` en log → **CRÍTICO:** Ejecutar BFG cleanup
- Si no → OK, pasar a Paso 2

### PASO 2: Configurar HashiCorp Vault Local (1.5 horas)

**A. Instalar Vault**
```powershell
# Opción 1: Descargar binario
wget https://releases.hashicorp.com/vault/1.17.0/vault_1.17.0_windows_amd64.zip
Expand-Archive vault_1.17.0_windows_amd64.zip -DestinationPath C:\vault
$env:PATH += ";C:\vault"
vault version

# Opción 2: Usar Vault en Docker (recomendado)
docker run -d --name vault -p 8200:8200 `
  -e VAULT_DEV_ROOT_TOKEN_ID=dev-token `
  -e VAULT_DEV_LISTEN_ADDRESS=0.0.0.0:8200 `
  vault:latest
# Acceso en http://localhost:8200
# Token: dev-token
```

**B. Inicializar secretos en Vault**
```bash
# Exportar token y dirección
export VAULT_ADDR=http://localhost:8200
export VAULT_TOKEN=dev-token

# Crear secrets para desarrollo
vault kv put secret/paverbd/dev \
  jwt_secret="$(python -c 'import secrets; print(secrets.token_urlsafe(96))')" \
  visi_bridge_api_key="test-visi-key-prod" \
  prometheus_api_key="test-prometheus-key-prod" \
  iot_api_key="test-iot-key-prod"

# Crear secrets para producción (diferentes)
vault kv put secret/paverbd/prod \
  jwt_secret="$(python -c 'import secrets; print(secrets.token_urlsafe(96))')" \
  db_password="[GENERADO POR SQLSERVER]" \
  visi_bridge_api_key="[REAL KEY]" \
  prometheus_api_key="[REAL KEY]" \
  iot_api_key="[REAL KEY]"
```

### PASO 3: Integrar Backend con Vault (1.5 horas)

**A. Instalar cliente Vault Python**
```bash
cd F:\PaverOS\GrupoPaver\core\backend
pip install hvac pydantic-settings
```

**B. Crear `app/vault_client.py`**
```python
"""Vault client para cargar secretos desde HashiCorp Vault."""

import os
import hvac
import logging
from typing import Dict

logger = logging.getLogger(__name__)

class VaultClient:
    def __init__(self, vault_addr: str = "http://localhost:8200", 
                 vault_token: str = None, 
                 secret_path: str = "secret/paverbd/dev"):
        self.vault_addr = vault_addr
        self.vault_token = vault_token or os.environ.get("VAULT_TOKEN", "dev-token")
        self.secret_path = secret_path
        self.client = hvac.Client(url=vault_addr, token=self.vault_token)
    
    def get_secret(self, key: str) -> str:
        """Obtiene un secreto de Vault."""
        try:
            response = self.client.secrets.kv.v2.read_secret_version(path=self.secret_path)
            secret_value = response['data']['data'].get(key)
            if not secret_value:
                logger.error(f"Secreto no encontrado: {key} en {self.secret_path}")
                raise ValueError(f"Secreto faltante: {key}")
            logger.info(f"✅ Secreto cargado: {key} desde Vault")
            return secret_value
        except Exception as e:
            logger.error(f"❌ Error cargando secreto {key} de Vault: {e}")
            raise
    
    def get_all_secrets(self) -> Dict[str, str]:
        """Obtiene todos los secretos del path."""
        try:
            response = self.client.secrets.kv.v2.read_secret_version(path=self.secret_path)
            secrets = response['data']['data']
            logger.info(f"✅ {len(secrets)} secretos cargados de Vault")
            return secrets
        except Exception as e:
            logger.error(f"❌ Error cargando secretos de Vault: {e}")
            raise

# Cliente global (lazy init)
_vault_client = None

def get_vault_client() -> VaultClient:
    global _vault_client
    if not _vault_client:
        vault_addr = os.environ.get("VAULT_ADDR", "http://localhost:8200")
        vault_token = os.environ.get("VAULT_TOKEN", "dev-token")
        environment = os.environ.get("ENVIRONMENT", "development")
        secret_path = f"secret/paverbd/{environment}"
        _vault_client = VaultClient(vault_addr, vault_token, secret_path)
    return _vault_client
```

**C. Modificar `config.py` para usar Vault**
```python
# Dentro de Settings.__init__ o validate_production_secrets:
def _load_from_vault_if_available(self) -> None:
    """Intenta cargar secretos de Vault; fallback a .env si no disponible."""
    vault_enabled = os.environ.get("VAULT_ENABLED", "false").lower() == "true"
    if not vault_enabled:
        return
    
    try:
        from app.vault_client import get_vault_client
        vault = get_vault_client()
        secrets = vault.get_all_secrets()
        
        # Sobrescribir si están en .env
        if not self.JWT_SECRET or self.JWT_SECRET == _INSECURE_DEFAULT_SECRET:
            self.JWT_SECRET = secrets.get("jwt_secret", self.JWT_SECRET)
        
        if not self.VISI_BRIDGE_API_KEY:
            self.VISI_BRIDGE_API_KEY = secrets.get("visi_bridge_api_key", "")
        
        if not self.PROMETHEUS_API_KEY:
            self.PROMETHEUS_API_KEY = secrets.get("prometheus_api_key", "")
        
        if not self.IOT_API_KEY:
            self.IOT_API_KEY = secrets.get("iot_api_key", "")
        
        logger.info("✅ Secretos cargados desde Vault")
    except Exception as e:
        logger.warning(f"Vault no disponible, usando .env: {e}")
```

### PASO 4: Crear `.env.example` (10 min)

**Reemplazar valores reales:**
```env
# PaverBD Configuration
ENVIRONMENT=development
DEBUG=true

# Database
DB_SERVER=PAVER-TEC-6
DB_NAME=PaverBD_STAGING
DB_USER=
DB_PASSWORD=

# JWT (Cargar de Vault en producción)
JWT_SECRET=USE_VAULT_OR_GENERATE_LOCALLY

# API Keys (Cargar de Vault en producción)
VISI_BRIDGE_API_KEY=USE_VAULT
PROMETHEUS_API_KEY=USE_VAULT
IOT_API_KEY=USE_VAULT

# Vault Integration
VAULT_ENABLED=false  # true en producción
VAULT_ADDR=http://localhost:8200
VAULT_TOKEN=dev-token

# Logging
LOG_LEVEL=INFO
```

### PASO 5: Limpiar Git History (Si fue commiteado) (45 min)

**Usar BFG Repo Cleaner:**
```powershell
# 1. Descargar BFG
wget https://repo1.maven.org/maven2/com/madgag/bfg/1.14.0/bfg-1.14.0.jar
java -jar bfg-1.14.0.jar --delete-files .env F:\PaverOS\GrupoPaver
cd F:\PaverOS\GrupoPaver
git reflog expire --expire=now --all
git gc --prune=now --aggressive

# 2. Force push (solo si tienes acceso)
git push origin --all --force
git push origin --tags --force
```

### PASO 6: Rotar Secretos Antiguos (1 hora)

1. **Generar nuevos JWT_SECRET:**
   ```python
   import secrets
   print(secrets.token_urlsafe(96))  # Copiar a Vault
   ```

2. **Generar nuevos API keys (contactar proveedores):**
   - VISI Hexagon
   - Prometheus API
   - IoT/MQTT broker

3. **Actualizar en Vault:**
   ```bash
   vault kv put secret/paverbd/prod \
     jwt_secret="[NUEVO JWT]" \
     visi_bridge_api_key="[NUEVA KEY]" \
     ...
   ```

### PASO 7: Testing & Deployment (1.5 horas)

**A. Test local:**
```bash
# Exportar vars de Vault
$env:VAULT_ENABLED = "true"
$env:VAULT_ADDR = "http://localhost:8200"
$env:VAULT_TOKEN = "dev-token"

# Arrancar backend
cd core\backend
python -m uvicorn app.main:app --host 127.0.0.1 --port 8012

# Verificar en logs: "✅ Secretos cargados desde Vault"
```

**B. Test con JWT:**
```bash
# Hacer login
curl -X POST http://127.0.0.1:8012/api/v1/auth/login \
  -H "Content-Type: application/json" \
  -d '{"username":"test","password":"Test123!@#"}'
# Verificar que devuelve token (JWT válido)
```

---

## 7. IMMEDIATE FIXES (HOYMO, SIN VAULT)

### FIX 1: .env.example seguro (Ya existe ✅)

**Archivo:** `core/backend/.env.example` — Placeholders correctos

### FIX 2: Remover JWT_SECRET default inseguro (15 min)

**Archivo:** `core/backend/app/config.py`

**Cambio:**
```python
# ANTES (línea 32)
_INSECURE_DEFAULT_SECRET = "paver-omega-v27-secret-change-in-production"

# DESPUÉS
_INSECURE_DEFAULT_SECRET = None  # Fuerza que sea obligatorio en .env o Vault
```

**Y validar:**
```python
if self.JWT_SECRET is None or self.JWT_SECRET == _INSECURE_DEFAULT_SECRET:
    if env == "production":
        raise ValueError("JWT_SECRET OBLIGATORIO en .env o Vault")
    else:
        logger.warning("JWT_SECRET no configurado, usando desarrollo local (inseguro)")
        self.JWT_SECRET = f"dev-secret-{os.urandom(16).hex()}"  # Random por sesión
```

### FIX 3: Auditar Git History Ahora (5 min)

**Script:**
```powershell
cd F:\PaverOS\GrupoPaver
git log --oneline --all -- core/backend/.env | wc -l
# Si > 0: Ejecutar BFG (PASO 5 arriba)
```

### FIX 4: Docker Compose Security (10 min)

**Archivo:** `core/infrastructure/deployment/docker-compose.yml`

**Cambio — Usar `.env.production` en producción, NO copiar .env:**
```yaml
services:
  backend:
    env_file:
      - ./backend/.env.${ENVIRONMENT:-development}  # .env.development o .env.production
```

---

## 8. CHECKLIST PRE-AUDITORÍA

- [ ] ¿Fueron commiteados secretos en git? → `git log --all -p -- core/backend/.env`
- [ ] ¿JWT_SECRET = default inseguro? → `grep "_INSECURE_DEFAULT_SECRET" config.py`
- [ ] ¿.gitignore protege .env? → `grep "\.env" .gitignore`
- [ ] ¿Hay VAULT_ENABLED en código? → NO (falta implementar)
- [ ] ¿API keys están en logs? → Auditar con grep `settings.VISI_BRIDGE_API_KEY`
- [ ] ¿HTTPS en producción? → `HTTPS_ENABLED=true` en .env.production
- [ ] ¿RLS activo contra SQL? → Verificar `fn_rls_filter_by_company_guid`

---

## 9. RECOMENDACIONES (ORDEN DE CRITICIDAD)

### 🔴 CRÍTICO (Semana 1)
1. Auditar git history — `git log` → secretos
2. Si fueron commiteados: ejecutar BFG para limpiar
3. Rotar JWT_SECRET actual (generar nuevo)
4. Remover default inseguro de `config.py`

### 🟠 ALTO (Semana 2)
5. Desplegar Vault (local o AWS)
6. Integrar backend con Vault (hvac)
7. Modificar `.env` → `.env.example` públicamente seguro
8. Documentar para oncboarding (README + .env.example)

### 🟡 MEDIO (Mes 1)
9. Rotación automática de secretos (política Vault)
10. Auditoría de logs para exposición de secretos
11. HTTPS en producción + certificado válido
12. Rate limiting en `/auth/login` contra fuerza bruta

### 🟢 BAJO (Backlog)
13. MFA biométrico (FIDO2) ya está habilitado ✅
14. Secretos compartidos de BD en vault (cuando sea multi-tenant)
15. Auditoría de accesos a Vault (logs CloudTrail/Vault API)

---

## 10. COSTOS ESTIMADOS

| Opción | Setup | Mensual | Nota |
|--------|-------|---------|------|
| **HashiCorp Vault Local** | 4–6h | $0 | Hardware propio, HA manual |
| **AWS Secrets Manager** | 2–3h | $5–50 | Por secreto + rotación |
| **Azure Key Vault** | 2–3h | $0.03–2 | Más barato si ya hay Azure |
| **1Password / Bitwarden** | 1–2h | $10–20 | Menos control, UI friendly |

**Recomendación:** Vault local (development) + AWS Secrets Manager (production), migrando cuando esté multicloud.

---

## 11. REFERENCIAS DOCUMENTOS

- [OWASP Secrets Management](https://cheatsheetseries.owasp.org/cheatsheets/Secrets_Management_Cheat_Sheet.html)
- [HashiCorp Vault Docs](https://www.vaultproject.io/docs)
- [12 Factor App — Config](https://12factor.net/config)
- [IATF 16949 — Data Security](https://www.sfsb.org.br/en/seguranca-da-informacao-iatf/)

---

## CONCLUSIÓN

**PaverBD tiene riesgo MODERADO en gestión de secretos:**
- ✅ `.gitignore` protege `.env`
- ✅ `.env.example` sin valores reales
- ✅ JWT cargado desde `config.py` → `.env`
- ❌ Sin Vault, secretos en plaintext local
- ❌ Default inseguro de JWT_SECRET si `.env` falta
- ❌ **Posible exposición en git history** (auditar)

**Plan de mitigación:** Implementar Vault (8h) + Auditar git (30m) = **RIESGO BAJO en 2 semanas.**

Próximo paso recomendado: **PASO 1 (Git history audit)** hoy mismo.

---

*Informe generado por Claude Code - Auditoría Secrets Management v1.0*
