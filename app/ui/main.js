// State, engine calls and dialogs. Drawing lives in view.js and picker.js, rules in form.js.
import { button, element } from './dom.js';
import { canCreate, commandPattern, failedChecks, formError, hues, iconHue, shareChoices, suggestCommand } from './form.js';
import { icon } from './icons.js';
import { createPicker, iconData } from './picker.js';
import { text } from './strings.js';
import { instancePage, mainId, mainPage, named, navigation, notice, tile, welcomePage } from './view.js';

const $ = (selector) => document.querySelector(selector);
const createDialog = $('#create');
const createForm = createDialog.querySelector('form');
const removeDialog = $('#remove');
const editDialog = $('#edit');
const editForm = editDialog.querySelector('form');
let edited = null;
let instances = [];
let check = null;
// Claude Code account per app id, read when its page is first shown. An old answer stays on screen while
// it is read again, and one app is never asked about twice at once.
const accounts = new Map();
const reading = new Map();
let asked = new Set();
const sameDialog = $('#same-account');
// The page and an unfinished form come back after a reload.
let selected = localStorage.getItem('selected');
const draftKey = 'create-draft';

const createIcon = createPicker(
  'create-icon',
  () => (updatePreview(), saveDraft()),
  (message) => toast(message, true),
);
const changeIcon = createPicker(
  'change-icon',
  () => lockColors(),
  (message) => toast(message, true),
);

// One engine call. Always resolves to { ok, code, message, data }.
async function engine(request) {
  try {
    return await window.__TAURI__.core.invoke('engine', { request });
  } catch (error) {
    return { ok: false, code: 'failed', message: String(error), data: null };
  }
}

function toast(message, bad = false) {
  const tone = bad ? 'alert-subtle-danger' : 'alert-subtle-success';
  const node = element('div', { className: `alert ${tone} max-w-sm`, textContent: message });
  $('#toasts').append(node);
  setTimeout(() => node.remove(), bad ? 12000 : 6000);
}

const explain = (result) => text.errors[result.code] ?? (result.message || result.code);

function setBusy(message) {
  $('#busy-text').textContent = message;
  $('#busy').hidden = !message;
  // Nothing behind the overlay can be reached, by mouse or keyboard.
  for (const node of document.querySelectorAll('aside, main')) node.inert = Boolean(message);
}

// A change to an instance: blocks the window, reports the outcome, reloads the list.
async function run(request) {
  setBusy(text.busy[request.action]);
  const result = await engine(request);
  // The cover stays until the screen shows the new state.
  await refresh();
  setBusy('');
  if (!result.ok) toast(explain(result), true);
  else if (text.done[request.action]) toast(text.done[request.action]);
  return result;
}

function sourceName(source) {
  if (!source) return text.shareOwn;
  if (source === 'main') return text.shareMain;
  return instances.find((i) => i.id === source)?.displayName ?? source;
}

function openCreate() {
  createForm.reset();
  createIcon.reset();
  $('#create-error').textContent = '';
  for (const select of createForm.querySelectorAll('select')) {
    select.replaceChildren(...shareChoices(instances, text).map(([value, label]) => new Option(label, value)));
  }
  restoreDraft();
  updatePreview();
  createDialog.showModal();
}

function saveDraft() {
  const fields = Object.fromEntries(new FormData(createForm));
  sessionStorage.setItem(draftKey, JSON.stringify({ fields, icon: createIcon.state(), commandTouched }));
}

function restoreDraft() {
  const draft = JSON.parse(sessionStorage.getItem(draftKey));
  if (!draft) return;
  for (const [name, value] of Object.entries(draft.fields)) {
    if (name !== 'create-icon') createForm.elements[name].value = value;
  }
  createIcon.restore(draft.icon);
  commandTouched = draft.commandTouched;
}

const forgetDraft = () => sessionStorage.removeItem(draftKey);

