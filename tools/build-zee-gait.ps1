# Replaces Zee's six walk / run strips (side, front, back) with the cycles drawn over the definitive gait reference (sprites\reference\gait).
# Each new strip is sized so its median frame height equals the old strip's, and every frame is lined up on the old strip's head position, so nothing
# jumps in size or position when the game swaps them. Same cut-out, palette (her master), smoothing and flicker clean-up as the rest of her art.
# Usage: powershell -ExecutionPolicy Bypass -File tools\build-zee-gait.ps1 [-Report]
param([switch]$Report)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Add-Type -ReferencedAssemblies System.Drawing, System.Core -Path (Join-Path $PSScriptRoot 'ZeePipeline.cs'), (Join-Path $PSScriptRoot 'ViewsPipeline.cs')
$dir = Join-Path $root 'assets\characters\zee'
$m = Get-Content (Join-Path $dir 'zee.manifest.json') -Raw | ConvertFrom-Json
$cw = [int]$m.cell.w; $ch = [int]$m.cell.h
[Zee2.Pipe]::Configure($cw, $ch, [int]$m.anchor.x, [int]$m.anchor.y, [double]$m.standingHeightPx)
[Zee2.Pipe]::Prefix = 'zee_'
$ROWS = [int](0.17 * [double]$m.standingHeightPx)
$log = New-Object Text.StringBuilder
function Get-Median($v) { $s = @($v | Sort-Object); return $s[[int][Math]::Floor($s.Count / 2)] }

$defs = @(
    @{ n = 'walk';       f = 'walk_v6.png' },       @{ n = 'run';       f = 'run_v6.png' },
    @{ n = 'walk_front'; f = 'walk_front_v3.png' }, @{ n = 'run_front'; f = 'run_front_v3.png' },
    @{ n = 'walk_back';  f = 'walk_back_v3.png' },  @{ n = 'run_back';  f = 'run_back_v3.png' }
)
$master = Join-Path $root 'sprites\zee\master\zee_master_idle_v2.png'
$pal = [Zee2.Pipe]::BuildPalette($master, 32, @(), $log)
$outs = @()
foreach ($d in $defs) {
    $old = [Zee2.Frames]::ReadStrip((Join-Path $dir "zee_$($d.n).png"), 12, $cw, $ch)
    $oldH = Get-Median @($old | ForEach-Object { [Zee2.Frames]::Bottom($_) - [Zee2.Frames]::Top($_) + 1 })
    $oldHeadX = Get-Median @($old | ForEach-Object { [Zee2.Frames]::Head($_, $ROWS)[1] })
    $c = New-Object Zee2.SheetCfg
    $c.Name = $d.n; $c.Path = "sprites\zee\raw\$($d.f)"; $c.N = 12; $c.Rows = 3; $c.StandH = -1
    $first = [Zee2.Pipe]::Process($c, $root, $log)
    $newH = Get-Median @($first.Frames | ForEach-Object { [Zee2.Frames]::Bottom($_) - [Zee2.Frames]::Top($_) + 1 })
    $c.StandH = 0; $c.Scale = $first.UsedScale * $oldH / $newH
    $o = [Zee2.Pipe]::Process($c, $root, $log)
    Write-Host ("{0,-11} old median height {1}, scale x{2:0.000}, head x {3:0}" -f $d.n, $oldH, ($oldH / $newH), $oldHeadX)
    $o | Add-Member -NotePropertyName HeadX -NotePropertyValue $oldHeadX
    $outs += , @($d.n, $o, $oldHeadX)
}
if ($Report) { return }
foreach ($x in $outs) {
    $o = $x[1]
    [Zee2.Pipe]::Bilateral($o, 6, 3.5, 7000); [Zee2.Pipe]::Quantize($o, $pal); [Zee2.Pipe]::Denoise($o, 2, 9000, 3)
    [Zee2.Pipe]::TemporalConsensus($o, 4, 14000); [Zee2.Pipe]::Denoise($o, 1, 9000, 2)
    for ($k = 0; $k -lt 12; $k++) {
        $hx = [Zee2.Frames]::Head($o.Frames[$k], $ROWS)[1]
        $o.Frames[$k] = [Zee2.Frames]::Shift($o.Frames[$k], [int][Math]::Round($x[2] - $hx), 0)
    }
    [Zee2.Pipe]::SaveStrip($o, (Join-Path $dir "zee_$($x[0]).png"))
}
Write-Host "rebuilt 6 walk / run strips"
