// PM2 Ecosystem — PaverBD by Fontcu
// Mantiene backend y frontend SIEMPRE vivos
// Si se caen → auto-restart en 3 segundos

module.exports = {
  apps: [
    {
      name: 'paverbd-backend',
      cwd: 'F:\\PaverBD\\production\\backend',
      script: 'C:\\Users\\xfontcuberta\\AppData\\Local\\Microsoft\\WindowsApps\\python3.11.exe',
      args: '-m uvicorn app.main:app --port 8002 --host 0.0.0.0',
      interpreter: 'none',
      autorestart: true,
      watch: false,
      max_restarts: 100,
      restart_delay: 3000,
      env: { PYTHONUNBUFFERED: '1' },
    },
    {
      name: 'paverbd-frontend',
      cwd: 'F:\\PaverBD\\production\\frontend',
      script: 'C:\\Program Files\\nodejs\\node.exe',
      args: 'node_modules/.bin/vite --port 3001 --host 0.0.0.0',
      interpreter: 'none',
      autorestart: true,
      watch: false,
      max_restarts: 100,
      restart_delay: 3000,
    },
  ],
}
