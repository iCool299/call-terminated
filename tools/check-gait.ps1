# Compares a redrawn walk / run sheet with the gait reference. Usage:
#   powershell -ExecutionPolicy Bypass -File tools\check-gait.ps1 -Ref sprites\reference\gait\walk_side.png -Sheet <sheet.png> [-Cols 4 -Rows 3]
param([Parameter(Mandatory)][string]$Ref, [Parameter(Mandatory)][string]$Sheet, [int]$Cols = 4, [int]$Rows = 3)
Add-Type -ReferencedAssemblies System.Drawing -Path (Join-Path $PSScriptRoot 'GaitCheck.cs')
[Gait.Check]::Run((Resolve-Path $Ref).Path, (Resolve-Path $Sheet).Path, $Cols, $Rows)
