// Screen, camera and controls settings.
export const CONFIG = {
  view: { w: 640, h: 360 },            // the SCREEN (canvas) in logical units
  // CAMERA: the world is drawn through a zoomed-out camera. zoom = view.w / viewW (about 0.71), so 900 x 506 world units are visible.
  camera: { viewW: 900, lookAhead: 56, follow: 6 },
  // WORLD (506 units tall): the wall meets the floor at Y 366 (72% down), the floor band is Y 366-485.
  floor: { top: 366, bottom: 485 },
  scrollSpeed: 260,                    // world units / sec the view moves while a direction is held (twice that with Shift)
  runThreshold: 0.82,                  // touch joystick push needed for the fast scroll
  simStep: 1 / 120,

  keys: {
    left:    ['ArrowLeft', 'a', 'A'],
    right:   ['ArrowRight', 'd', 'D'],
    up:      ['ArrowUp', 'w', 'W'],
    down:    ['ArrowDown', 's', 'S'],
    run:     ['Shift'],
    jump:    [' '],
    roll:    ['c', 'C'],
    attack:  ['j', 'J'],
    kick:    ['k', 'K'],
    pause:   ['Escape', 'p', 'P'],
  },
};

CONFIG.camera.zoom = CONFIG.view.w / CONFIG.camera.viewW;      // 0.711
CONFIG.camera.viewH = CONFIG.view.h / CONFIG.camera.zoom;      // 506.25
