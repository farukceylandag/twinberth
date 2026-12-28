// Stands in for the engine in a browser. It keeps its made-up apps for the tab's lifetime, so creating,
// updating and removing show on screen and survive a reload. `pictures` is put in front by serve.js.
// `?plain` draws a neutral stand-in instead of the local app's pictures, for images that get published.
if (location.search.includes('plain')) {
  const square =
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="200 184 224 224"><rect x="200" y="184" width="224" height="224" rx="56" fill="#d97757"/><g fill="none" stroke="#fff" stroke-width="22" stroke-linecap="round" stroke-linejoin="round"><circle cx="312" cy="238" r="20"/><path d="M312 258v108M276 286h72M248 318c4 30 30 48 64 48s60-18 64-48"/></g></svg>';
  Object.assign(pictures, { icon: `data:image/svg+xml,${encodeURIComponent(square)}`, codeIcon: '', chatIcon: '' });
}
const tile = (turn) =>
  pictures.icon &&
  'data:image/svg+xml,' +
    encodeURIComponent(
      `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 96 96"><image href="${pictures.icon}" width="96" height="96" style="filter:hue-rotate(${turn}deg)"/></svg>`,
    );

const version = '20.3155.2.0';
const sample = [
  {
    id: 'Work',
    displayName: 'Claude Work',
    health: 'ok',
    needsUpdate: false,
    version,
    command: 'work',
    color: '200',
    sizeMb: 1100,
    icon: tile(200),
    shareHistoryWith: '',
    shareRulesWith: 'main',
  },
  {
    id: 'Side',
    displayName: 'Side project',
    health: 'ok',
    needsUpdate: true,
    version: '20.3155.1.0',
    command: '',
    color: '140',
    icon: tile(140),
    shareHistoryWith: 'Work',
    shareRulesWith: 'Work',
  },
];
const check = { windows11x64: true, sourceVersion: version, ...pictures, developerMode: true, freeDiskGb: 120, claudeCli: true };
const empty = location.search.includes('empty');
let apps = JSON.parse(sessionStorage.getItem('fake-apps')) ?? (empty ? [] : sample);

const picture = (data, color) => (data ? `data:image/png;base64,${data}` : tile(color || 0));
const change = (id, values) => (apps = apps.map((app) => (app.id === id ? { ...app, ...values(app) } : app)));

const actions = {
  create: (r) =>
    apps.push({
      id: `App${Date.now()}`,
      displayName: r.name,
      health: 'ok',
      needsUpdate: false,
      version,
      command: r.command,
      color: String(r.color),
      icon: picture(r.iconData, r.color),
      shareHistoryWith: r.shareHistoryWith,
      shareRulesWith: r.shareRulesWith,
    }),
  update: (r) => change(r.id, () => ({ needsUpdate: false, version })),
  account: (r) => ({ loggedIn: r.id !== 'main', email: 'you@example.com', alsoIn: r.id === 'Side' ? ['Claude Work'] : [] }),
  connect: () => {},
  repair: (r) => change(r.id, () => ({ health: 'ok', needsUpdate: false, version })),
  edit: (r) =>
    change(r.id, (app) => {
      const customIcon = r.iconData === undefined ? app.customIcon : Boolean(r.iconData);
      const redrawn = r.iconData !== undefined || (!customIcon && String(r.color) !== app.color);
      return {
        displayName: r.name,
        color: String(r.color),
        command: r.command,
        customIcon,
        icon: redrawn ? picture(r.iconData, r.color) : app.icon,
      };
    }),
  remove: (r) => (apps = apps.filter((app) => app.id !== r.id)),
  releases: () => window.open('https://github.com/farukceylandag/twinberth/releases', '_blank', 'noopener'),
};

window.__TAURI__ = {
  core: {
    invoke: async (command, { request } = {}) => {
      // `?update` shows the banner for a newer release.
      if (command !== 'engine')
        return command === 'update_check' && location.search.includes('update') ? { version: '9.9.9', notes: '' } : null;
      if (!['check', 'list', 'releases'].includes(request.action)) await new Promise((done) => setTimeout(done, 1500));
      const answer = actions[request.action]?.(request);
      sessionStorage.setItem('fake-apps', JSON.stringify(apps));
      return { ok: true, code: 'ok', message: '', data: { check, list: apps, account: answer }[request.action] ?? null };
    },
  },
};
