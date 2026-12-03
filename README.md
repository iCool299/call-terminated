# CALL TERMINATED

2D side-scrolling beat 'em up, built as a web app for PC/laptop (keyboard) and Android/iPhone (touch).

**Current state (2026-12-03):** every character (Zee and all enemies) has been removed from the game, code and art. What is left
is the game shell and the first room (Quality Department): you can move the view along the office. The only character file
kept is `reference/zee_idle_reference.png` (Zee's idle pose), as a reference for whatever comes next. It is not used by the game.

## Run it
```
powershell -ExecutionPolicy Bypass -File tools\serve.ps1      # then open http://localhost:8765/
```
Add `?touch=1` to force the touch controls on a desktop browser.

## Controls
| Action | Keyboard | Touch |
|---|---|---|
| Move the view | A / D or arrows (Shift = faster) | drag on the left half |
| Pause | Esc | pause button |

Dev keys: `B` shows the solid-object boxes, `N` turns the finishing effects off / on.

## Folder layout
```
index.html, manifest.webmanifest     game shell (installable web app)
src/            config.js, assets.js (release stamp), input.js, level.js (rooms), camera.js, main.js
assets/levels/  room art
sprites/levels/ room art working files
reference/      zee_idle_reference.png (reference only, not in the game)
tools/          serve.ps1 (local server), stamp.ps1 (local version stamp), release.ps1 (stamp + commit + push)
```
