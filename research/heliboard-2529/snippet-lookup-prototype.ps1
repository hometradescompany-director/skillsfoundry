$ErrorActionPreference = 'Stop'
$MaxWordLength = 48
function New-SnippetIndex($rows) {
  $index = @{}
  foreach ($row in $rows) {
    if ([string]::IsNullOrWhiteSpace($row.Shortcut) -or [string]::IsNullOrEmpty($row.Phrase)) { continue }
    if ($row.Shortcut.Length -gt $MaxWordLength) { continue }
    $key = ($row.Locale + '|' + $row.Shortcut).ToLowerInvariant()
    if (-not $index.ContainsKey($key)) { $index[$key] = [System.Collections.Generic.List[string]]::new() }
    if (-not $index[$key].Contains($row.Phrase)) { $index[$key].Add($row.Phrase) }
  }
  return $index
}
function Resolve-Snippet($index, [string]$shortcut, [string]$locale) {
  $key = ($locale + '|' + $shortcut).ToLowerInvariant()
  if (-not $index.ContainsKey($key)) { return $null }
  if ($index[$key].Count -ne 1) { return $null } # ambiguous -> do not auto-expand
  return $index[$key][0]
}
function Assert-Equal($name, $actual, $expected) {
  if ($actual -cne $expected) { throw "FAIL $name expected=[$expected] actual=[$actual]" }
  Write-Output "PASS $name"
}
$rows = @(
  @{Shortcut='s47'; Phrase=('a'*47); Locale='en-AU'},
  @{Shortcut='s48'; Phrase=('b'*48); Locale='en-AU'},
  @{Shortcut='s49'; Phrase=('c'*49); Locale='en-AU'},
  @{Shortcut='s200'; Phrase=('d'*200); Locale='en-AU'},
  @{Shortcut='suni'; Phrase='Gday 🌏 café'; Locale='en-AU'},
  @{Shortcut='same'; Phrase='first'; Locale='en-AU'},
  @{Shortcut='same'; Phrase='second'; Locale='en-AU'},
  @{Shortcut='same'; Phrase='bonjour'; Locale='fr-FR'},
  @{Shortcut=('x'*49); Phrase='must-not-match'; Locale='en-AU'}
)
$index = New-SnippetIndex $rows
Assert-Equal '47-char phrase' (Resolve-Snippet $index 's47' 'en-AU') ('a'*47)
Assert-Equal '48-char phrase' (Resolve-Snippet $index 's48' 'en-AU') ('b'*48)
Assert-Equal '49-char phrase' (Resolve-Snippet $index 's49' 'en-AU') ('c'*49)
Assert-Equal '200-char phrase' (Resolve-Snippet $index 's200' 'en-AU') ('d'*200)
Assert-Equal 'Unicode phrase' (Resolve-Snippet $index 'suni' 'en-AU') 'Gday 🌏 café'
Assert-Equal 'ambiguous shortcut fails closed' (Resolve-Snippet $index 'same' 'en-AU') $null
Assert-Equal 'locale isolation' (Resolve-Snippet $index 'same' 'fr-FR') 'bonjour'
Assert-Equal 'oversized shortcut rejected' (Resolve-Snippet $index ('x'*49) 'en-AU') $null
Assert-Equal 'ordinary word not expanded' (Resolve-Snippet $index 'hello' 'en-AU') $null
Write-Output 'RESULT: 9/9 independent lookup-model assertions passed; no Android runtime integration claimed.'