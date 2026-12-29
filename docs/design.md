# Design

## Goal
Several Claude Desktop apps on one Windows PC, each signed in to its own account, without touching the
installed app and without ever handling credentials.

## Principles
- No vendor files in this repository. Each copy is built on the user's PC from their own install.
- Never read, copy or move sign-in tokens or credential files. MCP server entries are copied only when named.
- Never delete what the tool did not create. In an adopted folder only the app's own items are removed, so files placed inside them go with them. Never force-close an app. Never ask for admin rights.
- No telemetry. On start the window asks GitHub once whether a newer release exists; nothing about you or
  your apps is sent. An update is installed only when you press the button and its signature matches.
- The Claude Code account of an app is asked of Claude Code itself (`claude auth status`). Its email address is
  shown in the window and never stored or logged. The account of the desktop app is not read at all.

## How an instance is built
1. Copy the installed app into a staging folder, without the signature files.
2. Edit its manifest: own identity and publisher, own display name and execution alias; drop the service,
   firewall rules, startup task and extra applications; keep registry writes inside the package.
   An unknown capability, extension or application stops the run instead of being edited blindly.
3. Move the staging folder into place and register it as a developer-mode package.
4. Add shortcuts that start a small launcher. The launcher offers an update when the main app is newer,
   sets the instance's Claude Code folder and starts the app.

Each instance is started with `--user-data-dir` set to its package's real profile folder, under `LocalCache`,
and its `claude://` entry passes the same. Without it every package sees the same virtual `%APPDATA%\Claude`
path, and Claude Desktop takes a second instance for one already running.

## Safety
- State is written before the first side effect, so an interrupted create is visible and removable.
- An update keeps the previous copy until Windows has accepted the new one.
- Only packages registered from the instance's own folder can be unregistered, and only by `remove` or by undoing a failed `create`.
- A config folder is deleted only if the tool created it and no other instance shares from it.
- Folder links are removed as links; nothing is deleted through them.
- One lock for the whole tool, so two operations that change instances never run at once.

## Layout

| Path | Contents |
|---|---|
| `engine/twinberth.ps1` | entry point: arguments in, one JSON object out |
| `engine/lib/core/` | names, state files, safe file operations, JSON, results |
| `engine/lib/windows/` | every call that asks Windows about packages or the system |
| `engine/lib/instance/` | manifest edit and the create, update, remove, adopt and query operations |
| `engine/lib/sharing/` | shared folders, settings and MCP servers |
| `engine/lib/desktop/` | launcher, shortcuts, terminal command, PATH and icon |
| `tests/` | one file per area; `tests/support/` holds the fakes and fixtures |
| `app/` | Tauri desktop interface on top of the engine |
| `playbooks/`, `scripts/` | maintainer tasks and the check script |

## Decisions
- **PowerShell 5.1 compatible:** present on every supported PC, no runtime to install.
- **No test framework:** a small runner keeps the project free of dependencies.
- **Windows calls are isolated** in `engine/lib/windows/`, so tests never register or unregister anything.

## Not planned for the first version
macOS and Linux, switching accounts inside one window, merging the desktop apps' chat lists.

## Interface
Plain HTML, CSS and ES modules in a Tauri window. The shell accepts a fixed set of requests and hands them to
the engine. Vendor pictures are read from the user's own install while running, never stored here.

## Activating a package once

After a package is registered again, Windows can refuse its execution alias until the package has been
activated once. The launcher then activates it with an empty data folder, ends that process and starts the
alias. This is the only process Twinberth ends by force: it started it itself seconds before, and it has
no user data.
