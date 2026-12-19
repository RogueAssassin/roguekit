<#
.SYNOPSIS
  Scan UI source files for generic-template patterns that make an interface look interchangeable.
.DESCRIPTION
  Needs only Windows PowerShell 5.1 or newer. No network, no installs. Read-only unless -SaveBaseline is given.
  Heuristic and advisory. A flag is a prompt to decide, not a verdict; a clean scan does not mean good design.
  It does not detect who wrote the code, and it reads source text only (it does not render the page).
  Files: .css .scss .less .html .htm .vue .svelte .jsx .tsx .js .ts .mjs .php .cshtml .razor .astro

  Keep an intentional choice, with a reason:
    comment on the line, or the line above:  human-ui-ignore: radius,shadow -- brand cards
    comment anywhere in a file:              human-ui-ignore-file: animation -- live status
    file .human-ui-ignore in the scanned folder, one "rule [path wildcard]" per line:
        hover-scale
        radius css\marketing*
.EXAMPLE
  scan.ps1 -Path E:\site\src
  scan.ps1 -Path .\src -Tokens                             # summarise the existing design values
  scan.ps1 -Path .\src -SaveBaseline .\ui-baseline.txt     # accept what is there today
  scan.ps1 -Path .\src -Baseline .\ui-baseline.txt         # report only what is new
  scan.ps1 -Path .\src -Strict -MaxWeight 12               # exit code 1 when the weighted total is above 12
#>
param(
    [string]$Path = '.',
    [int]$Top = 5,
    [int]$MaxFileKB = 512,
    [switch]$Strict,
    [int]$MaxWeight = 10,
    [switch]$Tokens,
    [string]$Baseline,
    [string]$SaveBaseline
)
$ErrorActionPreference = 'Stop'
function Write-Err([string]$m) { try { [Console]::Error.WriteLine($m) } catch { Write-Error -Message $m -ErrorAction Continue } }
if (!(Test-Path -LiteralPath $Path)) { Write-Err "Path not found: $Path"; exit 1 }
if ($Baseline -and !(Test-Path -LiteralPath $Baseline)) { Write-Err "Baseline not found: $Baseline"; exit 1 }

$MarkupExts = '.html', '.htm', '.vue', '.svelte', '.jsx', '.tsx', '.php', '.cshtml', '.razor', '.astro'
$ScriptExts = '.js', '.ts', '.mjs'
$Exts = @('.css', '.scss', '.less') + $MarkupExts + $ScriptExts
$SkipDirs = 'node_modules', '.git', 'bin', 'obj', 'dist', 'build', 'target', 'vendor', 'packages', '.next', 'coverage', '.roguekit'

function Test-Wanted($i) {
    return ($Exts -contains $i.Extension.ToLowerInvariant() -and $i.Name -notmatch '\.(min|test|spec|config)\.' -and $i.Name -notmatch '\.d\.ts$' -and $i.Length -le ($MaxFileKB * 1024))
}
function Get-Files([string]$p) {
    $item = Get-Item -LiteralPath $p
    if (!$item.PSIsContainer) { if (Test-Wanted $item) { $item }; return }
    $pending = @($item.FullName)
    while ($pending.Count -gt 0) {
        $d = $pending[0]; $pending = @($pending | Select-Object -Skip 1)
        foreach ($i in (Get-ChildItem -LiteralPath $d -Force -ErrorAction SilentlyContinue)) {
            if ($i.PSIsContainer) {
                $vendorLib = $i.Name -eq 'lib' -and $i.FullName -match '[\\/]wwwroot[\\/]lib$'
                if ($SkipDirs -notcontains $i.Name -and !$vendorLib) { $pending += $i.FullName }
            }
            elseif (Test-Wanted $i) { $i }
        }
    }
}

