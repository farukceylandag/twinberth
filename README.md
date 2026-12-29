<p align="center"><img src="app/ui/logo.svg" alt="Twinberth logo" width="96"></p>

# Twinberth

Run more than one Claude Desktop app on Windows, side by side, each signed in to its own account.

[![Release](https://img.shields.io/github/v/release/farukceylandag/twinberth)](https://github.com/farukceylandag/twinberth/releases)
[![Tests](https://github.com/farukceylandag/twinberth/actions/workflows/tests.yml/badge.svg)](https://github.com/farukceylandag/twinberth/actions/workflows/tests.yml)
[![License](https://img.shields.io/github/license/farukceylandag/twinberth)](LICENSE)

**[Download for Windows x64](https://github.com/farukceylandag/twinberth/releases)**

<p align="center"><img src="docs/images/window.png" alt="The Twinberth window with an app called Studio" width="720"></p>

> **Experimental.** Creating, repairing and signing in have been tried on one PC only. Do not use it on data you cannot afford to lose. See
> [what has been verified](docs/proofs.md).

Twinberth is an independent project. It is **not affiliated with, endorsed by or supported by Anthropic**.
"Claude" is a trademark of Anthropic.

## What it does

The Claude Desktop app allows one copy of itself and one signed-in account. Twinberth builds a second (third,
fourth) registered Windows app from the copy **already installed on your PC**, so each has its own name,
Start menu entry, window and data.

For every instance you choose, separately for chat history and for rules and plugins:

| Choice | Meaning |
|---|---|
| its own | nothing is shared |
| `main` | the same as your main `~/.claude` folder |
| another instance | the same as that instance |

A shared chat started under another account cannot be resumed in place: Claude Code asks you to continue it
as a copy (`claude --resume <id> --fork-session`), which sends its history under the account you resume with.

Sign-in is never shared, and Twinberth never reads, copies or moves sign-in tokens or credential files. To show
which Claude Code account an app uses, it asks Claude Code (`claude auth status`); it does not store the answer.

One exception you choose yourself: `-Mcp` copies the named MCP server entries from `~/.claude.json` as they
are, **including any keys or tokens written inside them**. Without `-Mcp` nothing is copied.

Twinberth checks GitHub for a newer release when it starts and installs it when you press **Update Now**.
Nothing about you or your apps is sent.

## Requirements

- Windows 11, x64
- The Claude Desktop app, installed
- Developer Mode on (Settings > System > For developers). Twinberth never turns it on for you.
- About 1 GB of disk space per instance, and at least 2 GB free to create or update one
- Claude Code, only if you want a terminal command per instance

## Usage

**Download:** [Twinberth 0.1.1 installer for Windows x64](https://github.com/farukceylandag/twinberth/releases/download/v0.1.1/Twinberth_0.1.1_x64-setup.exe) ·
[SHA256SUMS.txt](https://github.com/farukceylandag/twinberth/releases/download/v0.1.1/SHA256SUMS.txt) ·
[all releases](https://github.com/farukceylandag/twinberth/releases)

The installer is not signed, so Windows warns about an unknown publisher (**More info** > **Run anyway**).

### 1. Create an app

Press **New App**, give it a name, pick an icon and a color, and choose what it shares. Building takes a few
minutes. Then open it and sign in with your other account.

<p align="center"><img src="docs/images/create.gif" alt="Creating a new app: the empty start page, the form, the build screen and the finished app" width="720"></p>

### 2. Change it later

**Edit** changes the name, the icon, the color and the terminal command. The desktop, Start menu and tray icons
follow.

**Connect Account** signs Claude Code in for that app in your browser and opens the app, where you sign in with
the same account. If that account is also connected elsewhere, the app's page says so and **Open** asks first.

<p align="center"><img src="docs/images/edit.gif" alt="Editing the name, icon and color of an app" width="720"></p>

### 3. Or use a terminal

The same work can be done from a terminal:

```powershell
powershell -ExecutionPolicy Bypass -File engine\twinberth.ps1 check
powershell -ExecutionPolicy Bypass -File engine\twinberth.ps1 create -Name "Work" -Command work -ShareRulesWith main
powershell -ExecutionPolicy Bypass -File engine\twinberth.ps1 list
powershell -ExecutionPolicy Bypass -File engine\twinberth.ps1 update -Id Work
powershell -ExecutionPolicy Bypass -File engine\twinberth.ps1 remove -Id Work
```

<p align="center"><img src="docs/images/terminal.gif" alt="Creating, listing, editing and removing an app from PowerShell" width="720"></p>

The answers in the animation are shortened. Every call prints one JSON object: `{ ok, code, message, data }`. What changed something, and how it
ended, is also kept in `%USERPROFILE%\.twinberth\engine.log`; include it when you report a problem.

| Command | What it does |
|---|---|
| `check` | reports whether this PC can run an instance |
| `create` | builds and registers a new instance |
| `list` | shows instances, their health and whether an update is waiting |
| `open` | starts an instance, offering an update first when the main app is newer; `-Id main` starts your regular app |
| `edit` | sets `-Name`, `-Color` and `-Command` (no `-Command` removes it); `-IconDataFile` sets a picture (a base64 text file), `-OriginalIcon` the original one |
| `update` | rebuilds an instance after the main app has updated |
| `account` | reports the Claude Code account of `-Id` (`main` for your regular app) and where else it is used |
| `connect` | signs Claude Code in for `-Id` in your browser; for an extra app it also opens it |
| `repair` | rebuilds an instance and restores its shortcuts and command |
| `remove` | unregisters an instance. **This deletes the app data of that instance.** |
| `adopt` | takes over an instance that was built by hand |
| `mcp-list` | names of your MCP servers, to pass to `create -Mcp` |
| `settings-diff`, `settings-apply` | compare and re-sync shared settings |

## Risks

- It edits a copy of the app's package manifest. An app update can break this at any time.
- Check Anthropic's terms for your account before using it. Using several accounts to get around usage
  limits is not what this is for.
- Developer Mode lets unsigned packages be registered on your PC.
- All instances write to the same application log folder.

## Uninstall

Uninstalling the Twinberth app leaves your instances in place and working: they hold your data. To get rid
of them, remove each one first (the **Remove** button, or `remove`), then delete `%USERPROFILE%\.twinberth`. Claude Code folders
(`%USERPROFILE%\.claude-<name>`) are kept unless you pass `-DeleteConfig`.

## Development

The engine has no dependencies. The app needs Node 22 and Rust. Tests use temporary folders and fake every
Windows packaging call; one command runs all of them:

```powershell
pwsh -File scripts\verify.ps1
```

To look at the interface without building it: `npm run preview` in `app/`. See [CONTRIBUTING.md](CONTRIBUTING.md).

See [docs/design.md](docs/design.md) for how it works and [docs/proofs.md](docs/proofs.md) for what has
been verified on a real PC.

## License

[MIT](LICENSE)
