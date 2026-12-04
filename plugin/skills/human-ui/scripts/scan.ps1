<#
.SYNOPSIS
  Scan UI source files for generic-template patterns that make an interface look interchangeable.
.DESCRIPTION
  Needs only Windows PowerShell 5.1 or newer. Read-only: no network, no installs, nothing written.
  Heuristic and advisory. A flag is a prompt to decide, not a verdict; a clean scan does not mean good design.
  It does not detect who wrote the code.
  Files: .css .scss .less .html .htm .vue .svelte .jsx .tsx .php .cshtml .razor .astro
.EXAMPLE
  scan.ps1 -Path E:\site\src
  scan.ps1 -Path .\styles.css -Top 8
  scan.ps1 -Path .\src -Strict -MaxWeight 12     # exit code 1 when the weighted total is above 12
#>
param(
    [string]$Path = '.',
    [int]$Top = 5,
    [int]$MaxFileKB = 512,
    [switch]$Strict,
    [int]$MaxWeight = 10
)
$ErrorActionPreference = 'Stop'
function Write-Err([string]$m) { try { [Console]::Error.WriteLine($m) } catch { Write-Error -Message $m -ErrorAction Continue } }
if (!(Test-Path -LiteralPath $Path)) { Write-Err "Path not found: $Path"; exit 1 }

$Exts = '.css', '.scss', '.less', '.html', '.htm', '.vue', '.svelte', '.jsx', '.tsx', '.php', '.cshtml', '.razor', '.astro'
$SkipDirs = 'node_modules', '.git', 'bin', 'obj', 'dist', 'build', 'target', 'vendor', 'packages', '.next', 'coverage', '.roguekit', 'wwwroot'
$MarkupExts = '.html', '.htm', '.vue', '.svelte', '.jsx', '.tsx', '.php', '.cshtml', '.razor', '.astro'

function Get-Files([string]$p) {
    $item = Get-Item -LiteralPath $p
    if (!$item.PSIsContainer) { if ($Exts -contains $item.Extension.ToLowerInvariant()) { $item }; return }
    $pending = @($item.FullName)
    while ($pending.Count -gt 0) {
        $d = $pending[0]; $pending = @($pending | Select-Object -Skip 1)
        foreach ($i in (Get-ChildItem -LiteralPath $d -Force -ErrorAction SilentlyContinue)) {
            if ($i.PSIsContainer) { if ($SkipDirs -notcontains $i.Name) { $pending += $i.FullName } }
            elseif ($Exts -contains $i.Extension.ToLowerInvariant() -and $i.Name -notmatch '\.min\.' -and $i.Length -le ($MaxFileKB * 1024)) { $i }
        }
    }
}

# ---- colour helpers (no static .NET calls, so they also work in Constrained Language Mode) ----
function Hex-Val([string]$c) { return '0123456789abcdef'.IndexOf($c.ToLowerInvariant()) }
function Get-HueSat([string]$hex) {
    $h = $hex.TrimStart('#')
    if ($h.Length -eq 3) { $h = $h.Substring(0, 1) * 2 + $h.Substring(1, 1) * 2 + $h.Substring(2, 1) * 2 }
    if ($h.Length -ne 6) { return $null }
    $v = @()
    foreach ($k in 0, 2, 4) { $a = Hex-Val $h.Substring($k, 1); $b = Hex-Val $h.Substring($k + 1, 1); if ($a -lt 0 -or $b -lt 0) { return $null }; $v += (($a * 16 + $b) / 255.0) }
    $r = $v[0]; $g = $v[1]; $b2 = $v[2]
    $mx = $r; if ($g -gt $mx) { $mx = $g }; if ($b2 -gt $mx) { $mx = $b2 }
    $mn = $r; if ($g -lt $mn) { $mn = $g }; if ($b2 -lt $mn) { $mn = $b2 }
    $d = $mx - $mn
    if ($d -lt 0.0001) { return @{ h = 0; s = 0 } }
    if ($mx -eq $r) { $hue = 60 * ((($g - $b2) / $d) % 6) } elseif ($mx -eq $g) { $hue = 60 * ((($b2 - $r) / $d) + 2) } else { $hue = 60 * ((($r - $g) / $d) + 4) }
    if ($hue -lt 0) { $hue += 360 }
    $l = ($mx + $mn) / 2
    $t = 2 * $l - 1; if ($t -lt 0) { $t = -$t }
    $den = 1 - $t
    $sat = 0; if ($den -gt 0.0001) { $sat = $d / $den }
    return @{ h = $hue; s = $sat }
}

