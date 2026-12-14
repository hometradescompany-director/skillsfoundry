$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$module = Import-Module (Join-Path $PSScriptRoot 'Spellbook.psm1') -Force -PassThru
# Mock only the module's clipboard writer. No actual clipboard read/write.
& $module {
    $script:Captured = @()
    function script:Write-SpellbookClipboard { param([string]$Text) $script:Captured += $Text }
}
$passed = 0
function Check([string]$Name, [scriptblock]$Test) {
    if (-not (& $Test)) { throw "FAIL: $Name" }
    $script:passed++; Write-Output "PASS: $Name"
}
function Refuses([scriptblock]$Test) {
    try { $null = & $Test; return $false } catch { return $true }
}
$e = New-SpellbookEntry -Text 'copilot : CommandNotFoundException'
$c = New-SpellbookEntry -Kind Command -Text 'Get-Command gh'
Check 'Default is evidence, not executable' { $e.Kind -ceq 'Evidence' -and $e.Shell -ceq 'none' }
Check 'Explicit command has PowerShell shell' { $c.Kind -ceq 'Command' -and $c.Shell -ceq 'powershell' }
Check 'Stable receipt digest' { $c.Sha256 -ceq (New-SpellbookEntry -Kind Command -Text $c.Text).Sha256 }
Check 'Same text with different kind differs' { $c.Sha256 -cne (New-SpellbookEntry -Text $c.Text).Sha256 }
Check 'Blank refused' { Refuses { New-SpellbookEntry -Text ' ' } }
Check 'Multiline command refused' { Refuses { New-SpellbookEntry -Kind Command -Text ("Get-Date" + [char]10 + "Get-Location") } }
Check 'Syntax error refused' { Refuses { New-SpellbookEntry -Kind Command -Text 'Get-Item (' } }
Check 'Terminal escape refused' { Refuses { New-SpellbookEntry -Text ("x" + [char]27 + "y") } }
Check 'Oversized entry refused' { Refuses { New-SpellbookEntry -Text ('x' * 65537) } }
Check 'Evidence cannot be copied as command' { Refuses { Copy-SpellbookEntry -Entry $e -As Command } }
$bad = New-SpellbookEntry -Kind Command -Text 'Get-Date'; $bad.Text = 'Get-Location'
Check 'Tampered content refused' { Refuses { Copy-SpellbookEntry -Entry $bad -As Command } }
Check 'Capture and WhatIf do not write clipboard' {
    $null = Copy-SpellbookEntry -Entry $c -As Command -WhatIf -WarningAction SilentlyContinue
    (& $module { $script:Captured.Count }) -eq 0
}
$l = '$(throw "must never execute")'
$literal = New-SpellbookEntry -Kind Command -Text $l
$r = Copy-SpellbookEntry -Entry $literal -As Command -WarningAction SilentlyContinue
Check 'Explicit command copy stays literal; never executed' { $r.Executed -eq $false -and (& $module { $script:Captured[0] }) -ceq $l }
$multi = "line 1" + [char]13 + [char]10 + "line 2"
$entry = $multi | New-SpellbookEntry
$r = $entry | Copy-SpellbookEntry -As Evidence -WarningAction SilentlyContinue
Check 'Multiline evidence preserved exactly' { (& $module { $script:Captured[1] }) -ceq $multi -and $r.Kind -ceq 'Evidence' }
Check 'Exactly two explicit mock writes occurred' { (& $module { $script:Captured.Count }) -eq 2 }
Check 'Copy receipt matches captured digest' { $r.Sha256 -ceq $entry.Sha256 -and $r.ClipboardWrite -ceq 'reported-success' -and -not $r.Executed }
Write-Output "RESULT: $passed/16 passed; native clipboard untouched; no captured text executed."
Remove-Module $module
