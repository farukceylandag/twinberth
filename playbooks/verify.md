# Verify a change

1. Run `pwsh -File scripts\verify.ps1` from the repository root. It needs Node 22, Rust and both PowerShells.
2. Do not run two engine test runs at once: they share one lock.
3. Read every result. A skipped or unrun check is not a pass; say which one and why.
4. If the change shows on screen, also follow `playbooks/interface-check.md`.