# ---- findings ----
$script:Found = @{}      # rule -> list of strings
$script:Wt = @{}      # rule -> weight each
$script:Cnt = @{}      # rule -> count
function Flag([string]$rule, [int]$weight, [string]$where, [string]$text) {
    if (!$script:Found.ContainsKey($rule)) { $script:Found[$rule] = @(); $script:Wt[$rule] = $weight; $script:Cnt[$rule] = 0 }
    $script:Cnt[$rule]++
    if ($script:Found[$rule].Count -lt $Top) { $t = $text.Trim(); if ($t.Length -gt 90) { $t = $t.Substring(0, 90) + '...' }; $script:Found[$rule] += ($where + '  ' + $t) }
}

$Labels = @{
    'gradient-purple' = 'Purple, indigo or pink gradient or default-palette classes'
    'glass'           = 'Glass blur (backdrop-filter / backdrop-blur)'
    'radius'          = 'Very large corner radius (24px+ or rounded-3xl)'
    'shadow'          = 'Large soft shadow (blur 40px+)'
    'emoji-icon'      = 'Emoji used as icons or decoration in markup'
    'hover-scale'     = 'Hover scale / lift on components'
    'transition-all'  = 'transition: all'
    'animation'       = 'Bounce / pulse / ping / float animation'
    'copy'            = 'Cliche marketing wording'
    'placeholder'     = 'Placeholder people, companies or lorem ipsum'
    'center-heavy'    = 'Heavy use of centred text'
    'em-dash'         = 'Many em dashes in page text'
}
$Advice = @{
    'gradient-purple' = 'Use the brand colour; flat or tonal surfaces; a gradient only if it means something.'
    'glass'           = 'Prefer solid surfaces; blur at most one overlay for legibility.'
    'radius'          = 'Pick a small radius scale (for example 4/8/12) and keep to it.'
    'shadow'          = 'Group with borders and spacing; one or two shadow levels for real elevation.'
    'emoji-icon'      = 'Use one icon set, real screenshots or illustration, or nothing.'
    'hover-scale'     = 'Use colour, a 1-2px shift or a focus ring; avoid scaling everything.'
    'transition-all'  = 'Transition only the properties that change.'
    'animation'       = 'Motion only to explain a change; remove decorative loops.'
    'copy'            = 'Say what it does, plainly, in the product voice, with specifics.'
    'placeholder'     = 'Use real content or clearly marked placeholders; never invent people or logos.'
    'center-heavy'    = 'Left-align reading text; centre only short, deliberate items.'
    'em-dash'         = 'Vary punctuation; shorter sentences read more naturally.'
}

$copyRe = '(?i)unlock the power|\bseamless(ly)?\b|elevate your|supercharge|revolutioni[sz]e|next[- ]level|cutting[- ]edge|game[- ]chang|\beffortless(ly)?\b|\bempower(s|ing)?\b|harness the power|in today.s (fast-paced|digital)|one-stop|all-in-one platform|\bdelve\b|\btapestry\b|\bholistic\b|take your .{1,30} to the next level|welcome to (our|the) '
$placeholderRe = '(?i)lorem ipsum|\bjohn doe\b|\bjane (doe|smith)\b|\bacme (inc|corp)\b|\bfoo bar\b|your (company|name) here'
$emojiRe = '[\u2600-\u2712\u2719-\u27BF]|\uD83C[\uDC00-\uDFFF]|\uD83D[\uDC00-\uDFFF]|\uD83E[\uDC00-\uDFFF]'
$twPaletteRe = '\b(from|via|to|bg|text|border|ring)-(indigo|violet|purple|fuchsia)-\d{2,3}\b'

