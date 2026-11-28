# Adds the walk / run / front / back strips to an enemy WITHOUT touching its original side strips.
# Raw sheets: sprites\agents\raw\<id>_view_<name>.png      Output: assets\characters\<id>\<id>_<strip>.png + manifest entries.
# Usage: powershell -ExecutionPolicy Bypass -File tools\build-views.ps1 -Id navy
param([Parameter(Mandatory)][string]$Id)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Add-Type -ReferencedAssemblies System.Drawing, System.Core -Path (Join-Path $PSScriptRoot 'ZeePipeline.cs'), (Join-Path $PSScriptRoot 'ViewsPipeline.cs')

$dir = Join-Path $root "assets\characters\$Id"
$manifestPath = Join-Path $dir "$Id.manifest.json"
$m = Get-Content $manifestPath -Raw | ConvertFrom-Json
$cw = [int]$m.cell.w; $ch = [int]$m.cell.h; $stand = 2.0 * $m.gameHeight
[Zee2.Pipe]::Configure($cw, $ch, [int]$m.anchor.x, [int]$m.anchor.y, $stand)
[Zee2.Pipe]::Prefix = "${Id}_"
$HEADROWS = [int](0.125 * $stand)       # rows searched for the head's widest point (hair top to about the ears)

# the original side idle is the one reference for size and colour
$idle = [Zee2.Frames]::ReadStrip((Join-Path $dir "${Id}_a.png"), 8, $cw, $ch)
$sideHead = [Zee2.Frames]::Head($idle[0], $HEADROWS)
$sideH = [Zee2.Frames]::Bottom($idle[0]) - [Zee2.Frames]::Top($idle[0]) + 1
$refFrames = New-Object 'System.Collections.Generic.List[int[]]'
foreach ($f in $idle) { $refFrames.Add($f) }

# palette = the original colours (original strips flattened onto green, which the palette builder ignores)
Add-Type -AssemblyName System.Drawing
$dbg = Join-Path $root 'tools\debug'; New-Item -ItemType Directory -Force $dbg | Out-Null
$srcA = [Drawing.Bitmap]::FromFile((Join-Path $dir "${Id}_a.png")); $srcB = [Drawing.Bitmap]::FromFile((Join-Path $dir "${Id}_b.png"))
$flat = New-Object Drawing.Bitmap $srcA.Width, ($srcA.Height + $srcB.Height)
$g = [Drawing.Graphics]::FromImage($flat); $g.Clear([Drawing.Color]::FromArgb(0, 255, 0))
$g.DrawImage($srcA, 0, 0, $srcA.Width, $srcA.Height); $g.DrawImage($srcB, 0, $srcA.Height, $srcB.Width, $srcB.Height); $g.Dispose()
$palettePath = Join-Path $dbg "palette-views-$Id.png"; $flat.Save($palettePath); $flat.Dispose(); $srcA.Dispose(); $srcB.Dispose()
$log = New-Object Text.StringBuilder
$pal = [Zee2.Pipe]::BuildPalette($palettePath, 48, $null, $log)

function Convert-Sheet($name, $n, $rows, [double]$scale) {
    $c = New-Object Zee2.SheetCfg
    $c.Name = $name; $c.Path = "sprites\agents\raw\${Id}_view_$name.png"; $c.N = $n; $c.Rows = $rows
    if ($scale -gt 0) { $c.Scale = $scale; $c.StandH = 0 } else { $c.StandH = 0 }
    return [Zee2.Pipe]::Process($c, $root, $log)
}
function Get-Median($values) { $s = @($values | Sort-Object); return $s[[int][Math]::Floor($s.Count / 2)] }

# Scale a sheet so the median height over the `measure` frames is $height (game px). The targets below come from comparing head
# height and head-to-belt length on each sheet with the standing drawings: upright walking stays at standing height (152, a
# little less mid-step), running is lower because he leans, the fighting stance is lower because the legs are wide apart.
# (Head width alone is NOT reliable: it differs by about 10% between drawings of the same size.)
function Convert-ByHeight($name, $n, $rows, [double]$height, $measure) {
    $first = Convert-Sheet $name $n $rows 0
    $h = Get-Median @($measure | ForEach-Object { [Zee2.Frames]::Bottom($first.Frames[$_]) - [Zee2.Frames]::Top($first.Frames[$_]) + 1 })
    $scale = $first.UsedScale * (2.0 * $height) / $h
    return Convert-Sheet $name $n $rows $scale
}

