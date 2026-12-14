# Spellbook — synthetic Windows slice (v1)

A local, dependency-free PowerShell proof of the developer clipboard concept. No
history watcher, cloud sync, credential store, automatic execution, Android
integration, profile changes or upstream publication. Entries are in memory;
hashes identify content and classification, not signed attestations.

From PowerShell:

```powershell
Import-Module "$HOME\Spellbook\Spellbook.psm1"
$command = New-SpellbookEntry -Kind Command -Text 'Get-Command gh'
$command | Copy-SpellbookEntry -As Command -WhatIf
$command | Copy-SpellbookEntry -As Command

$evidence = Get-Command gh | Out-String | New-SpellbookEntry
$evidence | Copy-SpellbookEntry -As Evidence

```

The command is copied literally; pasting and executing are separate manual
actions. Syntax checking is not security approval. Evidence can contain
newlines; paste into a text editor, never a terminal. Clipboard content may
be accessible to other apps or synced by Windows. Do not capture secrets.
An explicit copy replaces the existing clipboard. No clipboard reads occur.

To run the fixture without touching the real clipboard:

```powershell
& "$HOME\Spellbook\Spellbook.Tests.ps1"

```

The fixture models the historical 'copilot' command-not-found friction
without claiming the launcher is resolved. Success validates first-slice
behavior with a mocked clipboard writer, not real interactive clipboard access.
