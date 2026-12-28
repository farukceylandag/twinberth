import assert from 'node:assert/strict';
import test from 'node:test';
import { canCreate, failedChecks, formError, shareChoices, statusKey, suggestCommand } from '../ui/form.js';
import { text } from '../ui/strings.js';

const healthy = { windows11x64: true, sourceVersion: '1.0', developerMode: true, freeDiskGb: 20, claudeCli: true };

test('the suggested command is plain lowercase ascii and never "claude"', () => {
  assert.equal(suggestCommand('İş Hesabı 2'), 'ishesabi2');
  assert.equal(suggestCommand("Zoë's -work"), 'zoeswork');
  assert.equal(suggestCommand('Claude'), 'claude2');
  assert.equal(suggestCommand('仕事'), '');
});

test('the form refuses an empty name and a command the engine would refuse', () => {
  assert.equal(formError({ name: '  ', command: '' }), 'bad_name');
  assert.equal(formError({ name: 'a'.repeat(65), command: '' }), 'bad_name');
  assert.equal(formError({ name: 'Work', command: '-x' }), 'command_taken');
  assert.equal(formError({ name: 'Work', command: 'claude' }), 'command_taken');
  assert.equal(formError({ name: 'Work', command: 'work-2' }), '');
});

test('sharing offers own, main and finished instances only', () => {
  const choices = shareChoices(
    [
      { id: 'A', displayName: 'A', health: 'ok' },
      { id: 'B', displayName: 'B', health: 'unfinished' },
    ],
    text,
  );
  assert.deepEqual(
    choices.map(([value]) => value),
    ['', 'main', 'A'],
  );
});

test('a ready instance with a newer main app shows as updatable', () => {
  assert.equal(statusKey({ health: 'ok', needsUpdate: true }), 'update');
  assert.equal(statusKey({ health: 'files_missing', needsUpdate: true }), 'files_missing');
});

test('only a missing Claude Code still allows creating', () => {
  assert.deepEqual(failedChecks(healthy), []);
  assert.equal(canCreate({ ...healthy, claudeCli: false }), true);
  assert.equal(canCreate({ ...healthy, developerMode: false }), false);
  assert.equal(canCreate({ ...healthy, freeDiskGb: 1 }), false);
});