function Complete-Sheet($o, [bool]$loop) {
    [Zee2.Frames]::ColourMatch($o, $refFrames.ToArray())
    [Zee2.Pipe]::Bilateral($o, 5, 3.0, 5000)
    [Zee2.Pipe]::Quantize($o, $pal)
    [Zee2.Pipe]::Denoise($o, 1, 5000, 2)
    if ($loop) { [Zee2.Pipe]::TemporalConsensus($o, 5, 5000) }
}
# line every frame up on the head so the body does not judder sideways
function Set-HeadX($o, [double]$targetX) {
    for ($k = 0; $k -lt $o.Frames.Length; $k++) {
        $hx = [Zee2.Frames]::Head($o.Frames[$k], $HEADROWS)[1]
        $o.Frames[$k] = [Zee2.Frames]::Shift($o.Frames[$k], [int][Math]::Round($targetX - $hx), 0)
    }
}
function Save-Frames($frames, $strip) {
    $o = New-Object Zee2.SheetOut; $o.Frames = [int[][]]$frames
    [Zee2.Pipe]::SaveStrip($o, (Join-Path $dir "${Id}_$strip.png"))
    $m.strips | Add-Member -Force -NotePropertyName $strip -NotePropertyValue ([pscustomobject]@{ file = "${Id}_$strip.png"; frames = $frames.Count; cols = [Math]::Min($frames.Count, 8) })
}
function Set-Anim($name, $strip, $from, $to, $fps, [bool]$loop, $active, [int]$steps) {
    $a = [ordered]@{ strip = $strip; from = $from; to = $to; fps = $fps; loop = $loop }
    if ($active) { $a.active = @($active) }
    if ($steps) { $a.steps = $steps }
    $m.animations | Add-Member -Force -NotePropertyName $name -NotePropertyValue ([pscustomobject]$a)
}
function Write-Report($label, $o) {
    $heights = @(); $heads = @()
    foreach ($f in $o.Frames) { $heights += ([Zee2.Frames]::Bottom($f) - [Zee2.Frames]::Top($f) + 1) / 2.0; $heads += [Zee2.Frames]::Head($f, $HEADROWS)[0] }
    Write-Host ("{0,-13} height {1}-{2} (median {3})   head width median {4}" -f $label, ($heights | Measure-Object -Minimum).Minimum, ($heights | Measure-Object -Maximum).Maximum, (Get-Median $heights), (Get-Median $heads))
}
Write-Host ("side idle     height {0}   head width {1}  head x {2:0}" -f ($sideH / 2.0), $sideHead[0], $sideHead[1])

# --- standing front / back: calibrated by full height (same upright posture as the side idle) ---
$first = Convert-Sheet 'stand' 2 1 0
$hs = @(0, 1 | ForEach-Object { [Zee2.Frames]::Bottom($first.Frames[$_]) - [Zee2.Frames]::Top($first.Frames[$_]) + 1 })
$standOut = Convert-Sheet 'stand' 2 1 ($first.UsedScale * $sideH / (($hs[0] + $hs[1]) / 2.0))
Complete-Sheet $standOut $false
Set-HeadX $standOut ([int]$m.anchor.x)
Write-Report 'stand' $standOut
$waist = [int]($m.anchor.y - 0.47 * $sideH)
$breath = 0, 0, 1, 2, 2, 2, 1, 0
foreach ($v in @(@(0, 'front'), @(1, 'back'))) {
    $frames = @(); foreach ($d in $breath) { $frames += , ([Zee2.Frames]::Breathe($standOut.Frames[$v[0]], $waist, $d)) }
    Save-Frames $frames "idle_$($v[1])"
    Set-Anim "idle_$($v[1])" "idle_$($v[1])" 0 7 8 $true $null 0
}

# --- walk and run cycles ---
$cycles = @(
    @{ anim = 'walk';       raw = 'walk';       n = 12; rows = 3; h = 151; x = $sideHead[1];  fps = 12 },
    @{ anim = 'walk_front'; raw = 'walk_front'; n = 12; rows = 3; h = 147; x = $m.anchor.x;   fps = 12 },
    @{ anim = 'walk_back';  raw = 'walk_back';  n = 12; rows = 3; h = 147; x = $m.anchor.x;   fps = 12 },
    @{ anim = 'run';        raw = 'run';        n = 12; rows = 3; h = 143; x = $sideHead[1] + 14; fps = 16 },
    @{ anim = 'run_front';  raw = 'run_front';  n = 8;  rows = 2; h = 144; x = $m.anchor.x;   fps = 12 },
    @{ anim = 'run_back';   raw = 'run_back';   n = 8;  rows = 2; h = 141; x = $m.anchor.x;   fps = 12 }
)
foreach ($c in $cycles) {
    $o = Convert-ByHeight $c.raw $c.n $c.rows $c.h (0..($c.n - 1))
    Complete-Sheet $o $true
    Set-HeadX $o $c.x
    Write-Report $c.anim $o
    Save-Frames @($o.Frames) "v_$($c.anim)"
    Set-Anim $c.anim "v_$($c.anim)" 0 ($c.n - 1) $c.fps $true $null 2      # each loop holds two steps
}

# --- front / back punch and kick: four drawings each, held to the same 8-frame timing as the side attacks (hit on frames 3-4) ---
foreach ($v in @(@('front', 139), @('back', 142))) {
    $o = Convert-ByHeight "attack_$($v[0])" 8 2 $v[1] @(0, 3, 4)
    Complete-Sheet $o $false
    Set-HeadX $o ([int]$m.anchor.x)
    Write-Report "attack_$($v[0])" $o
    $order = 0, 1, 1, 2, 2, 3, 3, 0
    $punch = @(); foreach ($i in $order) { $punch += , $o.Frames[$i] }
    $kick = @(); foreach ($i in $order) { $kick += , $o.Frames[$i + 4] }
    Save-Frames ($punch + $kick) "atk_$($v[0])"
    Set-Anim "punch_$($v[0])" "atk_$($v[0])" 0 7 22 $false @(3, 4) 0
    Set-Anim "kick_$($v[0])" "atk_$($v[0])" 8 15 22 $false @(3, 4) 0
}

# the old six-frame side walk strip is replaced by v_walk
if ($m.strips.w) { $m.strips.PSObject.Properties.Remove('w'); Remove-Item (Join-Path $dir "${Id}_w.png") -ErrorAction SilentlyContinue }
$m | ConvertTo-Json -Depth 6 | Out-File $manifestPath -Encoding ascii
$log.ToString() | Out-File (Join-Path $dbg "views-$Id.log") -Encoding utf8
Write-Host "added direction strips to $Id"
