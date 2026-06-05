# PaverOS — Infrastructure

Configuración reproducible al 100% del entorno operativo: Docker, Nginx, IIS, certificados, servicios Windows, watchdog del sistema. Si esta carpeta se aplica desde cero en una máquina limpia, PaverOS arranca operativo en pocas horas.

## Qué entra aquí

- `docker/` — Dockerfiles y `docker-compose.yml` para servicios containerizables
- `nginx/` — Configuración de proxy inverso (cuando aplique)
- `iis/` — Configuración del servicio Windows nativo
- `windows-services/` — `.bat`/`.ps1` para instalar/desinstalar servicios Windows
- `certificates/` — Política de gestión TLS + scripts (NUNCA claves privadas en repo)
- `firewalls/` — Reglas de red documentadas

## Qué NO entra aquí

- Claves privadas, certificados con clave, credenciales → vault externo (Azure Key Vault, HashiCorp Vault, etc.)
- Backups productivos → volumen dedicado fuera del repo
- Configuración runtime que vive en BD → `database/seeds/`

## Principios

1. **Reproducibilidad 1:1**. Toda configuración versionada. Cero "setup manual desconocido".
2. **Cero secretos en repo**. Usar `.env.example` con placeholders; el `.env` real nunca se sube.
3. **Documentar dependencias del sistema operativo** (versión Windows, drivers ODBC, .NET runtime).
4. **Política de despliegue idempotente**: aplicar la configuración dos veces produce el mismo resultado.
