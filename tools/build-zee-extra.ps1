# Adds Zee's newer front / back moves (hurt, victory, interact) to the built game assets WITHOUT rebuilding any existing strip.
# Same cut-out, resize, palette (locked to her master) and finishing passes as build-zee.ps1.
# Size: each sheet is scaled so her head is as wide as on her own standing front / back drawing (idle_front / idle_back).
# Usage: powershell -ExecutionPolicy Bypass -File tools\build-zee-extra.ps1 [-Report]   (-Report only measures)
param([switch]$Report)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Add-Type -ReferencedAssemblies System.Drawing, System.Core -Path (Join-Path $PSScriptRoot 'ZeePipeline.cs'), (Join-Path $PSScriptRoot 'ViewsPipeline.cs')
$dir = Join-Path $root 'assets\characters\zee'
$mp = Join-Path $dir 'zee.manifest.json'
$m = Get-Content $mp -Raw | ConvertFrom-Json
$cw = [int]$m.cell.w; $ch = [int]$m.cell.h
[Zee2.Pipe]::Configure($cw, $ch, [int]$m.anchor.x, [int]$m.anchor.y, [double]$m.standingHeightPx)
[Zee2.Pipe]::Prefix = 'zee_'
$stand = [double]$m.standingHeightPx
$ROWS = [int](0.17 * $stand)            # rows searched for the head's widest point (hair top to the ears)

function Get-Ref($strip, $frame) { return ([Zee2.Frames]::ReadStrip((Join-Path $dir "zee_$strip.png"), $m.strips.$strip.frames, $cw, $ch))[$frame] }
$refFront = [Zee2.Frames]::Head((Get-Ref 'idlemk_front' 0), $ROWS)
$refBack = [Zee2.Frames]::Head((Get-Ref 'idlemk_back' 0), $ROWS)
$hFront = [Zee2.Frames]::Bottom((Get-Ref 'idlemk_front' 0)) - [Zee2.Frames]::Top((Get-Ref 'idlemk_front' 0)) + 1
Write-Host ("her standing front: head width {0}  height {1}   back: head width {2}" -f $refFront[0], $hFront, $refBack[0])

# name, raw file, frames, rows, head-reference frame (an upright frame), view
$defs = @(
    @{ n = 'hurt_front';     f = 'hurt_front_v1.png';     cnt = 6;  rows = 2; k = 5; body = 0.96; adj = 0.90; v = 'front'; fps = 18; loop = $false },
    @{ n = 'hurt_back';      f = 'hurt_back_v1.png';      cnt = 6;  rows = 2; k = 5; body = 0.96; adj = 0.875; v = 'back';  fps = 18; loop = $false },
    @{ n = 'victory_front';  f = 'victory_front_v1.png';  cnt = 12; rows = 3; k = 0; body = 1.0; adj = 0.963; v = 'front'; fps = 10; loop = $true; loopFrom = 6 },
    @{ n = 'interact_front'; f = 'interact_front_v1.png'; cnt = 8;  rows = 2; k = 0; body = 1.0; adj = 0.963; v = 'front'; fps = 14; loop = $false },
    @{ n = 'interact_back';  f = 'interact_back_v1.png';  cnt = 8;  rows = 2; k = 0; body = 1.0; adj = 0.975; v = 'back';  fps = 14; loop = $false }
)
$log = New-Object Text.StringBuilder
$cfgs = @()
foreach ($d in $defs) {
    $c = New-Object Zee2.SheetCfg
    $c.Name = $d.n; $c.Path = "sprites\zee\raw\$($d.f)"; $c.N = $d.cnt; $c.Rows = $d.rows; $c.StandH = -1
    $first = [Zee2.Pipe]::Process($c, $root, $log)
    $ref = if ($d.v -eq 'front') { $refFront } else { $refBack }
    $w = [Zee2.Frames]::Head($first.Frames[$d.k], $ROWS)[0]
    $h = [Zee2.Frames]::Bottom($first.Frames[$d.k]) - [Zee2.Frames]::Top($first.Frames[$d.k]) + 1
    # halfway between matching her head and matching her body length (the rule her other sheets use): the generator draws heads a little
    # large or small for the body, and matching only one of them makes her shrink or grow. body = how tall the reference frame should stand
    # compared with the first pass (the first pass makes frame 1 as tall as a standing Zee; hurt's guard stance is a little lower).
    $headK = $ref[0] / $w; $bodyK = $d.body
    $scale = $first.UsedScale * [Math]::Sqrt($headK * $bodyK) * $d.adj   # adj: measured against her standing and side drawings in the lab
    Write-Host ("{0,-15} head x{1:0.000}  body x{2:0.000}  => scale x{3:0.000}" -f $d.n, $headK, $bodyK, [Math]::Sqrt($headK * $bodyK))
    $c.StandH = 0; $c.Scale = $scale
    $cfgs += $c
}
if ($Report) { return }
$master = Join-Path $root 'sprites\zee\master\zee_master_idle_v2.png'
$null = [Zee2.Pipe]::Run($root, $master, $dir, '', $cfgs, 32, @())
foreach ($d in $defs) {
    $m.strips | Add-Member -Force -NotePropertyName $d.n -NotePropertyValue ([pscustomobject]@{ file = "zee_$($d.n).png"; frames = $d.cnt; cols = [Math]::Min($d.cnt, 8) })
    $a = [ordered]@{ strip = $d.n; from = 0; to = $d.cnt - 1; fps = $d.fps; loop = [bool]$d.loop }
    if ($d.loopFrom) { $a.loopFrom = $d.loopFrom }
    $m.animations | Add-Member -Force -NotePropertyName $d.n -NotePropertyValue ([pscustomobject]$a)
}
$json = $m | ConvertTo-Json -Depth 6
$json | Out-File $mp -Encoding utf8
("window.ZEE_MANIFEST = " + $json + ";") | Out-File (Join-Path $dir 'zee.manifest.js') -Encoding utf8
Write-Host "added $($defs.Count) strips to Zee"
