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
    dir = execFileSync('powershell', ['-NoProfile', '-Command', '(Get-AppxPackage -Name Claude).InstallLocation'], { encoding: 'utf8' }).trim();
  } catch {}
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
const fake = `<script>
const pictures = ${JSON.stringify(installedPictures())};
// A copy shows the original icon with its hue turned, like the engine does.
const tile = (turn) => pictures.icon && 'data:image/svg+xml,' + encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 96 96"><image href="' + pictures.icon + '" width="96" height="96" style="filter:hue-rotate(' + turn + 'deg)"/></svg>');
const instances = [
  { id: 'Work', displayName: 'Claude Work', health: 'ok', needsUpdate: false, version: '20.3155.2.0', command: 'work', color: '200', icon: tile(200), shareHistoryWith: '', shareRulesWith: 'main' },
  { id: 'Side', displayName: 'Side project', health: 'ok', needsUpdate: true, version: '20.3155.1.0', command: '', color: '140', icon: tile(140), shareHistoryWith: 'Work', shareRulesWith: 'Work' },
];
const check = { windows11x64: true, sourceVersion: '20.3155.2.0', ...pictures, developerMode: true, freeDiskGb: 120, claudeCli: true };
window.__TAURI__ = { core: { invoke: async (_, { request }) => {
  if (!['check', 'list'].includes(request.action)) await new Promise((done) => setTimeout(done, 1500));
  const data = { check, list: location.search.includes('empty') ? [] : instances }[request.action] ?? null;
  return { ok: true, code: 'ok', message: '', data };
} } };
</script>`;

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
