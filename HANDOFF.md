# HANDOFF: CALL TERMINATED (formerly "Escalation Brawl" / "Office Mayhem")

Read this first when starting or resuming a Claude Code session here, then keep it updated.

## Project
- 2D side-scrolling beat 'em up, web app (keyboard + touch). See README.md for controls and folder layout.
- Live at https://icool299.github.io/call-terminated/ (released with tools/release.ps1 only when the user says so).

## Current state
- 2026-12-03: ALL CHARACTERS REMOVED at the user's request (Zee and every enemy: code, sprites, build tools, HUD, sound, test mode).
  The animation attempts (ChatGPT sprite sheets, a gait reference, a rig, a paint-over) did not reach the quality the user wants,
  so characters will start again from zero later. Only reference/zee_idle_reference.png is kept, as a reference file; it is not in the game.
  The game is now the shell + room 1; the arrow keys / touch stick move the view.

## Next steps (from the user)
- (none stated yet; add here)

## Rule for updating
After any work, add a dated line under "Decisions" and adjust "Next steps".

## Decisions (level and camera)
- CAMERA + WORLD (src/camera.js, src/level.js, numbers in src/config.js `camera`, `floor`): screen 640x360; the world is drawn through
  a camera at zoom 0.711 = 900 x 506.25 world units visible. Scale standard: a person is ~132 world units tall (1.65 m, 80 units/m).
  The camera follows a point on X only (look-ahead 56, eased), clamped to the level, snapped to whole device pixels.
- Level = rooms end to end (Level.addRoom). Room = { id, name, width, doorRight:{locked}, art:{far,arch,props,fore}, light }.
  Layers: far (parallax 0.30), arch 1.0, props 1.0, fore 1.12. art.<track> = draw function | image URL | { src, scale, x, y, smooth }.
- R01 QUALITY DEPARTMENT: assets/levels/r01_quality_department.webp (2000x667), 0.78 world units per image px, room 1560 wide,
  image bottom on the view bottom. Wall/floor line at image y ~484 (72.5% down) = world Y ~366, so the floor band is Y 366-485.
  Keep the same wall/floor line in every room. Doors at both ends were shrunk by hand to 96 x 215 px (0.9 x 2.1 m);
  sprites/levels/r01_door_reference.png is a 3x crop of the door. Which door connects to R02 is undecided.
  Lesson: ChatGPT ignores exact pixel sizes, so measure every delivered room and fix sizes directly.
- ffmpeg webp gotcha: libwebp lossy ignores -quality; use `-q:v 95 -preset picture`.
