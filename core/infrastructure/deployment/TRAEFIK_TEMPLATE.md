# Plantilla Traefik + Let's Encrypt

> **NOTA**: este archivo es **plantilla**. No se aplica automáticamente. Edita,
> revisa los hosts/emails/auth, y úsalo solo en infraestructura que tú controles.

## docker-compose.traefik.yml (plantilla)

```yaml
version: '3.9'

services:
  traefik:
    image: traefik:v3.0
    container_name: paverbd-traefik
    restart: unless-stopped
    command:
      - --providers.docker=true
      - --providers.docker.exposedbydefault=false
      - --entrypoints.web.address=:80
      - --entrypoints.websecure.address=:443
      - --entrypoints.web.http.redirections.entrypoint.to=websecure
      - --entrypoints.web.http.redirections.entrypoint.scheme=https
      # Cambia el email!
      - --certificatesresolvers.le.acme.email=admin@TU-DOMINIO.es
      - --certificatesresolvers.le.acme.storage=/letsencrypt/acme.json
      - --certificatesresolvers.le.acme.tlschallenge=true
      - --api.dashboard=true
      - --api.insecure=false
    ports:
      - "80:80"
      - "443:443"
    volumes:
      - /var/run/docker.sock:/var/run/docker.sock:ro
      - traefik-letsencrypt:/letsencrypt
    networks: [paverbd-net]
    labels:
      # Dashboard solo accesible con basic auth
      - traefik.enable=true
      - traefik.http.routers.dashboard.rule=Host(`traefik.TU-DOMINIO.es`)
      - traefik.http.routers.dashboard.tls=true
      - traefik.http.routers.dashboard.tls.certresolver=le
      - traefik.http.routers.dashboard.service=api@internal
      - traefik.http.routers.dashboard.middlewares=auth
      # htpasswd -nb admin TU-PASSWORD-FUERTE  →  sustituir aquí
      - "traefik.http.middlewares.auth.basicauth.users=admin:$$apr1$$xxx$$xxx"

  backend:
    labels:
      - traefik.enable=true
      - traefik.http.routers.api.rule=Host(`TU-DOMINIO.es`) && PathPrefix(`/api`,`/healthz`)
      - traefik.http.routers.api.tls=true
      - traefik.http.routers.api.tls.certresolver=le
      - traefik.http.services.api.loadbalancer.server.port=8002

  frontend:
    labels:
      - traefik.enable=true
      - traefik.http.routers.spa.rule=Host(`TU-DOMINIO.es`)
      - traefik.http.routers.spa.tls=true
      - traefik.http.routers.spa.tls.certresolver=le
      - traefik.http.services.spa.loadbalancer.server.port=80

volumes:
  traefik-letsencrypt: { driver: local }
```

## Checklist antes de exponer públicamente

- [ ] DNS A-record apunta al servidor PaverBD
- [ ] Puerto 80/443 abiertos en firewall (solo necesario para ACME challenge + HTTPS)
- [ ] htpasswd con password fuerte para el dashboard de Traefik
- [ ] CORS_ORIGINS en backend incluye `https://TU-DOMINIO.es`
- [ ] JWT_SECRET >=64 chars en `.env` de producción
- [ ] Rate limiting Redis activo (`REDIS_URL` set)
- [ ] Workers monitorizados (Prometheus scrape `/healthz/workers/metrics`)
- [ ] Logs JSON shipping a Loki
- [ ] Backups automatizados verificados (Task Scheduler activo)
- [ ] Backup OFF-SITE configurado
- [ ] Plan DR ensayado al menos 1 vez

## Alternativa: solo intranet (sin Let's Encrypt)

Si la app es **solo intranet** (recomendado para PaverBD inicial), usa nginx
local con cert self-signed o cert interna de empresa. Ver `frontend/nginx.conf`
ya configurado.
