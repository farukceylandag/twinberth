# Release

Publishing needs the maintainer's explicit yes. The signing key is the repository secret
`TAURI_SIGNING_PRIVATE_KEY`; its only other copy is the maintainer's. Without it installed apps can no
longer be updated.

1. Set the same version in `app/package.json`, `app/src-tauri/Cargo.toml` and
   `app/src-tauri/tauri.conf.json`.
2. Update `docs/release-notes.md` and `docs/proofs.md`. State only what was really tried.
3. Run `playbooks/verify.md`, then `npm run build` in `app/` and install the result on a real PC.
4. Merge to `main`, push, and wait for the tests workflow to pass.
5. Tag `vX.Y.Z` and push the tag. The release workflow builds and signs the installer and publishes it
   with `SHA256SUMS.txt` and `latest.json`, which installed apps read to offer the update. It must not be
   a pre-release: the update address points at the latest full release.
6. Download the published installer and check its checksum.
7. Point the download links in `README.md` at the new version.
