import js from '@eslint/js';
import globals from 'globals';

export default [
  { ignores: ['src-tauri/**', 'ui/styles.css'] },
  js.configs.recommended,
  { files: ['ui/**/*.js', 'preview/fake.js'], languageOptions: { globals: { ...globals.browser, pictures: 'readonly' } } },
  { files: ['preview/serve.js', 'tests/**/*.js', '*.config.js'], languageOptions: { globals: globals.node } },
  { rules: { eqeqeq: 'error', 'no-var': 'error', 'prefer-const': 'error' } },
];
