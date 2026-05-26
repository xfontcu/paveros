const { spawn } = require('child_process');
const path = require('path');
const frontendDir = path.join(__dirname, 'frontend');
const proc = spawn('npm', ['run', 'dev'], {
  stdio: 'inherit',
  cwd: frontendDir,
  shell: true,
});
proc.on('error', (err) => console.error('Error:', err.message));
