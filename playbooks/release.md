# Release

Publishing needs the maintainer's explicit yes.

1. Set the same version in `app/package.json`, `app/src-tauri/Cargo.toml` and
   `app/src-tauri/tauri.conf.json`.
2. Update `docs/release-notes.md` and `docs/proofs.md`. State only what was really tried.
3. Run `playbooks/verify.md`, then `npm run build` in `app/` and install the result on a real PC.
4. Merge to `main`, push, and wait for the tests workflow to pass.
5. Tag `vX.Y.Z` and push the tag. The release workflow builds the installer and publishes it as a
   pre-release with `SHA256SUMS.txt`.
6. Download the published installer and check its checksum.
7. Point the download links in `README.md` at the new version.