$files = @(Get-Files $Path)
if ($files.Count -eq 0) { Write-Host "No UI files found under $Path"; exit 0 }
$colors = @{}; $fontSizes = @{}; $radii = @{}; $families = @{}; $famCount = 0

foreach ($f in $files) {
    $ext = $f.Extension.ToLowerInvariant()
    $isMarkup = $MarkupExts -contains $ext
    $lines = @(Get-Content -LiteralPath $f.FullName -Encoding UTF8 -ErrorAction SilentlyContinue)
    $name = $f.Name
    $n = 0; $centerCount = 0; $dashCount = 0
    foreach ($line in $lines) {
        $n++
        $where = "${name}:$n"
        if ($line.Length -gt 600) { continue }

        # colours, scale values
        foreach ($m in @($line | Select-String -Pattern '#[0-9a-fA-F]{6}\b|#[0-9a-fA-F]{3}\b' -AllMatches | ForEach-Object { $_.Matches })) {
            $c = $m.Value.ToLowerInvariant(); if ($c.Length -eq 4) { $c = '#' + $c.Substring(1, 1) * 2 + $c.Substring(2, 1) * 2 + $c.Substring(3, 1) * 2 }; $colors[$c] = 1
        }
        if ($line -match 'font-size\s*:\s*([\d.]+(px|rem|em))') { $fontSizes[$Matches[1]] = 1 }
        if ($line -match 'border-radius\s*:\s*([\d.]+(px|rem|%))') { $radii[$Matches[1]] = 1 }
        if ($line -match 'font-family\s*:\s*([^;,}]+)') { $famCount++; $families[($Matches[1].Trim(" '`"").ToLowerInvariant())] = 1 }

        # gradients: look at this line and the next four for colour values
        if ($line -match 'gradient\(' -or $line -match '\b(from|via|to)-(indigo|violet|purple|fuchsia|pink)-\d{2,3}\b') {
            $win = ($lines | Select-Object -Skip ($n - 1) -First 5) -join ' '
            $hit = $false
            if ($win -match '(?i)\b(violet|purple|indigo|fuchsia|magenta)\b' -or $win -match $twPaletteRe) { $hit = $true }
            else {
                foreach ($m in @($win | Select-String -Pattern '#[0-9a-fA-F]{6}\b|#[0-9a-fA-F]{3}\b' -AllMatches | ForEach-Object { $_.Matches })) {
                    $hs = Get-HueSat $m.Value
                    if ($hs -and $hs.s -ge 0.3 -and $hs.h -ge 245 -and $hs.h -le 335) { $hit = $true; break }
                }
            }
            if ($hit) { Flag 'gradient-purple' 2 $where $line }
        }
        elseif ($line -match $twPaletteRe) { Flag 'gradient-purple' 1 $where $line }

        if ($line -match 'backdrop-filter\s*:\s*blur|backdrop-blur') { Flag 'glass' 1 $where $line }
        if ($line -match 'border-radius\s*:\s*(\d+)px' -and [int]$Matches[1] -ge 24 -and [int]$Matches[1] -lt 999) { Flag 'radius' 1 $where $line }
        elseif ($line -match '\brounded-(3xl|\[(2[4-9]|[3-9]\d)px\])') { Flag 'radius' 1 $where $line }
        if ($line -match 'box-shadow\s*:[^;]*?-?\d+(?:px)?\s+-?\d+(?:px)?\s+(\d+)px' -and [int]$Matches[1] -ge 40) { Flag 'shadow' 1 $where $line }
        if ($line -match '\bshadow-(2xl|\[[^\]]*\d{2,}px)') { Flag 'shadow' 1 $where $line }
        if ($isMarkup -and $line -match $emojiRe -and $line -match '<(button|h[1-6]|li|a|div|span|p|i)\b') { Flag 'emoji-icon' 1 $where $line }
        if ($line -match 'hover:scale-1\d\d') { Flag 'hover-scale' 1 $where $line }
        elseif ($line -match 'scale\(1\.(0[3-9]|[1-9])') {
            $start = $n - 5; if ($start -lt 0) { $start = 0 }
            $prev = ($lines | Select-Object -Skip $start -First 5) -join ' '
            if ($prev -match ':hover') { Flag 'hover-scale' 1 $where $line }
        }
        if ($line -match 'transition\s*:\s*all\b|\btransition-all\b') { Flag 'transition-all' 1 $where $line }
        if ($line -match '\banimate-(bounce|pulse|ping)\b|@keyframes\s+(float|pulse|bounce|glow|shimmer|wiggle)\b|animation(-name)?\s*:[^;]*\b(pulse|bounce|ping|float|glow|shimmer|wiggle)\b') { Flag 'animation' 1 $where $line }
        if ($isMarkup -or $ext -eq '.css') {
            if ($line -match $copyRe -and $line -notmatch '^\s*(//|/\*|\*)') { Flag 'copy' 2 $where $line }
            if ($line -match $placeholderRe) { Flag 'placeholder' 2 $where $line }
        }
        if ($line -match 'text-align\s*:\s*center|\btext-center\b') { $centerCount++ }
        if ($isMarkup -and $line -match '>[^<]*\u2014[^<]*<?') { $dashCount += @($line.ToCharArray() | Where-Object { $_ -eq [char]0x2014 }).Count }
    }
    if ($centerCount -gt 12) { Flag 'center-heavy' 1 $name "$centerCount centred-text declarations in this file" }
    if ($dashCount -gt 8) { Flag 'em-dash' 1 $name "$dashCount em dashes in page text" }
}

# ---- project-level checks ----
$extra = @()
if ($colors.Count -gt 24) { $extra += "Palette sprawl: $($colors.Count) distinct hex colours. Define a palette of tokens (neutral ramp, one accent, status colours)." }
if ($fontSizes.Count -gt 12) { $extra += "Type scale drift: $($fontSizes.Count) distinct font-size values. Use one scale." }
if ($radii.Count -gt 6) { $extra += "Radius drift: $($radii.Count) distinct border-radius values. Use two or three." }
$stock = 'inter', 'system-ui', '-apple-system', 'segoe ui', 'roboto', 'arial', 'helvetica', 'helvetica neue', 'sans-serif', 'ui-sans-serif', 'blinkmacsystemfont', 'var(--font-sans)'
if ($famCount -gt 0) {
    $custom = @($families.Keys | Where-Object { $stock -notcontains $_ -and $_ -notmatch '^var\(' -and $_ -notmatch 'mono|serif' })
    if ($custom.Count -eq 0) { $extra += 'Only stock font stacks (Inter, system, Roboto, Arial). Consider a deliberate family or pairing that suits the brand.' }
}

# ---- report ----
$total = 0
foreach ($r in $script:Cnt.Keys) { $total += ($script:Cnt[$r] * $script:Wt[$r]) }
$total += $extra.Count * 2
Write-Host "UI scan: $($files.Count) file(s) under $Path"
if ($script:Cnt.Count -eq 0 -and $extra.Count -eq 0) { Write-Host 'No generic-template patterns found. (Advisory only: this does not prove the design is good.)'; exit 0 }
foreach ($r in ($script:Cnt.Keys | Sort-Object { - ($script:Cnt[$_] * $script:Wt[$_]) })) {
    Write-Host ''
    Write-Host ("[{0}] {1}: {2}" -f $r, $Labels[$r], $script:Cnt[$r])
    foreach ($e in $script:Found[$r]) { Write-Host "    $e" }
    if ($script:Cnt[$r] -gt $script:Found[$r].Count) { Write-Host "    ... $($script:Cnt[$r] - $script:Found[$r].Count) more" }
    Write-Host "    Instead: $($Advice[$r])"
}
foreach ($e in $extra) { Write-Host ''; Write-Host "[project] $e" }
$band = 'minor'; if ($total -gt 5) { $band = 'notable' }; if ($total -gt 15) { $band = 'heavy' }
Write-Host ''
Write-Host "Weighted total: $total ($band). Advisory: decide for each flag, keep what is intentional and say why."
if ($Strict -and $total -gt $MaxWeight) { exit 1 }
