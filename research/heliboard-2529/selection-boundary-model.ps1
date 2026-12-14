$ErrorActionPreference='Stop'
function Apply-Selection([string]$text,[int]$start,[int]$end,[string]$replacement,[bool]$explicit,[bool]$unique) {
  if(-not $explicit -or -not $unique) { return @{Text=$text; Cursor=$end; Applied=$false} }
  if($start -lt 0 -or $end -lt $start -or $end -gt $text.Length) { throw 'Invalid selection range' }
  $result=$text.Substring(0,$start)+$replacement+$text.Substring($end)
  return @{Text=$result;Cursor=($start+$replacement.Length);Applied=$true}
}
function Assert-Test([string]$name,[bool]$ok) {if(-not $ok){throw "FAIL $name"};Write-Output "PASS $name"}
$replacement='long '+('x'*195)
$r=Apply-Selection 'hello snip world' 6 10 $replacement $true $true
Assert-Test 'explicit replacement retains suffix' ($r.Text -ceq ('hello '+$replacement+' world'))
Assert-Test 'cursor after inserted snippet' ($r.Cursor -eq (6+$replacement.Length))
$r=Apply-Selection 'hello snip world' 6 10 $replacement $false $true
Assert-Test 'ordinary typing remains unchanged' ($r.Text -ceq 'hello snip world' -and -not $r.Applied)
$r=Apply-Selection 'hello snip world' 6 10 $replacement $true $false
Assert-Test 'ambiguous shortcut fails closed' ($r.Text -ceq 'hello snip world' -and -not $r.Applied)
$r=Apply-Selection 'snip' 0 4 '🌏 café' $true $true
Assert-Test 'Unicode replacement preserves text' ($r.Text -ceq '🌏 café')
Assert-Test 'Unicode cursor follows UTF16 offset' ($r.Cursor -eq '🌏 café'.Length)
$r=Apply-Selection 'abc' 1 1 'XYZ' $true $true
Assert-Test 'empty selection inserts without deleting' ($r.Text -ceq 'aXYZbc' -and $r.Cursor -eq 4)
try { $null=Apply-Selection 'abc' 1 8 'X' $true $true;throw 'did not reject invalid range' }catch {if($_.Exception.Message -eq 'did not reject invalid range'){throw};Write-Output 'PASS invalid range rejected'}
Write-Output 'RESULT: 7/7 selection model assertions passed; Android InputConnection integration untested.'