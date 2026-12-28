import { canCreate, failedChecks, formError, hues, shareChoices, statusKey, suggestCommand } from './form.js';
import { text } from './strings.js';

const $ = (selector) => document.querySelector(selector);
const createDialog = $('#create');
const createForm = createDialog.querySelector('form');
const removeDialog = $('#remove');
let instances = [];

// The hue a shifted copy of the original orange icon ends up with.
const iconHue = (shift) => (15 + Number(shift)) % 360;

// One engine call. Always resolves to { ok, code, message, data }.
async function engine(request) {
  try {
    return await window.__TAURI__.core.invoke('engine', { request });
  } catch (error) {
    return { ok: false, code: 'failed', message: String(error), data: null };
  }
}

function element(tag, properties = {}, ...children) {
  const node = Object.assign(document.createElement(tag), properties);
  node.append(...children);
  return node;
}

function toast(message, bad = false) {
  const node = element('div', { className: bad ? 'toast bad' : 'toast', textContent: message });
  $('#toasts').append(node);
  setTimeout(() => node.remove(), bad ? 12000 : 6000);
}

const explain = (result) => text.errors[result.code] ?? (result.message || result.code);

function setBusy(message) {
  $('#busy-text').textContent = message;
  $('#busy').hidden = !message;
  // Nothing behind the overlay can be reached, by mouse or keyboard.
  for (const node of document.querySelectorAll('header, main')) node.inert = Boolean(message);
}

// A change to an instance: blocks the window, reports the outcome, reloads the list.
async function run(request) {
  setBusy(text.busy[request.action]);
  const result = await engine(request);
  setBusy('');
  if (!result.ok) toast(explain(result), true);
  else if (text.done[request.action]) toast(text.done[request.action]);
  await refresh();
  return result;
}

function sourceName(source) {
  if (!source) return text.shareOwn;
  if (source === 'main') return text.shareMain;
  return instances.find((i) => i.id === source)?.displayName ?? source;
}

function card(instance) {
  const status = statusKey(instance);
  const button = (label, onclick, className = '') =>
    element('button', { type: 'button', textContent: label, onclick, className });
  const row = (label, value) => [element('dt', { textContent: label }), element('dd', { textContent: value })];
  const { id } = instance;

  const actions = [];
  if (instance.health === 'ok') actions.push(button(text.open, () => run({ action: 'open', id }), 'primary'));
  if (status === 'update') actions.push(button(text.update, () => run({ action: 'update', id })));
  if (instance.health !== 'unfinished' && instance.health !== 'damaged') {
    actions.push(button(text.repair, () => run({ action: 'repair', id })));
  }
  if (instance.health !== 'damaged') actions.push(button(text.remove, () => askRemove(instance), 'danger'));

  const avatar = element('div', { className: 'avatar', textContent: [...instance.displayName][0]?.toUpperCase() ?? '?' });
  avatar.style.setProperty('--hue', iconHue(instance.color));

  const details = element('dl', { className: 'meta' });
  if (instance.command) details.append(...row(text.command, instance.command));
  if (instance.health !== 'damaged') {
    details.append(
      ...row(text.history, sourceName(instance.shareHistoryWith)),
      ...row(text.rules, sourceName(instance.shareRulesWith)),
      ...row(text.version, instance.version),
    );
  }

  return element(
    'article',
    { className: 'card' },
    element(
      'div',
      { className: 'top' },
      avatar,
      element(
        'div',
        {},
        element('h3', { textContent: instance.displayName }),
        element('span', { className: status === 'ok' ? 'badge' : 'badge bad', textContent: text.health[status] }),
      ),
    ),
    details,
    element('div', { className: 'actions' }, ...actions),
  );
}

function emptyState(allowed) {
  const create = element('button', { type: 'button', className: 'primary', textContent: text.newInstance, onclick: openCreate, disabled: !allowed });
  return element(
    'div',
    { className: 'empty' },
    element('h2', { textContent: text.emptyTitle }),
    element('p', { textContent: text.emptyBody }),
    create,
  );
}

async function refresh() {
  const [check, list] = await Promise.all([engine({ action: 'check' }), engine({ action: 'list' })]);
  if (!check.ok) toast(explain(check), true);
  if (!list.ok) toast(explain(list), true);
  instances = list.data ?? [];

  const notices = check.ok
    ? failedChecks(check.data).map((key) => {
        const [title, fix] = text.checks[key];
        return element('div', { className: 'notice' }, element('strong', { textContent: title }), ` — ${fix}`);
      })
    : [];
  $('#checks').replaceChildren(...notices);

  const allowed = check.ok && canCreate(check.data);
  $('#new').disabled = !allowed;
  $('#instances').replaceChildren(...(instances.length ? instances.map(card) : [emptyState(allowed)]));
}

function openCreate() {
  createForm.reset();
  $('#create-error').textContent = '';
  for (const select of createForm.querySelectorAll('select')) {
    select.replaceChildren(...shareChoices(instances, text).map(([value, label]) => new Option(label, value)));
  }
  createDialog.showModal();
}

function askRemove(instance) {
  removeDialog.querySelector('h2').textContent = text.removeTitle(instance.displayName);
  removeDialog.querySelector('input').checked = false;
  removeDialog.returnValue = '';
  removeDialog.onclose = () => {
    if (removeDialog.returnValue !== 'confirm') return;
    run({ action: 'remove', id: instance.id, deleteConfig: removeDialog.querySelector('input').checked });
  };
  removeDialog.showModal();
}

createForm.addEventListener('submit', async (event) => {
  event.preventDefault();
  const fields = Object.fromEntries(new FormData(createForm));
  fields.name = fields.name.trim();
  fields.color = Number(fields.color);
  const invalid = formError(fields);
  if (invalid) {
    $('#create-error').textContent = text.errors[invalid];
    return;
  }
  createDialog.close();
  const result = await run({ action: 'create', ...fields });
  if (result.ok) return;
  // Keep what was typed, so it can be corrected.
  $('#create-error').textContent = explain(result);
  createDialog.showModal();
});

// The command follows the name until the person types their own.
let commandTouched = false;
createForm.elements.name.addEventListener('input', () => {
  if (!commandTouched) createForm.elements.command.value = suggestCommand(createForm.elements.name.value);
});
createForm.elements.command.addEventListener('input', () => (commandTouched = true));
createForm.addEventListener('reset', () => (commandTouched = false));

createForm.querySelector('[value="cancel"]').addEventListener('click', () => createDialog.close());
$('#new').addEventListener('click', openCreate);
$('#refresh').addEventListener('click', refresh);

for (const node of document.querySelectorAll('[data-text]')) node.textContent = text[node.dataset.text];
for (const [index, hue] of hues.entries()) {
  const input = element('input', { type: 'radio', name: 'color', value: hue, defaultChecked: index === 0 });
  input.style.setProperty('--hue', iconHue(hue));
  input.setAttribute('aria-label', `${hue}`);
  $('#colors').append(input);
}

refresh();
