import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { text } from '../ui/strings.js';

test('the footer names the version that is built', () => {
  for (const file of ['../package.json', '../src-tauri/tauri.conf.json']) {
    const { version } = JSON.parse(readFileSync(new URL(file, import.meta.url), 'utf8'));
    assert.equal(text.appVersion, `Twinberth ${version}`);
  }
});
