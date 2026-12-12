# Composites the side-view makeup drawings (sprites/zee/makeup/side/raw/sd_mk_*.png, from ChatGPT) onto the approved side idle:
# head, hair and legs always come from zee_idle_right.png; only arms, hands and props come from each drawing.
# Offsets come from face-align.ps1 (legs box 510,820,720,1140; face box 560,200,700,300). Keep shapes were traced on gridded zooms.
param([string[]]$Only = @())
$tl = $PSScriptRoot; $root = Split-Path -Parent $tl
$sd = Join-Path $root 'sprites\zee\makeup\side'; $ap = Join-Path $root 'sprites\zee\idle\zee_idle_right.png'
New-Item -ItemType Directory -Force "$sd\keys" | Out-Null
$arm = 'poly:583,596,630,596,634,625,642,650,644,700,636,717,604,714,585,702,581,660,585,640'   # the idle's hanging near arm, below the waist
$mirror = 'poly:736,250,870,250,870,440,736,440'                                                   # far hand + compact, in front of the face
$common = @{ Approved = $ap; Head = 380; HairTo = 430; Waist = 598; ArmOut = $arm }
$jobs = @(
  @{ n = 'A'; Legs = @(1,2); Low = @(540,598,640,705) },                 # hand on its way to the pocket
  @{ n = '1'; Legs = @(0,2); Low = @(525,560,650,665) },                 # hand in the pocket
  @{ n = '2'; Legs = @(1,2); Low = @(545,560,670,700) },                 # props out at the hip
  @{ n = '3'; Legs = @(1,3) },                                           # props at the waist, mirror open
  @{ n = '4'; Legs = @(1,2); Face = @(1,4);  Keep = 'poly:702,300,870,300,870,440,702,440' },          # at the chest
  @{ n = 'B'; Legs = @(1,1); Face = @(-1,0); Keep = 'poly:686,354,710,354,710,440,686,440;poly:702,300,870,300,870,440,702,440' },          # chest -> face (in-between)
  @{ n = '5'; Legs = @(1,2); Face = @(-3,0); Keep = "poly:678,330,695,330,705,355,735,368,735,440,675,440,675,380,678,355;$mirror" },  # lipstick under the lips
  @{ n = '6'; Legs = @(1,2); Face = @(-2,0); Keep = "poly:670,316,690,314,705,345,735,368,735,440,675,440,675,380,680,350;$mirror" }   # lipstick on the lips
)
foreach ($j in $jobs) {
  if ($Only.Count -and ($Only -notcontains $j.n)) { continue }
  $src = "$sd\raw\sd_mk_$($j.n).png"; if (-not (Test-Path $src)) { "skip $($j.n) (no drawing yet)"; continue }
  $p = @{} + $common; $p.Pose = $src; $p.Out = "$sd\keys\sk_$($j.n).png"; $p.Legs = $j.Legs
  if ($j.Low) { $p.Low = [int[]]$j.Low }; if ($j.Face) { $p.Face = $j.Face }; if ($j.Keep) { $p.Keep = $j.Keep }
  & (Join-Path $tl 'pose-compose.ps1') @p
}
