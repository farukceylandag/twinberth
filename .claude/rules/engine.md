---
paths:
  - 'engine/**'
  - 'tests/**'
---

- Must run in Windows PowerShell 5.1 and PowerShell 7. A test file with non-ASCII text needs a UTF-8 byte order mark.
- Windows questions and package changes go only through `engine/lib/windows/`.
- An operation returns `New-Result`; it does not write to the output stream.
- Tests use `Test-That` and `Assert-Equal Expected Actual` from `tests/run.ps1`.
