# Twinberth

Run more than one Claude desktop app on Windows, side by side, each signed in to its own account.

> **Experimental.** There is no graphical interface yet, and creating an instance has only been tested
> against fakes. Do not use it on data you cannot afford to lose.

Twinberth is an independent project. It is **not affiliated with, endorsed by or supported by Anthropic**.
"Claude" is a trademark of Anthropic.

## What it does

The Claude desktop app allows one copy of itself and one signed-in account. Twinberth builds a second (third,
fourth) registered Windows app from the copy **already installed on your PC**, so each has its own name,
Start menu entry, window and data.

For every instance you choose, separately for chat history and for rules and plugins:

| Choice | Meaning |
|---|---|
| its own | nothing is shared |
| `main` | the same as your main `~/.claude` folder |
| another instance | the same as that instance |

Sign-in is never shared, and Twinberth never reads, copies or moves sign-in tokens or credential files.

One exception you choose yourself: `-Mcp` copies the named MCP server entries from `~/.claude.json` as they
are, **including any keys or tokens written inside them**. Without `-Mcp` nothing is copied.

## Requirements

- Windows 11, x64
- The Claude desktop app, installed
- Developer Mode on (Settings > System > For developers). Twinberth never turns it on for you.
- About 1 GB of disk space per instance, and at least 2 GB free to create or update one
- Claude Code, only if you want a terminal command per instance

## Usage

```powershell
powershell -ExecutionPolicy Bypass -File engine\twinberth.ps1 check
powershell -ExecutionPolicy Bypass -File engine\twinberth.ps1 create -Name "Work" -Command work -ShareRulesWith main
powershell -ExecutionPolicy Bypass -File engine\twinberth.ps1 list
powershell -ExecutionPolicy Bypass -File engine\twinberth.ps1 update -Id Work
powershell -ExecutionPolicy Bypass -File engine\twinberth.ps1 remove -Id Work
```

Every call prints one JSON object: `{ ok, code, message, data }`.

| Command | What it does |
|---|---|
| `check` | reports whether this PC can run an instance |
| `create` | builds and registers a new instance |
| `list` | shows instances, their health and whether an update is waiting |
| `update` | rebuilds an instance after the main app has updated |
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

Remove every instance with `remove`, then delete `%USERPROFILE%\.twinberth`. Claude Code folders
(`%USERPROFILE%\.claude-<name>`) are kept unless you pass `-DeleteConfig`.

## Development

No dependencies and no build step. Tests use temporary folders and fake every Windows packaging call.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tests\run.ps1
pwsh -NoProfile -File tests\run.ps1
```

See [docs/design.md](docs/design.md) for how it works and [docs/proofs.md](docs/proofs.md) for what has
been verified on a real PC.

## License

[MIT](LICENSE)
