# Twinberth: notes for coding assistants

Twinberth runs several Claude Desktop apps on one Windows PC, each signed in to its own account. This file
is the single source for any assistant working in the repository. `docs/design.md` explains why.

## Layout

| Path | Contents |
|---|---|
| `engine/` | PowerShell: does the work. One JSON object out per call (`engine/twinberth.ps1`) |
| `app/ui/` | Interface: plain HTML, CSS and ES modules, no framework |
| `app/styles/app.css` | Styles; built into `app/ui/styles.css` (not committed) |
| `app/src-tauri/` | Tauri shell; passes a fixed set of requests to the engine |
| `tests/`, `app/tests/` | Engine and interface tests |
| `playbooks/` | Step-by-step tasks: verify, review, interface check, release |

## Rules that must never be broken

- Never read, copy or move sign-in tokens or credential files.
- Never put Anthropic's files, pictures or fonts in the repository or the installer. Read them at run time
  from the user's own install.
- Never delete what the tool did not create, never delete through folder links, never force-close an app (the one exception is in `docs/design.md`),
  never ask for administrator rights.
- No telemetry. No rotating accounts around usage limits.
- Never run the real engine or `Add-AppxPackage` / `Remove-AppxPackage` to try something out. Tests use the
  fakes in `tests/support/`.

## Working here

- Write the failing test first. The engine must work in Windows PowerShell 5.1 and PowerShell 7.
- All Windows calls go through `engine/lib/windows/`, so tests can replace them.
- Keep dependencies at zero in the engine and the interface runtime.
- Product names are written "Claude Desktop" and "Claude Code". Interface labels use Title Case and live in
  `app/ui/strings.js`.
- Commits: `type: subject` (`feat`, `fix`, `docs`, `test`, `chore`).
- Branches are `feature/<name>` or `bugfix/<name>`. A change reaches `main` through a pull request that says
  plainly what changed and how it was checked.

## Check your work

```powershell
pwsh -File scripts\verify.ps1
```

It runs everything CI runs. See `playbooks/verify.md`.
