# Spellbook

Dependency-free "developer clipboard" proof of concept: a PowerShell module plus private contract fixtures and research prototypes. There is no build, lint, or package manifest, and the directory is not a git repo.

## Commands

```powershell
# Main test suite (16 checks; mocks the clipboard writer, never touches the real clipboard)
powershell -NoProfile -File .\Spellbook.Tests.ps1

# Try the module by hand
Import-Module .\Spellbook.psm1 -Force

# Research prototypes (standalone, each prints PASS lines and a RESULT line)
powershell -NoProfile -File .\research\heliboard-2529\selection-boundary-model.ps1
powershell -NoProfile -File .\research\heliboard-2529\snippet-lookup-prototype.ps1

# Android contract fixture (Python unittest; run one test with: ... Fixture.test_literal_command)
python .\android-contract-fixture.py
```

- Tests are a single hand-rolled script (`Check` / `Refuses` helpers), not Pester. Add a check there and update the hard-coded `16` in the final `RESULT:` line.
- `test_fixed_argv_stdin_transport` shells out to `cat`, so it fails on plain Windows (POSIX/Termux only). Python is not installed on this machine, and `python` resolves to the Store shim. `uv run --python 3.12 android-contract-fixture.py` works.

## Architecture

- `Spellbook.psm1` exports `New-SpellbookEntry` (capture and validate) and `Copy-SpellbookEntry` (explicit copy). Entries are in-memory `pscustomobject`s with `Contract = 'spellbook-entry/v1'`, `Kind` (`Evidence` or `Command`), `Shell` (`none` or `powershell`), `Text`, `Sha256`.
- The digest is SHA-256 over `"spellbook-entry/v1`n<Kind>`n<Shell>`n<Text>"`. It acts as an identity and tamper check, not a signature. `Copy-SpellbookEntry` re-runs `New-SpellbookEntry` on the entry and compares `Shell` and `Sha256`, so any mutation is refused.
- `Write-SpellbookClipboard` is the only function that touches the clipboard. It is deliberately not exported, so tests replace it inside the module scope (`& $module { function script:Write-SpellbookClipboard ... }`) to capture writes.
- `android-contract-fixture.py` re-implements the same contract in Python (`Command` uses shell `sh`, writer is injected). It must stay behaviorally in step with the PowerShell version (same limits, same digest format). It is a contract fixture only, not an Android app or upstream patch.
- `research/heliboard-2529/` holds standalone models for HeliBoard issue 2529 (selection replacement, snippet lookup). They are independent of the module.
- `*-receipt-*.txt` are recorded verification evidence, and `upstream-comment-draft.md` is an unpublished draft for PowerToys #51173. Treat both as historical records, not files to regenerate.

## Safety invariants (enforced by tests; do not weaken)

- Copy-only: nothing is ever executed, pasted, or auto-run, and the clipboard is never read. Receipts report `Executed = $false`.
- Default kind is `Evidence`. `Command` must be requested explicitly, and `Copy -As` must match the entry's kind (case-sensitive `-cne` comparisons).
- Limits: non-blank, at most 65536 chars, no control characters (`\x00-\x08 \x0B \x0C \x0E-\x1F \x7F-\x9F`; CR/LF/tab allowed only for Evidence). A Command must be a single line, with no tabs, that parses cleanly with the PowerShell parser.
- The `-WhatIf` path must not write to the clipboard. Warnings are emitted before the `ShouldProcess` check.
- Fail closed: ambiguous or invalid input is refused or left unchanged, as in the HeliBoard models.
- README and docs must not overclaim. Syntax checking is not security approval, and the fixtures validate first-slice behavior only (no Android integration is claimed).
