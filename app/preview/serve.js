// Shows the interface in a normal browser with made-up data: no Rust build, nothing changed on the PC.
import { execFileSync } from 'node:child_process';
import { existsSync, readFileSync } from 'node:fs';
import { readFile } from 'node:fs/promises';
import { createServer } from 'node:http';
import { extname, join } from 'node:path';

const root = join(import.meta.dirname, '..', 'ui');
const types = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.svg': 'image/svg+xml' };
// The real pictures of the installed Claude Desktop, read while serving; nothing of it is stored here.
function installedPictures() {
  let dir = '';
  try {
    dir = execFileSync('powershell', ['-NoProfile', '-Command', '(Get-AppxPackage -Name Claude).InstallLocation'], {
      encoding: 'utf8',
    }).trim();
  } catch {
    /* not there: the page does without it */
  }
  const read = (path, type) => {
    const file = join(dir, path);
    return dir && existsSync(file) ? `data:image/${type};base64,${readFileSync(file).toString('base64')}` : '';
  };
  return {
    icon: read('assets/Square44x44Logo.targetsize-96.png', 'png'),
    codeIcon: read('app/resources/JumpList-Code-Dark.ico', 'x-icon'),
    chatIcon: read('app/resources/JumpList-Chat-Dark.ico', 'x-icon'),
  };
}
const fake = `<script type="module">
const pictures = ${JSON.stringify(installedPictures())};
${readFileSync(join(import.meta.dirname, 'fake.js'), 'utf8')}</script>`;

createServer(async (request, response) => {
  const path = new URL(request.url, 'http://localhost').pathname;
  const name = path === '/' ? 'index.html' : path.slice(1);
  try {
    if (!/^[\w-]+\.\w+$/.test(name)) throw new Error('not found');
    let body = await readFile(join(root, name));
    if (name === 'index.html') body = body.toString().replace('<head>', `<head>${fake}`);
    response.writeHead(200, { 'content-type': `${types[extname(name)]}; charset=utf-8` }).end(body);
  } catch {
    response.writeHead(404).end();
  }
}).listen(4173, '127.0.0.1', () => console.log('http://127.0.0.1:4173'));
