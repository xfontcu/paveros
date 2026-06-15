# SECRETS MANAGEMENT GUIDE — PaverBD

**Última actualización:** 2026-06-13  
**Documentación:** Geolocalización de secretos + procedimientos seguros

---

## CONTENIDO RÁPIDO

1. ¿Dónde están los secretos?
2. ¿Cómo configurarlos localmente (desarrollo)?
3. ¿Cómo configurarlos en producción (Vault)?
4. Rotación de secretos
5. Troubleshooting

---

## 1. DÓNDE ESTÁN LOS SECRETOS

### Secretos Administrativos (NO VERSIONADOS)

```
.gitignore
├── .env .......................... [Backend dev]
├── .env.production ............... [Backend prod] — no comitear
├── .secrets/ ..................... [Vault keys, certs]
└── .venv/ ........................ [Python env local]
```

### Secretos Públicos (Versionados ✅ Seguros)

```
core/backend/
├── .env.example .................. [Template placeholder]
└── app/config.py ................. [Esquema default inseguro (dev only)]

core/frontend/
├── .env.development .............. [No secretos]
└── .env.production ............... [No secretos]

docker-compose.yml ................ [Ref a .env externo]
```

### Localización de Cada Secreto

| Secreto | Desarrollo | Producción | Almacenamiento |
|---------|-----------|-----------|-----------------|
| `JWT_SECRET` | `.env` | Vault `secret/paverbd/prod` | HashiCorp/AWS |
| `VISI_BRIDGE_API_KEY` | `.env` | Vault | HashiCorp/AWS |
| `PROMETHEUS_API_KEY` | `.env` | Vault | HashiCorp/AWS |
| `IOT_API_KEY` | `.env` | Vault | HashiCorp/AWS |
| `DB_PASSWORD` | Windows Auth (vacío) | Vault (si SQL login) | HashiCorp/AWS |
| `SMTP_PASSWORD` | N/A (deshabilitado) | Vault (si activo) | HashiCorp/AWS |

---

## 2. CONFIGURACIÓN LOCAL (DESARROLLO)

### Paso 1: Copiar plantilla

```powershell
cd F:\PaverOS\GrupoPaver\core\backend
cp .env.example .env
```

### Paso 2: Completar `.env` con valores desarrollo

```bash
# Tu editor preferido (VSCode, Notepad++, etc.)
# Reemplazar estos placeholders:

JWT_SECRET=mi-secreto-local-desarrollo-64-caracteres-minimo
VISI_BRIDGE_API_KEY=test-key-local
PROMETHEUS_API_KEY=test-key-local
IOT_API_KEY=test-key-local
DB_SERVER=PAVER-TEC-6
DB_NAME=PaverBD_STAGING
# DB_USER/DB_PASSWORD vacío (Windows Auth)
ENVIRONMENT=development
DEBUG=true
LOG_LEVEL=DEBUG
```

### Paso 3: Verificar que no se comitea

```powershell
git status  # Verificar que .env NO aparece
# Si aparece: git rm --cached core/backend/.env
```

### Paso 4: Arrancar backend

```powershell
cd F:\PaverOS\GrupoPaver
.\boot.ps1  # Inicia backend + frontend
# O manualmente:
cd core\backend
python -m uvicorn app.main:app --host 127.0.0.1 --port 8012 --reload
```

**Verificar en logs:**
```
INFO:app.config:✅ Configuración cargada desde .env (desarrollo)
INFO:app.main:PaverBD API iniciada — http://127.0.0.1:8012
```

---

## 3. CONFIGURACIÓN PRODUCCIÓN (VAULT)

### Opción A: HashiCorp Vault Docker (Recomendado)

#### 3A.1 Iniciar Vault

```powershell
# Terminal 1: Iniciar Vault en Docker
docker run -d --name vault -p 8200:8200 `
  -e VAULT_DEV_ROOT_TOKEN_ID=s.xxxxxxxxxxxxxxxx `
  -e VAULT_DEV_LISTEN_ADDRESS=0.0.0.0:8200 `
  vault:latest

# Verificar
curl http://localhost:8200/v1/sys/health
# Respuesta esperada: {"initialized": true, ...}
```

#### 3A.2 Cargar secretos en Vault

```powershell
# Terminal 2: Configurar cliente
$env:VAULT_ADDR = "http://localhost:8200"
$env:VAULT_TOKEN = "s.xxxxxxxxxxxxxxxx"  # Dev token

