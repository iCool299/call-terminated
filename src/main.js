// Game shell: runs the loop and draws the office level. There are no characters for now: the arrow keys / WASD (or the touch
// stick) move the view along the level. Pause on Esc or the pause button.
import { CONFIG } from './config.js?v=202612182330';
import { VERSION } from './assets.js?v=202612182330';
import { Input } from './input.js?v=202612182330';
import { Level, qualityDepartment } from './level.js?v=202612182330';
import { Camera } from './camera.js?v=202612182330';
import { Player } from './player.js?v=202612182330';
import { Post } from './post.js?v=202612182330';

const { w: W, h: H } = CONFIG.view;
const canvas = document.getElementById('game');
const ctx = canvas.getContext('2d', { alpha: false });
const post = new Post(canvas);                    // the final look: colour grade + vignette in a WebGL shader (falls back to this canvas)
let k = 1;                                        // device pixels per SCREEN unit (the 640 x 360 logical screen; the canvas renders at display resolution)
let ppu = 1;                                      // device pixels per WORLD unit = k * camera zoom

const $ = (id) => document.getElementById(id);
const input = new Input(document);
let paused = false;
let last = performance.now();

// ---------- layout: fit the 16:9 stage to any screen ----------
function resize() {
  const vw = innerWidth, vh = innerHeight;
  let s = Math.min(vw / W, vh / H);
  if (s >= 2) s = Math.floor(s * 2) / 2;
  const cssW = Math.round(W * s), cssH = Math.round(H * s);
  canvas.style.width = cssW + 'px';
  canvas.style.height = cssH + 'px';
  document.body.classList.toggle('portrait', vh > vw && vw < 700);
  const dpr = Math.min(window.devicePixelRatio || 1, 3);
  const cw = Math.max(W, Math.min(1920, Math.round(cssW * dpr)));
  k = cw / W;
  ppu = k * CONFIG.camera.zoom;
  canvas.width = cw; canvas.height = Math.round(H * k);
  ctx.imageSmoothingEnabled = false;
  post.resize();
}
addEventListener('resize', resize); addEventListener('orientationchange', resize); resize();

// ---------- stop iOS/Android page zoom (double-tap, pinch) and rubber-band scrolling ----------
for (const ev of ['gesturestart', 'gesturechange', 'gestureend']) document.addEventListener(ev, (e) => e.preventDefault());
let lastTap = 0;
document.addEventListener('touchend', (e) => { const now = Date.now(); if (now - lastTap < 350) e.preventDefault(); lastTap = now; }, { passive: false });
document.addEventListener('touchmove', (e) => e.preventDefault(), { passive: false });
document.addEventListener('dblclick', (e) => e.preventDefault());

// ---------- touch ----------
const isTouch = matchMedia('(pointer: coarse)').matches || new URLSearchParams(location.search).has('touch');
document.body.classList.toggle('touch', isTouch);

// ---------- pause ----------
function setPaused(p) { paused = p; $('pause-screen').hidden = !p; }
$('btn-pause').addEventListener('pointerdown', (e) => { e.preventDefault(); setPaused(!paused); });
$('resume').addEventListener('click', () => setPaused(false));
document.addEventListener('visibilitychange', () => { if (document.hidden) setPaused(true); });

// ---------- level + camera ----------
const level = new Level([qualityDepartment()]);
const camera = new Camera();
const player = new Player(450, 430);              // Zee: feet position (world units); the camera follows her

let readoutText = '', showSolids = false, fxOn = new URLSearchParams(location.search).get('fx') !== '0';   // ?fx=0 starts with every effect off
const setFx = (on) => { fxOn = on; for (const key in level.fx) level.fx[key] = on; post.on = on; level.build(); };
if (!fxOn) setFx(false);
addEventListener('keydown', (e) => {
  if (e.key === 'h' || e.key === 'H') player.hurt(false);                                             // H: test a light hit on Zee (until enemies exist)
  if (e.key === 'g' || e.key === 'G') player.hurt(true);                                              // G: test a knockdown
  if (e.key === 'r' || e.key === 'R') player.hp = player.maxHp;                                         // R: full health again (testing)
  if (e.key === 'b' || e.key === 'B') showSolids = !showSolids;                                         // B: show the solid-object boxes
  if (e.key === 'n' || e.key === 'N') setFx(!fxOn);                                                    // N: finishing effects off / on (to compare)
});