# ---- colour helpers (no static .NET calls, so they also work in Constrained Language Mode) ----
function Hex-Val([string]$c) { return '0123456789abcdef'.IndexOf($c.ToLowerInvariant()) }
function Get-Hsl([string]$hex) {
    $h = $hex.TrimStart('#')
    if ($h.Length -eq 3) { $h = $h.Substring(0, 1) * 2 + $h.Substring(1, 1) * 2 + $h.Substring(2, 1) * 2 }
    if ($h.Length -ne 6) { return $null }
    $v = @()
    foreach ($k in 0, 2, 4) { $a = Hex-Val $h.Substring($k, 1); $b = Hex-Val $h.Substring($k + 1, 1); if ($a -lt 0 -or $b -lt 0) { return $null }; $v += (($a * 16 + $b) / 255.0) }
    $r = $v[0]; $g = $v[1]; $b2 = $v[2]
    $mx = $r; if ($g -gt $mx) { $mx = $g }; if ($b2 -gt $mx) { $mx = $b2 }
    $mn = $r; if ($g -lt $mn) { $mn = $g }; if ($b2 -lt $mn) { $mn = $b2 }
    $d = $mx - $mn
    $l = ($mx + $mn) / 2
    $o = @{ h = 0; s = 0; l = $l; r = $r; g = $g; b = $b2; max = $mx }
    if ($d -lt 0.0001) { return $o }
    if ($mx -eq $r) { $hue = 60 * ((($g - $b2) / $d) % 6) } elseif ($mx -eq $g) { $hue = 60 * ((($b2 - $r) / $d) + 2) } else { $hue = 60 * ((($r - $g) / $d) + 4) }
    if ($hue -lt 0) { $hue += 360 }
    $t = 2 * $l - 1; if ($t -lt 0) { $t = -$t }
    $den = 1 - $t
    if ($den -gt 0.0001) { $o.s = $d / $den }
    $o.h = $hue
    return $o
}

# ---- rules ----
$Labels = @{
    'gradient-purple'  = 'Purple, indigo or pink gradient or default-palette classes'
    'gradient-text'    = 'Gradient-filled text'
    'glass'            = 'Glass blur (backdrop-filter / backdrop-blur)'
    'radius'           = 'Very large corner radius (24px+ or rounded-3xl)'
    'shadow'           = 'Large soft shadow (blur 40px+)'
    'emoji-icon'       = 'Emoji used as icons or decoration in markup'
    'hover-scale'      = 'Hover scale / lift on components'
    'transition-all'   = 'transition: all'
    'animation'        = 'Bounce / pulse / ping / float animation'
    'fade-up'          = 'Scroll or entrance fade-up effect'
    'eyebrow'          = 'Tracked-out capitals label (eyebrow)'
    'accent-word'      = 'One word of a headline picked out in another style'
    'dot-meta'         = 'Details strung together with middle dots'
    'arrow-cta'        = 'Arrow appended to link or button text'
    'numbered-markers' = 'Decorative 01 / 02 / 03 markers'
    'focus-removed'    = 'Focus outline removed with no visible replacement'
    'copy'             = 'Cliche marketing wording'
    'generic-error'    = 'Vague error message'
    'placeholder'      = 'Placeholder people, companies or lorem ipsum'
    'center-heavy'     = 'Heavy use of centred text'
    'em-dash'          = 'Many em dashes in page text'
    'palette-sprawl'   = 'Palette sprawl'
    'type-drift'       = 'Type scale drift'
    'radius-drift'     = 'Radius drift'
    'stock-fonts'      = 'Only stock fonts'
    'reduced-motion'   = 'Animation with no reduced-motion handling'
    'default-look'     = 'A common default colour scheme'
}
$Advice = @{
    'gradient-purple'  = 'Use the brand colour; flat or tonal surfaces; a gradient only if it means something.'
    'gradient-text'    = 'Solid text colour; get emphasis from size, weight and placement.'
    'glass'            = 'Prefer solid surfaces; blur at most one overlay for legibility.'
    'radius'           = 'Pick a small radius scale (for example 4/8/12) and keep to it.'
    'shadow'           = 'Group with borders and spacing; one or two shadow levels for real elevation.'
    'emoji-icon'       = 'Use one icon set, real screenshots or illustration, or nothing.'
    'hover-scale'      = 'Use colour, a 1-2px shift or a focus ring; avoid scaling everything.'
    'transition-all'   = 'Transition only the properties that change.'
    'animation'        = 'Motion only to explain a change; remove decorative loops.'
    'fade-up'          = 'Show content at once; keep motion for responses to a user action.'
    'eyebrow'          = 'Drop the label unless it adds information; otherwise set it in sentence case.'
    'accent-word'      = 'Let the whole headline carry the message in one style.'
    'dot-meta'         = 'Lay details out as columns, a list or a sentence that says how they relate.'
    'arrow-cta'        = 'Let the verb say what happens; an arrow only for real forward navigation.'
    'numbered-markers' = 'Number only real sequences.'
    'focus-removed'    = 'Add a :focus-visible style; keyboard users need to see where they are.'
    'copy'             = 'Say what it does, plainly, in the product voice, with specifics.'
    'generic-error'    = 'Say what failed and what to do next.'
    'placeholder'      = 'Use real content or clearly marked placeholders; never invent people or logos.'
    'center-heavy'     = 'Left-align reading text; centre only short, deliberate items.'
    'em-dash'          = 'Vary punctuation; shorter sentences read more naturally.'
}