# Script: load-secrets.ps1
@"
# Generar JWT_SECRET fuerte (96 chars)
`$jwtSecret = python -c "import secrets; print(secrets.token_urlsafe(96))" | Out-String

# Crear secreto en Vault
curl -X POST `
  -H "X-Vault-Token: `$env:VAULT_TOKEN" `
  -d '{
    "data": {
      "jwt_secret": "'`$jwtSecret'",
      "visi_bridge_api_key": "prod-key-xxxxx",
      "prometheus_api_key": "prod-key-xxxxx",
      "iot_api_key": "prod-key-xxxxx"
    }
  }' `
  `$env:VAULT_ADDR/v1/secret/data/paverbd/prod

Write-Host "✅ Secretos cargados en Vault"
"@ | Out-File load-secrets.ps1

.\load-secrets.ps1
```

#### 3A.3 Configurar backend para Vault

**Archivo: `.env.production`**
```env
ENVIRONMENT=production
DEBUG=false
LOG_LEVEL=WARNING

# Vault (Producción)
VAULT_ENABLED=true
VAULT_ADDR=https://vault.paver.es:8200  # O IP segura
VAULT_TOKEN=s.xxxxx  # Token desde HashiCorp/OIDC
VAULT_NAMESPACE=paverbd  # Aislamiento multi-tenant

# BD
DB_SERVER=PAVER-TEC-6
DB_NAME=PaverBD
DB_USER=paverbd_app  # Usuario operativo (no sa)
DB_PASSWORD=  # Vacío si Windows Auth, o en Vault

# Los demás secretos se cargan de Vault automáticamente
HTTPS_ENABLED=true
CERT_FILE=./certs/paverbd.pem
KEY_FILE=./certs/paverbd.key
```

### Opción B: AWS Secrets Manager

#### 3B.1 Crear secreto en AWS

```bash
aws secretsmanager create-secret \
  --name paverbd/prod/secrets \
  --secret-string '{
    "jwt_secret": "...",
    "visi_bridge_api_key": "...",
    "prometheus_api_key": "...",
    "iot_api_key": "..."
  }' \
  --region us-east-1
```

#### 3B.2 Configurar backend para AWS

**Archivo: `app/aws_secrets.py`**
```python
import boto3
import json

def get_secret(secret_name: str, region: str = "us-east-1"):
    """Carga secreto de AWS Secrets Manager."""
    client = boto3.client('secretsmanager', region_name=region)
    try:
        response = client.get_secret_value(SecretId=secret_name)
        secret = json.loads(response['SecretString'])
        return secret
    except Exception as e:
        raise ValueError(f"Error cargando secreto de AWS: {e}")
```

**En `config.py`:**
```python
if self.ENVIRONMENT == "production":
    from app.aws_secrets import get_secret
    secrets = get_secret("paverbd/prod/secrets")
    self.JWT_SECRET = secrets.get("jwt_secret")
    # ... resto de API keys
```

---

## 4. ROTACIÓN DE SECRETOS

### Cuándo rotar
- Anualmente (política de seguridad)
- Después de breach
- Cuando personal deja el equipo
- Cambio de proveedor (VISI, Prometheus, etc.)

### Cómo rotar (5 pasos)

#### 4.1 Generar nuevos secretos

```powershell
# JWT_SECRET
$newJWT = python -c "import secrets; print(secrets.token_urlsafe(96))"
Write-Host "Nuevo JWT: $newJWT"

# API Keys (contactar proveedores)
# VISI → Hexagon support
# Prometheus → Renovar token
# IoT → Re-generar en broker MQTT
```

#### 4.2 Cargar en Vault

```powershell
# Actualizar versión anterior de secreto
vault kv put secret/paverbd/prod/v2 `
  jwt_secret="$newJWT" `
  visi_bridge_api_key="[NEW]" `
  prometheus_api_key="[NEW]" `
  iot_api_key="[NEW]"
```

#### 4.3 Configurar período de transición (opcional)

```python
# En config.py: soportar ambas versiones durante 7 días
JWT_SECRET_OLD = vault.get_secret("paverbd/prod/v1/jwt_secret")
JWT_SECRET_NEW = vault.get_secret("paverbd/prod/v2/jwt_secret")

def verify_token_with_rotation(token):
    """Intenta decodificar con secreto nuevo; fallback a antiguo."""
    try:
        return jwt.decode(token, settings.JWT_SECRET_NEW, ...)
    except JWTError:
        return jwt.decode(token, settings.JWT_SECRET_OLD, ...)  # Legacy
```

#### 4.4 Notificar a clientes integrados

- **API consumers:** Notificar rotación de JWT (tokens nuevos válidos)
- **VISI bridge:** Actualizar credential en macro
- **Prometheus:** Notificar nuevo endpoint API key
- **IoT devices:** Push nueva key via MQTT

#### 4.5 Eliminar secreto antiguo

```powershell
# Después de 7 días de transición
vault kv delete secret/paverbd/prod/v1
```

---

## 5. TROUBLESHOOTING

### ❌ Error: "JWT_SECRET es OBLIGATORIO en producción"

**Causa:** `.env.production` no configurado o `VAULT_ENABLED=false`

