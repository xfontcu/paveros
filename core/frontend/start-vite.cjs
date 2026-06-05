const path = require('path');
process.chdir(__dirname);
const viteBin = path.join(__dirname, 'node_modules', '.bin', 'vite.cmd');
require('child_process').spawn(viteBin, process.argv.slice(2), {
  stdio: 'inherit',
  cwd: __dirname,
  shell: true
});
