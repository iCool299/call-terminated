# Brief: Zee, the playable character of CALL TERMINATED (2.5D beat 'em up)

## Goal
Make Zee a polished, high-end 2.5D beat 'em up character. She moves left/right and up/down (into depth) on the floor band,
and her animations feel smooth, weighty and responsive, like a commercial game. Her art comes from ChatGPT drawings,
corrected and finished in code.

## Views
- Side view only. The art faces RIGHT; facing LEFT is the same art mirrored. No front or back views.
- Moving up/down the floor band (depth) reuses the side walk/run. The sprite draws in depth order (feet Y) and has a soft floor shadow.

## Zee must never change (hard rules)
- Source of truth: the approved side idle `sprites/zee/idle/zee_idle_right.png` (1199x1312, green #00FF00 background,
  figure 990 px tall, feet at y 1142) and the side T-pose `sprites/zee/tpose/zee_tpose_side.png`.
- Same face, hair (shape and colour), skin, jacket, lanyard, pants and shoes in every frame. Same colours, size and proportions.
  No feature grows: head, hands, feet and eyes stay at master size.
- Every ChatGPT drawing is checked against the master and fixed in code before use:
  - placement (height 990, feet on y 1142, legs centred);
  - hair colour;
  - head and face swapped in from the master when the head doesn't move;
  - smudges and stray pixels.
  If a drawing can't be fixed, regenerate it.
- In-game size: 132 world units tall (a person in this level). Identical scale in every animation.

## Animations (side view, right-facing art)
| # | Animation | Notes |
|---|-----------|-------|
| 1 | Idle | Done and approved. 48 frames: breathing, two blinks, subtle lip parting. Loops. |
| 2 | Idle makeup | Done, side view, waiting for approval. Plays after 5 s of idle. Its first and last frames are exactly idle frame 0. |
| 3 | Walk | Seamless loop, both arms swinging. Starts and ends close to the idle contact pose. |
| 4 | Run | Seamless loop. Faster lean, flight phase. Shift (or a full touch-stick push) to run. |
| 5 | Jump | Anticipation crouch, rise, apex, fall, landing squash, recover to idle. |
| 6 | Dodge roll | Low roll along the floor with i-frames. Ends crouched and returns to idle. |
| 7 | Combo A, uppercut | jab, cross, rising uppercut (launcher). |
| 8 | Combo B, kick | jab, cross, spinning or roundhouse kick finisher. |
| 9 | Combo C, elbow/knee | jab, elbow, knee or shoulder-charge finisher. |

Each attack has anticipation, contact and recovery frames. Pressing attack again during the recovery window chains to the next hit.

## Smoothness standard
- Many drawings per move: about 8–12 per loop or attack. Never pose-to-pose snapping.
- Small motion (breathing, secondary hair or hand movement, strokes) is added in code between drawings.
- Game speed: 10–12 fps for loops. Attacks are timed by frame data: startup, active, recovery.

## Seamless transitions
Every animation enters and leaves through a shared pose:
- the idle frame 0 pose; or
- a defined in-between, such as walk contact to idle, or attack recovery to idle.

The last makeup frame equals idle frame 0. No pops in position, size or colour between animations.

## Production loop for each animation
1. Plan the drawings and timing.
2. Ask ChatGPT for one drawing per request, each with the master attached and the same strict rules.
3. Fix and composite in code, then measure: heights, feet line, colours, head match.
4. Build the strip in `assets/characters/zee/`.
5. Test it in the actual game (browser preview): move, chain and transition. Screenshot it.
6. Close the game tab when finished, so no sound keeps playing.
7. Show the user on the phone preview and get approval before moving to the next animation.

## Honest limits
ChatGPT free has a daily image limit, and each drawing takes 1–2 minutes plus fixing. The full set is roughly 80–100
drawings, so it takes several sessions. Quality comes first; no animation is shipped with known mistakes.
