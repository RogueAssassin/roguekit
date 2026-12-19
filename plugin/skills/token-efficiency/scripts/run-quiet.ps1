<#
.SYNOPSIS
  Run a build or test command and show only what matters: errors, a warning count and the summary.
.DESCRIPTION
  Needs only Windows PowerShell 5.1 or newer. No network, no installs. The complete output is saved
  to a log file (in the temp folder) so nothing is lost; the exit code of the command is passed through.
  Options go BEFORE the command:
    -Max <n>       most error lines to show (default 40)
    -Tail <n>      lines shown when a command fails and no error line is recognised (default 30)
    -Log <file>    where to save the full output
    -From <file>   trim an existing log instead of running a command
  The log holds everything the command printed, so treat it like the console output itself.
.EXAMPLE
  powershell -NoProfile -File run-quiet.ps1 dotnet test --nologo
  powershell -NoProfile -File run-quiet.ps1 -Max 15 mvn -q test
  powershell -NoProfile -File run-quiet.ps1 -From .\build.log
#>
# No param block on purpose: everything after our own options belongs to the command, including -x flags.
$ErrorActionPreference = 'Stop'
function Write-Err([string]$m) { try { [Console]::Error.WriteLine($m) } catch { Write-Error -Message $m -ErrorAction Continue } }

$opt = @{ Max = 40; Tail = 30; Log = ''; From = '' }
$rest = @($args)
while ($rest.Count -ge 2 -and ([string]$rest[0]) -match '^-(Max|Tail|Log|From)$') {
    $name = $Matches[1]
    $opt[$name] = $rest[1]
    $rest = @($rest | Select-Object -Skip 2)
}

$code = 0
if ($opt.From) {
    if (!(Test-Path -LiteralPath $opt.From)) { Write-Err "Log not found: $($opt.From)"; exit 1 }
    $all = @(Get-Content -LiteralPath $opt.From -Encoding UTF8)
    $logPath = $opt.From
}
else {
    if ($rest.Count -eq 0) { Write-Err 'Usage: run-quiet.ps1 [-Max n] [-Tail n] [-Log file] <command> [arguments...]'; exit 2 }
    $exe = [string]$rest[0]
    $cmdArgs = @($rest | Select-Object -Skip 1)
    if (!(Get-Command $exe -ErrorAction SilentlyContinue)) { Write-Err "Command not found: $exe"; exit 127 }
    $ErrorActionPreference = 'Continue'   # a native tool writing to stderr is not a failure
    $global:LASTEXITCODE = 0
    $all = @(& $exe @cmdArgs 2>&1 | ForEach-Object { "$_" })
    $ok = $?
    $code = $LASTEXITCODE
    if (!$ok -and $code -eq 0) { $code = 1 }
    $ErrorActionPreference = 'Stop'
    $logPath = $opt.Log
    if (!$logPath) {
        $dir = Join-Path $env:TEMP 'roguekit-logs'
        if (!(Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir | Out-Null }
        # keep the newest 20 of our own logs
        @(Get-ChildItem -LiteralPath $dir -Filter 'rq-*.log' | Sort-Object LastWriteTime -Descending | Select-Object -Skip 19) |
            Remove-Item -Force -ErrorAction SilentlyContinue
        $logPath = Join-Path $dir ("rq-{0}-{1}.log" -f (Get-Date -Format 'yyyyMMdd-HHmmss'), $PID)
    }
    Set-Content -LiteralPath $logPath -Value $all -Encoding UTF8
}

$ansi = [string][char]27 + '\[[0-9;?]*[A-Za-z]'
$lines = @($all | ForEach-Object { $_ -replace $ansi, '' })
function Cut([string]$s) { if ($s.Length -gt 300) { return $s.Substring(0, 300) + '...' }; return $s }

$head = if ($opt.From) { "$($lines.Count) lines" } else { "exit $code | $($lines.Count) lines" }

# Short output is cheaper to show than to describe.
if ($lines.Count -le 40) {
    Write-Host "$head | full log: $logPath"
    foreach ($l in $lines) { Write-Host (Cut $l) }
    exit $code
}

# "0 errors" / "Failed: 0" are good news, so remove them before looking for trouble.
$zero = '(?i)\b0 (errors?|failed|failures?|warnings?)(\(s\))?|\b(errors?|failed|failures?|skipped):\s*0\b'
$errorWord = '(?i)\berrors?\b|\bfail(ed|ure|s)?\b|\bfatal\b|\bpanic(ked)?\b|Traceback \(most recent|npm ERR!|\[ERROR\]|^E\s{2,}|\bassert(ion)?\b'
$errorType = '\w(Error|Exception)\b'
$summaryRe = '(?i)\b\d+ (passed|failed|skipped|errors?|warnings?|tests?)\b|Tests run:|Total tests|Build succeeded|Build FAILED|BUILD (SUCCESS|FAILURE|FAILED)|Passed!|Failed!|^Result:|^Ran \d+ tests?|^OK\b|^FAILED \(|Time Elapsed|test result:'

$errors = @(); $seen = @{}; $repeat = 0; $more = 0; $summary = @(); $warnings = @{}; $follow = 0
foreach ($l in $lines) {
    if ($l -match $summaryRe) { $summary += $l }
    $t = $l -replace $zero, ''
    if ($t -match $errorWord -or $t -cmatch $errorType) {
        if ($seen[$l.Trim()]) { $repeat++; $follow = 0; continue }
        $seen[$l.Trim()] = $true
        if ($errors.Count -lt [int]$opt.Max) { $errors += (Cut $l); $follow = 3 } else { $more++; $follow = 0 }
    }
    elseif ($t -match '(?i)\bwarn(ing)?\b') { $warnings[$l.Trim()] = $true; $follow = 0 }
    elseif ($follow -gt 0 -and $l -match '^\s+\S') {
        # indented detail straight after an error: stack frame, expected/actual, source line
        if ($errors.Count -lt [int]$opt.Max) { $errors += (Cut $l) }
        $follow--
    }
    else { $follow = 0 }
}

Write-Host "$head | full log: $logPath"
if ($errors.Count) {
    Write-Host ''
    Write-Host 'Errors and failures:'
    foreach ($e in $errors) { Write-Host "  $e" }
    if ($more) { Write-Host "  ... $more more distinct lines (see the log)" }
    if ($repeat) { Write-Host "  ($repeat repeated lines left out)" }
}
elseif ($code -ne 0) {
    Write-Host ''
    Write-Host "No error line recognised. Last $($opt.Tail) lines:"
    foreach ($l in ($lines | Select-Object -Last ([int]$opt.Tail))) { Write-Host "  $(Cut $l)" }
}
if ($warnings.Count) {
    Write-Host ''
    Write-Host "Warnings: $($warnings.Count) distinct. First 3:"
    foreach ($w in (@($warnings.Keys) | Sort-Object | Select-Object -First 3)) { Write-Host "  $(Cut $w)" }
}
if ($summary.Count) {
    Write-Host ''
    Write-Host 'Summary:'
    foreach ($s in ($summary | Select-Object -Last 8)) { Write-Host "  $(Cut $s.Trim())" }
}
exit $code