function frame(now) {
  let dt = (now - last) / 1000; last = now;
  if (dt > 0.1) dt = 0.1;
  const actions = input.consume();
  if (actions.includes('pause')) setPaused(!paused);
  if (!paused) {
    const b = level.boundsFor(player.x), px = player.x, py = player.y;
    player.update(dt, input.axis, input.run, { x0: b.minX, x1: b.maxX }, actions.includes('jump'), actions.includes('roll'), actions.includes('kick') ? 'kick' : actions.includes('attack') ? 'punch' : false, input.held('attack'));
    const p = level.resolve(px, py, player.x, player.y, player.z || 0); player.x = p.x; player.y = p.y;    // furniture is solid (low pieces can be jumped)
  }
  camera.update(player.x, player.face, dt, level.width, ppu);
  ctx.setTransform(1, 0, 0, 1, 0, 0);
  ctx.fillStyle = '#000'; ctx.fillRect(0, 0, canvas.width, canvas.height);
  let sh = 0; if (player.shake > 0) { player.shake -= dt; sh = Math.sin(now * 0.09) * 3 * ppu * Math.max(0, player.shake) / 0.12; }   // impact shake
  ctx.setTransform(ppu, 0, 0, ppu, -camera.px + sh, sh * 0.5);
  level.setScale(ppu);
  level.drawBack(ctx, camera.gx);
  level.drawAmbient(ctx, now / 1000, camera.gx);
  level.drawLight(ctx, now / 1000, camera.gx);
  level.drawActors(ctx, [player]);                 // furniture and characters, back to front by depth
  level.drawFront(ctx, camera.gx);
  if (showSolids) {
    ctx.save(); ctx.font = '9px sans-serif';
    for (const o of level.obstacles()) {
      ctx.fillStyle = o.h === Infinity ? 'rgba(255,40,40,0.35)' : 'rgba(255,200,0,0.35)'; ctx.fillRect(o.x0, o.y0, o.x1 - o.x0, o.y1 - o.y0);
      ctx.strokeStyle = '#fff'; ctx.lineWidth = 1; ctx.strokeRect(o.x0, o.y0, o.x1 - o.x0, o.y1 - o.y0);
      ctx.fillStyle = '#fff'; ctx.fillText(`${o.name} h${o.h === Infinity ? 'solid' : o.h}`, o.x0 + 3, o.y1 - 3);
    }
    ctx.restore();
  }
  const text = `zee x ${Math.round(player.x)} y ${Math.round(player.y)} ${player.anim} | v${VERSION}`;
  // shader inputs: how fast the view moves (running smears the screen sides), how long the string of hits is (edge burst), low health
  const camV = Math.abs(camera.gx - (frame.gx === undefined ? camera.gx : frame.gx)) / Math.max(dt, 1e-3); frame.gx = camera.gx;
  post.speed += (Math.max(0, Math.min(1, (camV - 200) / 300)) - post.speed) * Math.min(1, dt * 8);
  const streak = player.anim === 'combo' ? player.streak || 0 : 0;
  post.burst += (Math.max(0, Math.min(1, (streak - 3) / 9)) * 0.5 - post.burst) * Math.min(1, dt * 5);
  const hp = player.hp / player.maxHp; post.low = hp < 0.3 ? 1 - hp / 0.3 * 0.7 : 0;
  post.render();
  if (text !== readoutText) { readoutText = text; $('readout').textContent = text; }
  requestAnimationFrame(frame);
}

(async function boot() {
  try {
    await Promise.all([level.ready, player.ready]);
    $('loading').remove();
    requestAnimationFrame((t) => { last = t; frame(t); });
    window.__level = level; window.__post = post; window.__camera = camera; window.__input = input; window.__player = player;
  } catch (err) {
    $('loading').textContent = 'Could not load assets: ' + err.message + ' (run through a local web server)';
  }
})();
