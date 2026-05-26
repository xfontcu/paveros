# Puertos Esperados - PaverBD Production

## Configuración de Puertos

| Servicio | Puerto | Tipo | Notas |
|----------|--------|------|-------|
| **Backend (Uvicorn)** | 8012 | TCP | FastAPI - Python 3.11 |
| **Frontend (Vite)** | 3001 | TCP | React 18 + TypeScript |
| **Base de Datos** | 1433 | TCP | SQL Server PAVER-TEC-6 (Windows Auth) |

## Troubleshooting

### Puerto 8012 en Uso
```powershell
# Listar procesos usando puerto 8012
netstat -ano | findstr ":8012"

# Matar proceso específico
taskkill /PID <PID> /F
```

### Puerto 3001 en Uso
```powershell
# Frontend Vite
netstat -ano | findstr ":3001"

# Matar proceso
taskkill /PID <PID> /F
```

### Iniciar Servicios
```powershell
# Terminal 1: Backend
cd F:\PaverBD\production\backend
python -m uvicorn app.main:app --host 127.0.0.1 --port 8012 --reload

# Terminal 2: Frontend
cd F:\PaverBD\production\frontend
npm run dev
```

### Verificar Conectividad
```powershell
# Backend disponible
curl -s http://127.0.0.1:8012/docs

# Frontend disponible
curl -s http://127.0.0.1:3001
```

## Cambios Recientes (2026-05-07)

- ✅ **Problema 1 (BLOCKER)**: `catch_api_errors` decorador ahora exportado correctamente en `error_handler_fixed.py`
- ✅ **Problema 2 (MEDIA)**: Procesos en puertos 8002, 8010, 8012 limpiados
- ✅ **Problema 3 (ALTA)**: `.env.production` configurado:
  - DB_SERVER: PAVER-TEC-6
  - JWT_SECRET: valor seguro (96 chars)
  - IOT_API_KEY: valor seguro (64 chars)
  - VISI_WATCH_PATH: comentado (no existe en prod)

**Resultado**: Backend listo para arrancar en puerto 8012
