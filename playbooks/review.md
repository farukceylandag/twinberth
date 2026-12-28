# Review a change for safety

Read the diff and the "Rules that must never be broken" in `AGENTS.md`. Then answer, with file and line:

1. Can it read, copy or print anything that signs a user in?
2. Can it delete or overwrite something the tool did not create, or follow a folder link while deleting?
3. If it stops halfway, is the state still visible and removable, and the old copy still usable?
4. Does a value from the interface reach PowerShell as code or as an extra argument?
5. Does it add a vendor file, telemetry, or a network call other than the update check?
6. Is there a test that fails without the change?

Report only problems you can point to. Do not edit while reviewing.