$copyRe = '(?i)unlock the power|\bseamless(ly)?\b|elevate your|supercharge|revolutioni[sz]e|next[- ]level|cutting[- ]edge|game[- ]chang|\beffortless(ly)?\b|\bempower(s|ing)?\b|harness the power|in today.s (fast-paced|digital)|one-stop|all-in-one platform|\bdelve\b|\btapestry\b|\bholistic\b|take your .{1,30} to the next level|welcome to (our|the) |trusted by [\d,]+\+'
$placeholderRe = '(?i)lorem ipsum|\bjohn doe\b|\bjane (doe|smith)\b|\bacme (inc|corp)\b|\bfoo bar\b|your (company|name) here'
$emojiRe = '[\u2600-\u2712\u2719-\u27BF]|\uD83C[\uDC00-\uDFFF]|\uD83D[\uDC00-\uDFFF]|\uD83E[\uDC00-\uDFFF]'
$twPaletteRe = '\b(from|via|to|bg|text|border|ring)-(indigo|violet|purple|fuchsia)-\d{2,3}\b'
$hexRe = '#[0-9a-fA-F]{6}\b|#[0-9a-fA-F]{3}\b'
$sep = '(\u00B7|&middot;|&bull;|\u2022)'

# ---- ignore rules and baseline ----
$rootItem = Get-Item -LiteralPath $Path
$root = $rootItem.FullName; if (!$rootItem.PSIsContainer) { $root = $rootItem.DirectoryName }
$root = $root.TrimEnd('\', '/')
$ignoreList = @()
$ignoreFile = Join-Path $root '.human-ui-ignore'
if (Test-Path -LiteralPath $ignoreFile) {
    foreach ($entry in (Get-Content -LiteralPath $ignoreFile -Encoding UTF8)) {
        $e = $entry.Trim()
        if (!$e -or $e.StartsWith('#')) { continue }
        $parts = @($e -split '\s+', 2)
        $glob = '*'; if ($parts.Count -gt 1) { $glob = $parts[1].Replace('/', '\') }
        $ignoreList += @{ rule = $parts[0]; glob = $glob }
    }
}
$known = @{}
if ($Baseline) { foreach ($k in (Get-Content -LiteralPath $Baseline -Encoding UTF8)) { if ($k) { $known[$k] = 1 + [int]$known[$k] } } }

# ---- findings ----
$script:Found = @{}      # rule -> list of strings
$script:Wt = @{}         # rule -> weight each
$script:Cnt = @{}        # rule -> count
$script:Keys = @()       # every finding, for -SaveBaseline
$script:Ignored = 0
$script:InBase = 0
$script:Extra = @()      # project-level messages
$script:Rel = ''
$script:FileOff = @{}
$script:LineOff = @{}

function Test-Off([string]$rule, [string]$rel) {
    foreach ($i in $ignoreList) { if (($i.rule -eq $rule -or $i.rule -eq 'all') -and ($i.glob -eq '*' -or $rel -like $i.glob)) { return $true } }
    return $false
}
function Flag([string]$rule, [int]$weight, [int]$line, [string]$text) {
    if ($script:FileOff[$rule] -or $script:FileOff['all'] -or $script:LineOff["${line}:$rule"] -or $script:LineOff["${line}:all"] -or (Test-Off $rule $script:Rel)) { $script:Ignored++; return }
    $t = $text.Trim()
    $key = "$rule|$($script:Rel)|$t"
    $script:Keys += $key
    if ($known[$key] -gt 0) { $known[$key]--; $script:InBase++; return }
    if (!$script:Found.ContainsKey($rule)) { $script:Found[$rule] = @(); $script:Wt[$rule] = $weight; $script:Cnt[$rule] = 0 }
    $script:Cnt[$rule]++
    if ($script:Found[$rule].Count -lt $Top) {
        if ($t.Length -gt 90) { $t = $t.Substring(0, 90) + '...' }
        $where = $script:Rel; if ($line -gt 0) { $where = "${where}:$line" }
        $script:Found[$rule] += ($where + '  ' + $t)
    }
}
# Project checks: the baseline stores the value, so they report again only when it grows.
function Flag-Project([string]$rule, [int]$value, [string]$message) {
    if (Test-Off $rule '') { $script:Ignored++; return }
    $prefix = "project|$rule|"
    $script:Keys += "$prefix$value"
    foreach ($k in @($known.Keys)) { if ($k.StartsWith($prefix) -and [int]$k.Substring($prefix.Length) -ge $value) { $script:InBase++; return } }
    $script:Extra += "[$rule] $message"
}

function Get-Window($all, [int]$from, [int]$to) {
    if ($from -lt 0) { $from = 0 }
    if ($to -gt $all.Count - 1) { $to = $all.Count - 1 }
    return ($all[$from..$to] -join ' ')
}
function Add-Seen($table, [string]$key) { $table[$key] = 1 + [int]$table[$key] }

$files = @(Get-Files $Path)
if ($files.Count -eq 0) { Write-Host "No UI files found under $Path"; exit 0 }
$colors = @{}; $bgColors = @{}; $fontSizes = @{}; $radii = @{}; $families = @{}; $shadows = @{}
$hasMotion = $false; $hasReduced = $false

foreach ($f in $files) {
    $ext = $f.Extension.ToLowerInvariant()
    $isScript = $ScriptExts -contains $ext
    $isMarkup = $MarkupExts -contains $ext
    $hasText = $isMarkup -or $isScript
    $lines = @(Get-Content -LiteralPath $f.FullName -Encoding UTF8 -ErrorAction SilentlyContinue)
    $script:Rel = $f.Name
    if ($f.FullName.Length -gt $root.Length) { $script:Rel = $f.FullName.Substring($root.Length).TrimStart('\', '/') }

    $script:FileOff = @{}; $script:LineOff = @{}
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -notmatch 'human-ui-ignore(-file)?\s*:\s*([a-z-]+(\s*,\s*[a-z-]+)*)') { continue }
        $wholeFile = [bool]$Matches[1]
        foreach ($r in ($Matches[2] -split '\s*,\s*')) {
            if ($wholeFile) { $script:FileOff[$r] = $true }
            else { $script:LineOff["$($i + 1):$r"] = $true; $script:LineOff["$($i + 2):$r"] = $true }
        }
    }

    $n = 0; $centerCount = 0; $dashCount = 0; $markers = @()
    foreach ($line in $lines) {
        $n++
        if ($line.Length -gt 600) { continue }
        $isComment = $line -match '^\s*(//|/\*|\*|<!--)'

        # design values
        if ($line.Contains('#')) {
            foreach ($m in @($line | Select-String -Pattern $hexRe -AllMatches | ForEach-Object { $_.Matches })) {
                $c = $m.Value.ToLowerInvariant(); if ($c.Length -eq 4) { $c = '#' + $c.Substring(1, 1) * 2 + $c.Substring(2, 1) * 2 + $c.Substring(3, 1) * 2 }
                Add-Seen $colors $c
                if ($line -match '(?i)background|\bbg-|--(bg|surface|paper|canvas)') { $bgColors[$c] = 1 }
            }
        }
        if ($line -match 'font-size\s*:\s*([\d.]+(px|rem|em))') { Add-Seen $fontSizes $Matches[1] }
        if ($line -match 'border-radius\s*:\s*([\d.]+(px|rem|%))') { Add-Seen $radii $Matches[1] }
        if ($line -match 'font-family\s*:\s*([^;,}]+)') { Add-Seen $families ($Matches[1].Trim(" '`"").ToLowerInvariant()) }
        if ($line -match 'box-shadow\s*:\s*([^;}]+)') { Add-Seen $shadows $Matches[1].Trim() }
        if ($line -match '@keyframes|\banimation(-name)?\s*:|\banimate-(?!none)') { $hasMotion = $true }
        if ($line -match 'prefers-reduced-motion|motion-reduce|motion-safe') { $hasReduced = $true }
        if ($Tokens) { continue }

        # gradients: look at this line and the next four for colour values
        if ($line -match 'gradient\(' -or $line -match '\b(from|via|to)-(indigo|violet|purple|fuchsia|pink)-\d{2,3}\b') {
            $win = Get-Window $lines ($n - 1) ($n + 3)
            $hit = $false
            if ($win -match '(?i)\b(violet|purple|indigo|fuchsia|magenta)\b' -or $win -match $twPaletteRe) { $hit = $true }
            else {
                foreach ($m in @($win | Select-String -Pattern $hexRe -AllMatches | ForEach-Object { $_.Matches })) {
                    $hs = Get-Hsl $m.Value
                    if ($hs -and $hs.s -ge 0.3 -and $hs.h -ge 245 -and $hs.h -le 335) { $hit = $true; break }
                }
            }
            if ($hit) { Flag 'gradient-purple' 2 $n $line }
        }
        elseif ($line -match $twPaletteRe) { Flag 'gradient-purple' 1 $n $line }

        if ($line -match 'background-clip\s*:\s*text|\bbg-clip-text\b') { Flag 'gradient-text' 2 $n $line }
        if ($line -match 'backdrop-filter\s*:\s*blur|backdrop-blur') { Flag 'glass' 1 $n $line }
        if ($line -match 'border-radius\s*:\s*(\d+)px' -and [int]$Matches[1] -ge 24 -and [int]$Matches[1] -lt 999) { Flag 'radius' 1 $n $line }
        elseif ($line -match '\brounded-(3xl|\[(2[4-9]|[3-9]\d)px\])') { Flag 'radius' 1 $n $line }
        if ($line -match 'box-shadow\s*:[^;]*?-?\d+(?:px)?\s+-?\d+(?:px)?\s+(\d+)px' -and [int]$Matches[1] -ge 40) { Flag 'shadow' 1 $n $line }
        if ($line -match '\bshadow-(2xl|\[[^\]]*\d{2,}px)') { Flag 'shadow' 1 $n $line }
        if ($hasText -and $line -match $emojiRe -and $line -match '<(button|h[1-6]|li|a|div|span|p|i)\b') { Flag 'emoji-icon' 1 $n $line }
        if ($line -match 'hover:scale-1\d\d') { Flag 'hover-scale' 1 $n $line }
        elseif ($line -match 'scale\(1\.(0[3-9]|[1-9])') {
            if ((Get-Window $lines ($n - 5) ($n - 1)) -match ':hover') { Flag 'hover-scale' 1 $n $line }
        }
        if ($line -match 'transition\s*:\s*all\b|\btransition-all\b') { Flag 'transition-all' 1 $n $line }
        if ($line -match '\banimate-(bounce|pulse|ping)\b|@keyframes\s+(float|pulse|bounce|glow|shimmer|wiggle)\b|animation(-name)?\s*:[^;]*\b(pulse|bounce|ping|float|glow|shimmer|wiggle)\b') { Flag 'animation' 1 $n $line }
        if ($line -match 'data-aos\s*=\s*["'']fade|\banimate-fade-?(in-?)?up\b|@keyframes\s+fade-?(in-?)?up\b|\bwhileInView\b') { Flag 'fade-up' 1 $n $line }

        if ($line -match 'text-transform\s*:\s*uppercase') {
            if ((Get-Window $lines ($n - 4) ($n + 2)) -match 'letter-spacing\s*:\s*(0?\.\d+|[1-9])') { Flag 'eyebrow' 1 $n $line }
        }
        elseif ($line -match '\buppercase\b' -and $line -match '\btracking-(wide|wider|widest)\b') { Flag 'eyebrow' 1 $n $line }

        if ($line -match 'outline\s*:\s*(none|0)\s*(;|!|\}|$)|\boutline-none\b') {
            if ((Get-Window $lines ($n - 4) ($n + 2)) -notmatch 'focus-visible|focus(-within)?:(ring|border|outline-[^n])|box-shadow|border(-color)?\s*:') { Flag 'focus-removed' 2 $n $line }
        }

        if ($hasText -and !$isComment) {
            if ($line -match '<h[12]\b[^>]*>[^<]*<(span|em)\b[^>]*(text-|accent|gradient|highlight)') { Flag 'accent-word' 1 $n $line }
            if ($line -match "\w\s+$sep\s+[^<]*?\s+$sep\s+\w") { Flag 'dot-meta' 1 $n $line }
            if ($line -match '(\u2192|&rarr;)\s*</(a|button)>') { Flag 'arrow-cta' 1 $n $line }
            foreach ($m in @($line | Select-String -Pattern '>\s*0[1-9]\s*<' -AllMatches | ForEach-Object { $_.Matches })) { $markers += @{ n = $n; t = $line } }
            if ($line -match '(?i)["''>`]\s*(oops\b|something went wrong|an error (has )?occurred)') { Flag 'generic-error' 1 $n $line }
        }
        if (($hasText -or $ext -eq '.css') -and !$isComment) {
            if ($line -match $copyRe -and (!$isScript -or $line -match '["''`]')) { Flag 'copy' 2 $n $line }
            if ($line -match $placeholderRe) { Flag 'placeholder' 2 $n $line }
        }
        if ($line -match 'text-align\s*:\s*center|\btext-center\b') { $centerCount++ }
        if ($hasText -and $line -match '>[^<]*\u2014') { $dashCount += @($line.ToCharArray() | Where-Object { $_ -eq [char]0x2014 }).Count }
    }
    if ($Tokens) { continue }
    if ($markers.Count -ge 3) { Flag 'numbered-markers' 1 $markers[0].n $markers[0].t }
    if ($centerCount -gt 12) { Flag 'center-heavy' 1 0 "$centerCount centred-text declarations in this file" }
    if ($dashCount -gt 8) { Flag 'em-dash' 1 0 "$dashCount em dashes in page text" }
}

if ($Tokens) {
    function Show-Top([string]$title, $table, [int]$max) {
        if ($table.Count -eq 0) { return }
        $keys = @($table.Keys | Sort-Object @{ Expression = { $table[$_] }; Descending = $true }, @{ Expression = { $_ } })
        $shown = @($keys | Select-Object -First $max | ForEach-Object { "$_ x$($table[$_])" })
        Write-Host "$title ($($table.Count) distinct): $($shown -join ', ')"
    }
    Write-Host "Design values in $($files.Count) file(s) under $Path"
    Show-Top 'Colours' $colors 16
    Show-Top 'Fonts' $families 6
    Show-Top 'Font sizes' $fontSizes 12
    Show-Top 'Radii' $radii 8
    Show-Top 'Shadows' $shadows 5
    exit 0
}

# ---- project-level checks ----
if ($colors.Count -gt 24) { Flag-Project 'palette-sprawl' $colors.Count "$($colors.Count) distinct hex colours. Define tokens (neutral ramp, one accent, status colours)." }
if ($fontSizes.Count -gt 12) { Flag-Project 'type-drift' $fontSizes.Count "$($fontSizes.Count) distinct font-size values. Use one scale." }
if ($radii.Count -gt 6) { Flag-Project 'radius-drift' $radii.Count "$($radii.Count) distinct border-radius values. Use two or three." }
$stock = 'inter', 'system-ui', '-apple-system', 'segoe ui', 'roboto', 'arial', 'helvetica', 'helvetica neue', 'sans-serif', 'ui-sans-serif', 'blinkmacsystemfont', 'var(--font-sans)'
if ($families.Count -gt 0) {
    $custom = @($families.Keys | Where-Object { $stock -notcontains $_ -and $_ -notmatch '^var\(' -and $_ -notmatch 'mono|serif' })
    if ($custom.Count -eq 0) { Flag-Project 'stock-fonts' 1 'Only stock font stacks (Inter, system, Roboto, Arial). Consider a family or pairing that suits the brand.' }
}
if ($hasMotion -and !$hasReduced) { Flag-Project 'reduced-motion' 1 'Animations found but nothing handles prefers-reduced-motion.' }
$cream = $false; $black = $false; $clay = $false; $acid = $false
foreach ($c in $colors.Keys) {
    $x = Get-Hsl $c
    if ($bgColors[$c] -and $x.r -ge 0.93 -and $x.g -ge 0.9 -and $x.b -ge 0.83 -and $x.b -le 0.935 -and ($x.r - $x.b) -ge 0.03) { $cream = $true }
    if ($bgColors[$c] -and $x.max -le 0.09) { $black = $true }
    if ($x.h -ge 8 -and $x.h -le 28 -and $x.s -ge 0.4 -and $x.s -le 0.75 -and $x.l -ge 0.45 -and $x.l -le 0.68) { $clay = $true }
    if ($x.h -ge 65 -and $x.h -le 110 -and $x.s -ge 0.85 -and $x.l -ge 0.45 -and $x.l -le 0.65) { $acid = $true }
}
if ($cream -and $clay) { Flag-Project 'default-look' 1 'Cream background with a terracotta accent is a very common default. Keep it only if the brand calls for it.' }
if ($black -and $acid) { Flag-Project 'default-look' 1 'Near-black background with an acid-green accent is a very common default. Keep it only if the brand calls for it.' }

# ---- report ----
if ($SaveBaseline) {
    Set-Content -LiteralPath $SaveBaseline -Value $script:Keys -Encoding UTF8
    Write-Host "Baseline saved: $($script:Keys.Count) finding(s) to $SaveBaseline"
    exit 0
}
$total = 0
foreach ($r in $script:Cnt.Keys) { $total += ($script:Cnt[$r] * $script:Wt[$r]) }
$total += $script:Extra.Count * 2
Write-Host "UI scan: $($files.Count) file(s) under $Path"
$skipped = ''
if ($script:Ignored -gt 0) { $skipped += " $($script:Ignored) ignored by comment or .human-ui-ignore." }
if ($script:InBase -gt 0) { $skipped += " $($script:InBase) already in the baseline." }
if ($script:Cnt.Count -eq 0 -and $script:Extra.Count -eq 0) { Write-Host "No generic-template patterns found. (Advisory only: this does not prove the design is good.)$skipped"; exit 0 }
foreach ($r in ($script:Cnt.Keys | Sort-Object @{ Expression = { $script:Cnt[$_] * $script:Wt[$_] }; Descending = $true }, @{ Expression = { $_ } })) {
    Write-Host ''
    Write-Host ("[{0}] {1}: {2}" -f $r, $Labels[$r], $script:Cnt[$r])
    foreach ($e in $script:Found[$r]) { Write-Host "    $e" }
    if ($script:Cnt[$r] -gt $script:Found[$r].Count) { Write-Host "    ... $($script:Cnt[$r] - $script:Found[$r].Count) more" }
    Write-Host "    Instead: $($Advice[$r])"
}
foreach ($e in $script:Extra) { Write-Host ''; Write-Host $e }
$band = 'minor'; if ($total -gt 5) { $band = 'notable' }; if ($total -gt 15) { $band = 'heavy' }
Write-Host ''
if ($skipped) { Write-Host "Not counted:$skipped" }
Write-Host "Weighted total: $total ($band). Advisory: decide for each flag, keep what is intentional and say why."
if ($Strict -and $total -gt $MaxWeight) { exit 1 }
