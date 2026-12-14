Set-StrictMode -Version Latest

function Get-SpellbookDigest {
    param([string]$Kind, [string]$Shell, [string]$Text)
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try {
        $bytes = [System.Text.Encoding]::UTF8.GetBytes("spellbook-entry/v1`n$Kind`n$Shell`n$Text")
        return ([BitConverter]::ToString($sha.ComputeHash($bytes))).Replace('-', '').ToLowerInvariant()
    } finally { $sha.Dispose() }
}

function New-SpellbookEntry {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory, ValueFromPipeline)][AllowEmptyString()][string]$Text,
        [ValidateSet('Evidence','Command')][string]$Kind = 'Evidence'
    )
    process {
        if ([string]::IsNullOrWhiteSpace($Text)) { throw 'Blank text is not a usable entry.' }
        if ($Text.Length -gt 65536) { throw 'Entry exceeds the 65536-character limit.' }
        if ($Text -match '[\x00-\x08\x0B\x0C\x0E-\x1F\x7F-\x9F]') { throw 'Unsafe terminal control characters are not accepted.' }
        $shell = 'none'
        if ($Kind -eq 'Command') {
            if ($Text -match '[\r\n\t]') { throw 'Command entries must be one line without tabs.' }
            $tokens = $null; $errors = $null
            $null = [System.Management.Automation.Language.Parser]::ParseInput($Text, [ref]$tokens, [ref]$errors)
            if ($errors.Count -ne 0) { throw 'Invalid PowerShell syntax; capture it as evidence instead.' }
            $shell = 'powershell'
        }
        [pscustomobject][ordered]@{
            Contract = 'spellbook-entry/v1'; Kind = $Kind; Shell = $shell
            Text = $Text; Sha256 = Get-SpellbookDigest $Kind $shell $Text
        }
    }
}

function Write-SpellbookClipboard {
    param([string]$Text)
    Set-Clipboard -Value $Text -ErrorAction Stop
}

function Copy-SpellbookEntry {
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact='Medium')]
    param(
        [Parameter(Mandatory, ValueFromPipeline)]$Entry,
        [Parameter(Mandatory)][ValidateSet('Evidence','Command')][string]$As
    )
    process {
        if ($Entry.Contract -cne 'spellbook-entry/v1' -or $Entry.Kind -cne $As) { throw 'Contract or explicit copy kind mismatch.' }
        $validated = New-SpellbookEntry -Text $Entry.Text -Kind $Entry.Kind
        if ($Entry.Shell -cne $validated.Shell -or $Entry.Sha256 -cne $validated.Sha256) { throw 'Entry integrity check failed.' }
        if ($As -eq 'Evidence') { Write-Warning 'Evidence may contain multiple lines. Do not paste it into a live terminal.' }
        else { Write-Warning 'Syntax checked only, not safety checked. Inspect before executing.' }
        if ($PSCmdlet.ShouldProcess("Windows clipboard ($As, $($validated.Sha256))", 'Replace clipboard with captured text')) {
            Write-SpellbookClipboard -Text $validated.Text
            [pscustomobject][ordered]@{
                Contract = 'spellbook-copy/v1'; Kind = $As; Sha256 = $validated.Sha256
                ClipboardWrite = 'reported-success'; Executed = $false
            }
        }
    }
}
Export-ModuleMember -Function New-SpellbookEntry, Copy-SpellbookEntry
