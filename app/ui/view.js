// Draws the sidebar and the page of the selected app. No state of its own.
import { button, element } from './dom.js';
import { iconHue, statusKey } from './form.js';
import { icon } from './icons.js';
import { text } from './strings.js';

export const mainId = 'main';

// A label with the picture of what it names, read from the person's own install. Text alone without it.
export const named = (label, src) => element('span', { className: 'named' }, ...(src ? [element('img', { src, alt: '' })] : []), label);

// The icon of the app itself when the engine found one, otherwise the first letter on its colour.
export function tile(src, name, color, className = 'tile') {
  if (src) return element('img', { className, src, alt: '' });
  const letter = element('span', { className: `${className} letter`, textContent: [...name][0]?.toUpperCase() ?? '?' });
  letter.style.setProperty('--hue', iconHue(color));
  return letter;
}

const dot = (ok, label) => element('span', { className: ok ? 'dot' : 'dot warn', title: label });
const status = (ok, label) => element('p', { className: 'status' }, dot(ok, label), label);

export function navigation(check, instances, selected, select) {
  const item = (id, name, picture, ok, label) =>
    element(
      'button',
      { type: 'button', className: 'nav-item', ariaCurrent: id === selected ? 'page' : 'false', onclick: () => select(id) },
      picture,
      element('span', { className: 'truncate me-auto', textContent: name }),
      dot(ok, label),
    );
  const main =
    check && item(mainId, text.mainApp, tile(check.icon, text.mainApp, 0, 'tile small'), Boolean(check.sourceVersion), text.mainBadge);
  const rows = instances.map((instance) => {
    const key = statusKey(instance);
    return item(
      instance.id,
      instance.displayName,
      tile(instance.icon, instance.displayName, instance.color, 'tile small'),
      key === 'ok',
      text.health[key],
    );
  });
  return [main, ...rows].filter(Boolean);
}

function facts(rows) {
  return element(
    'dl',
    { className: 'facts' },
    ...rows.map(([label, value, src]) => element('div', {}, element('dt', {}, named(label, src)), element('dd', { textContent: value }))),
  );
}

const hero = (picture, name, ...below) =>
  element('div', { className: 'hero' }, picture, element('h2', { className: 'display', textContent: name }), ...below);

// `account` is undefined while it is still being read.
const accountValue = (account) => {
  if (!account) return text.checking;
  if (account.unknown) return text.unknownAccount;
  return account.loggedIn ? account.email || text.connected : text.notConnected;
};
const accountRow = (account, check) => [text.account, accountValue(account), check?.codeIcon];
const connectButton = (account, onConnect) =>
  button(account?.loggedIn ? text.switchAccount : text.connect, 'play', onConnect, 'btn-sm btn-claude', !account);
const sharedNote = (account) =>
  account?.alsoIn?.length ? [element('p', { className: 'alert alert-subtle-warning', textContent: text.alsoIn(account.alsoIn) })] : [];

export function mainPage(check, account, onConnect, onOpen) {
  const found = Boolean(check.sourceVersion);
  return [
    hero(tile(check.icon, text.mainApp, 0, 'tile large'), text.mainApp, status(found, text.mainBadge)),
    facts([
      [text.version, found ? check.sourceVersion : text.missing, check.icon],
      ...(check.claudeCli ? [accountRow(account, check)] : []),
    ]),
    ...sharedNote(account),
    element(
      'div',
      { className: 'flex justify-center gap-2' },
      ...(found ? [button(text.open, 'play', onOpen, 'btn-primary')] : []),
      ...(check.claudeCli ? [connectButton(account, onConnect)] : []),
    ),
    element('p', { className: 'note', textContent: text.mainNote }),
  ];
}

export function instancePage(instance, sourceName, actions, check, account) {
  const key = statusKey(instance);
  const { health } = instance;
  const withAccount = health === 'ok' && Boolean(check?.claudeCli);

  const primary = [];
  if (health === 'ok') {
    primary.push(button(text.open, 'play', () => actions.open(instance), 'btn-primary'));
    if (withAccount) primary.push(connectButton(account, () => actions.run('connect', instance)));
  }
  if (key === 'update') primary.push(button(text.update, 'update', () => actions.run('update', instance), 'btn-subtle-neutral'));

  const manage = [];
  if (health !== 'damaged' && health !== 'unfinished') {
    manage.push(
      button(text.edit, 'image', () => actions.edit(instance), 'btn-sm btn-subtle-neutral'),
      button(text.repair, 'repair', () => actions.run('repair', instance), 'btn-sm btn-subtle-neutral'),
    );
  }
  if (health !== 'damaged') manage.push(button(text.remove, 'trash', () => actions.remove(instance), 'btn-sm btn-text-danger ms-auto'));

  const rows =
    health === 'damaged'
      ? []
      : [
          ...(withAccount ? [accountRow(account, check)] : []),
          [text.history, sourceName(instance.shareHistoryWith), check?.chatIcon],
          [text.rules, sourceName(instance.shareRulesWith), check?.codeIcon],
          ...(instance.command ? [[text.command, instance.command, check?.codeIcon]] : []),
          [text.version, instance.version, check?.icon],
          ...(instance.sizeMb ? [[text.size, text.megabytes(instance.sizeMb)]] : []),
        ];

  return [
    hero(
      tile(instance.icon, instance.displayName, instance.color, 'tile large'),
      instance.displayName,
      status(key === 'ok', text.health[key]),
    ),
    element('div', { className: 'flex justify-center gap-2 empty:hidden' }, ...primary),
    facts(rows),
    ...sharedNote(account),
    element('div', { className: 'flex flex-wrap gap-2' }, ...manage),
  ];
}

export function welcomePage(allowed, onCreate) {
  return [
    element(
      'div',
      { className: 'hero' },
      element('img', { src: 'hero.svg', alt: '', width: 220, height: 124 }),
      element('h2', { className: 'display', textContent: text.welcomeTitle }),
      element('p', { className: 'note', textContent: text.emptyBody }),
      button(text.newInstance, 'plus', onCreate, 'btn-primary', !allowed),
    ),
  ];
}

export function notice(key) {
  const [title, fix] = text.checks[key];
  return element(
    'div',
    { className: 'alert alert-subtle-warning flex items-center gap-2' },
    icon('alert'),
    element('span', {}, element('strong', { textContent: title }), `. ${fix}`),
  );
}