// Shows what is about to be created.
function updatePreview() {
  const { name, color } = createForm.elements;
  const shown = name.value.trim() || text.namePlaceholder;
  const picture = createIcon.picture(color.value);
  const preview = tile(picture || check?.icon, shown, color.value);
  preview.id = 'preview-tile';
  // The engine turns the hue of the original icon by the same angle.
  if (!picture && check?.icon) preview.style.filter = `hue-rotate(${color.value}deg)`;
  $('#preview-tile').replaceWith(preview);
  $('#preview-name').textContent = shown;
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

// A chosen picture has its own colours: the swatches only matter for the original and the drawn icons.
function lockColors() {
  const state = changeIcon.state().chosen;
  const locked = state === 'upload' || (state === null && edited.customIcon);
  for (const input of editDialog.querySelectorAll('input[type="radio"][name="color"]')) input.disabled = locked;
  $('#color-note').hidden = !locked;
}

function askEdit(instance) {
  edited = instance;
  editForm.reset();
  // Nothing is preselected, so the picture stays unless another one is chosen.
  changeIcon.reset(null);
  $('#edit-title').textContent = text.editTitle(instance.displayName);
  $('#edit-error').textContent = '';
  editForm.elements.name.value = instance.displayName;
  editForm.elements.command.value = instance.command;
  const color = editDialog.querySelector(`input[name="color"][value="${Number(instance.color)}"]`);
  if (color) color.checked = true;
  lockColors();
  editDialog.showModal();
}

editForm.addEventListener('submit', async (event) => {
  event.preventDefault();
  const command = editForm.elements.command.value.trim();
  const name = editForm.elements.name.value.trim();
  if (!name) {
    $('#edit-error').textContent = text.errors.bad_name;
    return;
  }
  const color = Number(editForm.querySelector('input[name="color"]:checked')?.value ?? edited.color);
  if (command && !commandPattern.test(command)) {
    $('#edit-error').textContent = text.errors.command_taken;
    return;
  }
  const picture = changeIcon.picture(color);
  const request = { action: 'edit', id: edited.id, name, color, command };
  if (picture !== null) request.iconData = picture && iconData(picture);
  editDialog.close();
  const result = await run(request);
  if (!result.ok) {
    $('#edit-error').textContent = explain(result);
    editDialog.showModal();
  }
});
editDialog.querySelector('[value="cancel"]').addEventListener('click', () => editDialog.close());

// A warning only: the same account in two apps is allowed.
async function openApp(instance) {
  if (!accounts.has(instance.id)) await reading.get(instance.id);
  const account = accounts.get(instance.id);
  if (!account?.alsoIn?.length) return run({ action: 'open', id: instance.id });
  sameDialog.querySelector('p').textContent = text.alsoIn(account.alsoIn);
  sameDialog.returnValue = '';
  sameDialog.onclose = () => sameDialog.returnValue === 'confirm' && run({ action: 'open', id: instance.id });
  sameDialog.showModal();
}

const pageActions = {
  run: (action, instance) => run({ action, id: instance.id }),
  open: openApp,
  remove: askRemove,
  edit: askEdit,
};

function readAccount(id) {
  if (reading.has(id) || asked.has(id)) return;
  asked.add(id);
  const answer = engine({ action: 'account', id }).then((result) => {
    reading.delete(id);
    accounts.set(id, (result.ok && result.data) || { unknown: true });
    draw();
  });
  reading.set(id, answer);
}
function select(id) {
  selected = id;
  localStorage.setItem('selected', id ?? '');
  draw();
}

function draw() {
  $('#nav').replaceChildren(...navigation(check, instances, selected, select));
  const instance = instances.find((i) => i.id === selected);
  const allowed = Boolean(check) && canCreate(check);
  let page;
  if (instance) page = instancePage(instance, sourceName, pageActions, check, accounts.get(instance.id));
  else if (selected === mainId && check)
    page = mainPage(
      check,
      accounts.get(mainId),
      () => run({ action: 'connect', id: mainId }),
      () => run({ action: 'open', id: mainId }),
    );
  else page = welcomePage(allowed, openCreate);
  $('#page').replaceChildren(...page);
  // Labels of the fixed markup that name a product get its picture too.
  for (const node of document.querySelectorAll('[data-brand]')) {
    node.replaceChildren(named(text[node.dataset.brandText], check?.[node.dataset.brand]));
  }
  $('#new').disabled = !allowed;
  if (check?.claudeCli && (instance?.health === 'ok' || selected === mainId)) readAccount(selected);
}

let looks = 0;
async function refresh() {
  const look = ++looks;
  const [checked, list] = await Promise.all([engine({ action: 'check' }), engine({ action: 'list' })]);
  if (look !== looks) return;
  if (!checked.ok) toast(explain(checked), true);
  if (!list.ok) toast(explain(list), true);
  check = checked.ok ? checked.data : null;
  instances = list.data ?? [];
  asked = new Set();
  if (selected !== mainId && !instances.some((i) => i.id === selected)) selected = instances[0]?.id ?? null;

  $('#checks').replaceChildren(...(check ? failedChecks(check).map(notice) : []));
  draw();
  return checked.ok && list.ok;
}

createForm.addEventListener('submit', async (event) => {
  event.preventDefault();
  const fields = Object.fromEntries(new FormData(createForm));
  delete fields['create-icon'];
  fields.name = fields.name.trim();
  fields.color = Number(fields.color);
  const invalid = formError(fields);
  if (invalid) {
    $('#create-error').textContent = text.errors[invalid];
    return;
  }
  const picture = createIcon.picture(fields.color);
  createDialog.close();
  const before = new Set(instances.map((i) => i.id));
  const result = await run({ action: 'create', ...fields, iconData: picture && iconData(picture) });
  if (result.ok) {
    forgetDraft();
    select(instances.find((i) => !before.has(i.id))?.id ?? selected);
    return;
  }
  // Keep what was typed, so it can be corrected.
  $('#create-error').textContent = explain(result);
  createDialog.showModal();
});

// The command follows the name until the person types their own.
let commandTouched = false;
createForm.elements.name.addEventListener('input', () => {
  if (!commandTouched) createForm.elements.command.value = suggestCommand(createForm.elements.name.value);
});
createForm.addEventListener('input', () => updatePreview());
createForm.addEventListener('input', () => queueMicrotask(saveDraft));
// Cancel and Escape throw the draft away; a reload does not.
createDialog.addEventListener('cancel', forgetDraft);
createForm.elements.command.addEventListener('input', () => (commandTouched = true));
createForm.addEventListener('reset', () => (commandTouched = false));

createForm.querySelector('[value="cancel"]').addEventListener('click', () => (forgetDraft(), createDialog.close()));
$('#new').addEventListener('click', openCreate);
$('#refresh').addEventListener('click', async () => {
  if (await refresh()) toast(text.refreshed);
});
$('#news-list').append(
  ...text.changes.map(([kind, line]) =>
    element(
      'li',
      {},
      element('span', {
        className: `badge ${kind === 'fix' ? 'badge-subtle-warning' : 'badge-subtle-success'} me-2`,
        textContent: text.changeKinds[kind],
      }),
      line,
    ),
  ),
);
$('#releases').addEventListener('click', () => $('#news').showModal());
$('#all-releases').addEventListener('click', async () => {
  const result = await engine({ action: 'releases' });
  if (!result.ok) toast(explain(result), true);
});

for (const node of document.querySelectorAll('[data-text]')) node.textContent = text[node.dataset.text];
for (const node of document.querySelectorAll('[data-icon]')) node.prepend(icon(node.dataset.icon));
for (const node of document.querySelectorAll('[data-placeholder]')) node.placeholder = text[node.dataset.placeholder];
for (const [index, hue] of hues.entries()) {
  const input = element('input', { type: 'radio', name: 'color', value: hue, defaultChecked: index === 0 });
  input.style.setProperty('--hue', iconHue(hue));
  input.setAttribute('aria-label', text.colors[hue]);
  $('#colors').append(input);
}
for (const hue of hues) {
  const input = element('input', { type: 'radio', name: 'color', value: hue });
  input.style.setProperty('--hue', iconHue(hue));
  input.setAttribute('aria-label', text.colors[hue]);
  $('#edit-colors div').append(input);
}
$('#create-picker').append(createIcon.node);
$('#change-picker').append(changeIcon.node);

// A newer release is offered once per start. No answer (offline, no release yet) means no banner.
async function offerUpdate() {
  const release = await window.__TAURI__.core.invoke('update_check').catch(() => null);
  if (!release) return;
  const install = button(text.updateNow, 'update', async () => {
    setBusy(text.busy.selfUpdate);
    try {
      await window.__TAURI__.core.invoke('update_install');
    } catch (error) {
      toast(String(error), true);
    }
    setBusy('');
  });
  $('#update').replaceChildren(
    element(
      'div',
      { className: 'alert alert-subtle-success flex items-center gap-2' },
      element('span', { className: 'me-auto', textContent: text.available(release.version) }),
      install,
    ),
  );
}
offerUpdate();

// The splash stays until the first list is drawn, and long enough not to flash.
const minimum = new Promise((done) => setTimeout(done, 900));
Promise.all([refresh(), minimum]).finally(() => {
  $('#splash').classList.add('done');
  if (sessionStorage.getItem(draftKey) && !$('#new').disabled) openCreate();
});

// Apps also change outside this window (an update from a shortcut), so look again on return.
window.addEventListener('focus', () => {
  if ($('#busy').hidden && !document.querySelector('dialog[open]')) refresh();
});
