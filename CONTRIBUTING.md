# Contributing

Issues and pull requests are welcome. Changes reach `main` only through a pull request that passes the tests and
that the maintainer approves.

1. Read [AGENTS.md](AGENTS.md): layout and the rules that must never be broken. They apply to people too.
2. Write the failing test first.
3. Run `pwsh -File scripts\verify.ps1` before opening a pull request.
4. Say what you tried on a real PC and what you did not.
5. Name the branch `feature/<name>` or `bugfix/<name>`.

## Lint

`pwsh -File scripts\lint.ps1` checks PowerShell (PSScriptAnalyzer), JavaScript, CSS and HTML (ESLint, Prettier) and
Rust (rustfmt, clippy). Add `-Fix` to rewrite what can be rewritten. `scripts\verify.ps1` runs it too.
