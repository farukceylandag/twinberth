// Shows the interface in a normal browser with made-up data: no Rust build, nothing touched on the PC.
import { readFile } from 'node:fs/promises';
import { createServer } from 'node:http';
import { extname, join } from 'node:path';

const root = join(import.meta.dirname, '..', 'ui');
const types = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.svg': 'image/svg+xml' };
const fake = `<script>
const instances = [
  { id: 'Work', displayName: 'Claude Work', health: 'ok', needsUpdate: false, version: '20.3155.2.0', command: 'work', color: '200', shareHistoryWith: '', shareRulesWith: 'main' },
  { id: 'Side', displayName: 'Side project', health: 'ok', needsUpdate: true, version: '20.3155.1.0', command: '', color: '140', shareHistoryWith: 'Work', shareRulesWith: 'Work' },
];
const check = { windows11x64: true, sourceVersion: '20.3155.2.0', developerMode: true, freeDiskGb: 120, claudeCli: true };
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
