const { spawn } = require('child_process');
const path = require('path');
const backendDir = path.join(__dirname, 'backend');
const proc = spawn('python', [
  '-m', 'uvicorn',
  'app.main:app',
  '--host', '127.0.0.1',
  '--port', '8002',
  '--reload',
  '--reload-dir', 'app',
], {
  stdio: 'inherit',
  cwd: backendDir,
  shell: true,
});
proc.on('error', (err) => console.error('Error:', err.message));