**Solución:**
```powershell
# 1. Verificar que .env.production existe
ls core\backend\.env.production

# 2. Si no existe
cp core\backend\.env.example core\backend\.env.production

# 3. Rellenar valores
# JWT_SECRET debe tener >=64 caracteres
```

### ❌ Error: "VAULT: Connection refused"

**Causa:** Vault no está corriendo

**Solución:**
```powershell
# 1. Verificar Vault
curl http://localhost:8200/v1/sys/health

# 2. Si falla, iniciar Vault
docker ps | grep vault
docker run -d --name vault -p 8200:8200 vault:latest

# 3. O deshabilitar Vault localmente
# En .env: VAULT_ENABLED=false
```

### ❌ Error: "JWT token inválido / expirado"

**Causa:** JWT_SECRET cambió, token viejo ya no válido

**Solución:**
```bash
# 1. Limpieza de cookies/localStorage
# Browser DevTools → Application → Clear Storage

# 2. Re-login
curl -X POST http://127.0.0.1:8012/api/v1/auth/login \
  -H "Content-Type: application/json" \
  -d '{"username":"test","password":"Test123!@#"}'
```

### ❌ Secreto "REDACTED" en logs

**Causa:** Logging accidental de secretos

**Solución:** Auditar logs
```bash
cd core\backend
grep -r "JWT_SECRET\|API_KEY\|PASSWORD" *.log
# Si aparece: usar [REDACTED] en logging
```

---

## 6. POLÍTICA DE SEGURIDAD

### ✅ DO

- ✅ Usar `VAULT_ENABLED=true` en producción
- ✅ Rotar secretos anualmente mínimo
- ✅ Almacenar `.env.production` con permisos 600 (Windows: read-only)
- ✅ Usar HTTPS + certificados válidos en producción
- ✅ Auditar accesos a Vault mensualmente
- ✅ Documentar quién accede a cada secreto
- ✅ Usar diferentes JWT_SECRET para dev/staging/prod
- ✅ MFA en Vault (si está disponible)

### ❌ DON'T

- ❌ Commitear `.env` a Git (usar `.env.example` solo)
- ❌ Hardcodear secretos en código
- ❌ Usar misma contraseña para dev/staging/prod
- ❌ Compartir `.env` por email o Slack
- ❌ Dejar Vault en modo DEV (inseguro)
- ❌ Logging de JWT_SECRET completo
- ❌ Usar credenciales SQL `sa` en producción (usar usuario operativo)
- ❌ Renovar tokens sin cambiar JWT_SECRET

---

## 7. CHECKLIST ANTES DE LANZAR A PRODUCCIÓN

### Seguridad de Secretos

- [ ] Todos los secretos están en Vault (AWS/HashiCorp)
- [ ] `.env.production` NO está en Git
- [ ] JWT_SECRET tiene >=64 caracteres
- [ ] API keys renovadas (no son valores "test")
- [ ] DB_PASSWORD en Vault (si no es Windows Auth)
- [ ] HTTPS_ENABLED=true + certificado válido

### Auditoría

- [ ] Git history limpio (sin `.env` antiguo)
- [ ] BFG ejecutado si fue commiteado (git-filter-branch)
- [ ] Logs NO contienen secretos (buscar [REDACTED])
- [ ] Accesos a Vault loguedos (Vault audit trail)

### Operacional

- [ ] Rotación de secretos documentada (equipo OnCall sabe)
- [ ] Disaster recovery (backup de Vault)
- [ ] Renovación automática de JWT (refresh token)
- [ ] Rate limiting en `/auth/login` activo

---

## 8. RECURSOS

### Documentación Vault

- [HashiCorp Vault Docs](https://www.vaultproject.io/docs)
- [Vault API Auth Methods](https://www.vaultproject.io/api/auth)
- [Vault Python Client (hvac)](https://hvac.readthedocs.io/)

### Seguridad

- [OWASP Secrets Management](https://cheatsheetseries.owasp.org/cheatsheets/Secrets_Management_Cheat_Sheet.html)
- [12-Factor App: Config](https://12factor.net/config)
- [CWE-798: Hardcoded Credentials](https://cwe.mitre.org/data/definitions/798.html)

### Herramientas

- [git-secrets](https://github.com/awslabs/git-secrets) — Prevenir commits de secretos
- [BFG Repo Cleaner](https://rtyley.github.io/bfg-repo-cleaner/) — Limpiar historial
- [Vault CLI](https://www.vaultproject.io/downloads) — Gestión desde terminal

---

## CONTACTO

- **Xavier (Director):** xfontcuberta@paver.es
- **DevOps/Secrets:** [equipo responsable]
- **Auditoría:** [equipo compliance]

---

*Guía de Secrets Management v1.0 — PaverBD*
