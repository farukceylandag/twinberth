// Pure logic of the form and the list, kept apart from the page so it can be tested.

// Icon hue shifts in degrees; 0 keeps the original icon.
export const hues = [200, 140, 260, 320, 80, 0];

// The hue a shifted copy of the original orange icon ends up with.
export const iconHue = (shift) => (15 + Number(shift)) % 360;

export function suggestCommand(name) {
  const ascii = name
    .replaceAll('ı', 'i')
    .normalize('NFD')
    .replace(/\p{Mn}/gu, '')
    .toLowerCase()
    .replace(/[^a-z0-9]/g, '')
    .slice(0, 41);
  return ascii === 'claude' ? 'claude2' : ascii;
}

// What a terminal command may look like; "claude" itself is Claude Code's.
export const commandPattern = /^(?!claude$)[a-z0-9][a-z0-9-]{0,40}$/;

export function formError({ name, command }) {
  if (!name.trim() || name.trim().length > 64) return 'bad_name';
  if (command && !commandPattern.test(command)) return 'command_taken';
  return '';
}

// What history and rules can be shared with: nothing, the main folder, or a finished instance.
export function shareChoices(instances, text) {
  const others = instances.filter((i) => i.health !== 'unfinished' && i.health !== 'damaged');
  return [
    ['', text.shareOwn],
    ['main', text.shareMain],
    ...others.map((i) => [i.id, text.shareWith(i.displayName)]),
  ];
}

export function statusKey(instance) {
  return instance.health === 'ok' && instance.needsUpdate ? 'update' : instance.health;
}

export function failedChecks(check) {
  const failed = [];
  if (!check.windows11x64) failed.push('windows11x64');
  if (!check.sourceVersion) failed.push('sourceVersion');
  if (!check.developerMode) failed.push('developerMode');
  if (check.freeDiskGb < 2) failed.push('disk');
  if (!check.claudeCli) failed.push('claudeCli');
  return failed;
}

// A missing Claude Code only affects the optional terminal command.
export const canCreate = (check) => failedChecks(check).every((key) => key === 'claudeCli');
