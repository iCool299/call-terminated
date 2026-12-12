# Zee's walking arm, hand drawn: ChatGPT drew her upper body 8 times with the near arm at 8 swing positions
# (sprites/zee/rig/arm_swing_raw.png, 2 rows x 4, 384x512 cells: fully back ... fully forward). Each cell is scaled to the
# master and given the master's own head (same as the puppet torso), giving sprites/zee/rig/upper1..8.png (1199x1312).
# walk-rig.ps1 picks the drawing that matches each frame's arm swing, so the arm is never a jointed puppet.
# -Sheet run_arms_raw -Prefix run_upper: the same for the running arms (tools/run-rig).
param([string]$Sheet = 'arm_swing_raw', [string]$Prefix = 'upper', [double]$S = 1.20, [double]$Dx = 344, [double]$Dy = 126.4, [int]$NeckY = 402, [int]$HairTo = 445)
Add-Type -AssemblyName System.Drawing
$root = Split-Path -Parent $PSScriptRoot; $r = Join-Path $root 'sprites\zee\rig'
& (Join-Path $PSScriptRoot 'rig-parts.ps1') | Out-Null     # loads RigParts (and rebuilds the same parts)
$m = New-Object System.Drawing.Bitmap (Join-Path $root 'sprites\zee\idle\zee_idle_right.png')
$p = New-Object System.Drawing.Bitmap "$r\$Sheet.png"
for ($i = 0; $i -lt 8; $i++) {
  $cx = ($i % 4) * 384; $cy = [Math]::Floor($i / 4) * 512
  # Torso() places the cell at dx + cellX*s: shift so the cell's own origin lands at Dx,Dy
  [RigParts]::ArmOverHair = ($Prefix -eq 'run_upper' -and $i -lt 2)   # running: drawings 1-2 swing the arm back high, in front of the hair
  $u = [RigParts]::Torso($p, (New-Object System.Drawing.Rectangle $cx, $cy, 384, 512), $m, $S, [int]($Dx - $cx * $S), [int]($Dy - $cy * $S), $NeckY, $HairTo, ($Prefix -eq 'run_upper'))
  $u.Save("$r\$Prefix$($i+1).png"); $u.Dispose() }
$p.Dispose()
$m.Dispose(); "8 upper bodies -> $r"
