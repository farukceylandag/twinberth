**Early preview. Experimental and unofficial: not affiliated with or supported by Anthropic.**

**Fixes a fault in 0.1.0:** two extra apps could not run side by side. Opening the second one brought up
the first. If you use 0.1.0, update, then press **Repair** once on each app (quit it first).

**Known issue:** right after **Repair**, an app may not start and shows "The app could not be started". Seen on
one PC; the cause is not known yet. Your data stays in place.

- New: rename an app; the tray shows the Claude mark in the color of each app; connect a Claude Code
  account from the window, with a warning when the same account is used elsewhere.
- Fixed: an app that cannot be started says why.
- From this version on Twinberth tells you about a newer one and installs it when you press **Update Now**.
- Download `Twinberth_*_x64-setup.exe`. It installs for your user only; no administrator rights.
- The installer is **not signed**, so Windows will warn about an unknown publisher
  ("More info" > "Run anyway"). Check the file against `SHA256SUMS.txt` first if in doubt.
- Read the risks in the [README](https://github.com/farukceylandag/twinberth#risks), and what has and
  has not been verified in [docs/proofs.md](https://github.com/farukceylandag/twinberth/blob/main/docs/proofs.md).
