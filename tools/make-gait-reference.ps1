# Draws the definitive walk and run reference (see GaitReference.cs) into sprites\reference\gait\
Add-Type -ReferencedAssemblies System.Drawing -Path (Join-Path $PSScriptRoot 'GaitReference.cs')
$out = Join-Path (Split-Path -Parent $PSScriptRoot) 'sprites\reference\gait'
[Gait.Ref]::Save($out)
Get-ChildItem $out | ForEach-Object { $_.Name }
