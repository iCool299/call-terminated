// Zee, the player. Side-view art faces right; facing left draws it mirrored.
// Strips: one row of 300x320 cells, feet at y 308 in the cell, legs centred on x 150 (made by tools/idle-breath.ps1 and
// tools/makeup-strip.ps1). The figure is 267 px tall in the strip and 132 world units tall in the game.
// States so far: idle (loops), makeup (after 5 s of idle; its first and last frames are idle frame 0, so the switch is seamless).
// walk (tools/walk-rig.ps1 -Keys): 8 clear poses per step (contact, down, passing, up for each leg) like hand-animated
// sprites, body moving in whole pixels, hand-drawn arms, a blink. Starting and stopping pass through a bridge pose (guard lowering,
// feet half apart) so stance -> walk and walk -> stance never pop; walk starts on its contact frame, idle on frame 0.
// run (tools/run-reference.ps1 -> ChatGPT -> tools/run-cycle.ps1): an 8-frame run cycle drawn by ChatGPT over a pose
// reference (contact, down, push-off, airborne, both legs), used as drawn: one scale, feet on the floor, hair recoloured to the master colours (tools/hair-match.ps1). Shift runs; walk <-> run switch on the next frame.
import { CONFIG } from './config.js?v=202612031431';

const CELL_W = 300, CELL_H = 320, FEET_Y = 308, FIG_H = 267.3;
const HEIGHT = 132;                                   // world units
const S = HEIGHT / FIG_H;                             // world units per strip pixel
const ANIMS = {
  idle:   { src: 'assets/characters/zee/zee_idle_right.png',   frames: 48, fps: 12, loop: true },
  makeup: { src: 'assets/characters/zee/zee_makeup_right.png', frames: 83, fps: 10, loop: false },
  walk:   { src: 'assets/characters/zee/zee_walk_right.png',   frames: 24, fps: 12, loop: true },   // 8 hand-style key poses per step cycle (tools/walk-rig.ps1 -Keys): 3 cycles with one blink, 84.4 units per cycle, 12 fps -> 127 units/s, so the planted foot stays still
  run:    { src: 'assets/characters/zee/zee_run_right.png',    frames: 8,  fps: 14, loop: true },   // run cycle (tools/run-cycle.ps1): contact, down, push-off, airborne x2
  jump:   { src: 'assets/characters/zee/zee_jump_right.png',   frames: 9,  fps: 1,  loop: false },  // jump (tools/jump-reference.ps1 -> ChatGPT -> tools/run-cycle.ps1 -Dir sprites\zee\jump -Air 3,4,5,6 -Lift 0 -> tools/hair-match.ps1): frame picked by the jump phase, not by time
  // bridge: the last cell of the walk strip (guard lowering, feet half apart) shown briefly between the stance and the walk
  bridge: { src: 'assets/characters/zee/zee_walk_right.png',   frames: 1,  fps: 1,  loop: true, first: 24 },
};
const MAKEUP_AFTER = 5;                               // seconds of standing still before the makeup break
const SPEED = { x: 127, y: 80 };                     // walking speed (world units / s)
const BRIDGE = 0.12;                                  // seconds on the bridge pose when starting or stopping
// jump: crouch on the ground, launch, fly under gravity, land in a crouch and stand up. Height z is drawn above the
// floor shadow; she can still steer left/right in the air. Strip frames: 0 crouch, 1 take-off, 2 rising, 3 top,
// 4 falling, 5 reaching down, 6 landing crouch, 7 rising with fists coming up, 8 almost the guard stance -> idle frame 0.
const JUMP = { h: 62, up: 0.33, crouch: 0.09, takeoff: 0.07, land: 0.09, rise: 0.08, guard: 0.08 };
JUMP.v = 2 * JUMP.h / JUMP.up; JUMP.g = JUMP.v / JUMP.up;

export class Player {
  constructor(x, y) {
    this.x = x; this.y = y; this.face = 1;
    this.anim = 'idle'; this.t = 0; this.still = 0;
    this.img = {};
    this.ready = Promise.all(Object.entries(ANIMS).map(([k, a]) => new Promise((ok, bad) => {
      const im = new Image(); im.onload = () => ok(); im.onerror = () => bad(new Error(a.src)); im.src = a.src + '?v=202612031431'; this.img[k] = im; })));
  }
  frame() { if (this.anim === 'jump') return this.jf; const a = ANIMS[this.anim]; const f = Math.floor(this.t * a.fps); return a.loop ? f % a.frames : Math.min(f, a.frames - 1); }
  set(anim) { if (this.anim !== anim) { this.anim = anim; this.t = 0; } }
  update(dt, axis, run, bounds, jump = false) {
    const moving = Math.abs(axis.x) > 0.05 || Math.abs(axis.y) > 0.05;
    if (jump && !this.jp) { this.jp = 'crouch'; this.jt = 0; this.z = 0; this.vz = 0; this.jf = 0; this.anim = 'jump'; this.t = 0; this.still = 0; }
    if (this.jp) { this.updateJump(dt, axis, run, bounds); return; }
    if (moving) {
      const m = run ? 2 : 1;
      this.x += axis.x * SPEED.x * m * dt; this.y += axis.y * SPEED.y * m * dt;
      if (Math.abs(axis.x) > 0.05) this.face = axis.x > 0 ? 1 : -1;
      this.x = Math.max(bounds.x0, Math.min(bounds.x1, this.x));
      this.y = Math.max(CONFIG.floor.top + 6, Math.min(CONFIG.floor.bottom - 2, this.y));
      this.still = 0;
      const gait = run ? 'run' : 'walk';
      if (this.anim === 'idle' || this.anim === 'makeup') { this.set('bridge'); this.next = gait; }
      else if (this.anim === 'bridge') { this.next = gait; }
      else if (this.anim !== gait) {   // walk <-> run: same place in the step (both cycles start on a contact frame)
        const per = { walk: 8, run: 8 };   // frames per step cycle
        const f = Math.round(this.frame() % per[this.anim] / per[this.anim] * per[gait]) % per[gait]; this.anim = gait; this.t = f / ANIMS[gait].fps; }
    } else {
      if (this.anim === 'walk' || this.anim === 'run') { this.set('bridge'); this.next = 'idle'; }
      else if (this.anim === 'bridge' && this.next !== 'idle') { this.next = 'idle'; }
      this.still += dt;
    }
    this.t += dt;
    if (this.anim === 'bridge' && this.t >= BRIDGE) this.set(this.next);   // walk starts on its contact frame, idle on frame 0
    const a = ANIMS[this.anim];
    if (this.anim === 'idle' && this.still >= MAKEUP_AFTER) {
      // start the makeup only on idle frame 0 (= makeup frame 0), so there is no pop
      const f = Math.floor(this.t * a.fps) % a.frames;
      if (f === 0) { this.set('makeup'); this.still = -1e9; }
    } else if (this.anim === 'makeup' && this.t * a.fps >= a.frames) {
      this.set('idle'); this.still = 0;                // makeup's last frame leads into idle frame 0
    }
  }
  updateJump(dt, axis, run, bounds) {
    const air = this.jp === 'takeoff' || this.jp === 'air';
    if (air && Math.abs(axis.x) > 0.05) {          // steer in the air at the speed she took off with
      this.x = Math.max(bounds.x0, Math.min(bounds.x1, this.x + axis.x * SPEED.x * (run ? 2 : 1) * dt)); this.face = axis.x > 0 ? 1 : -1; }
    this.jt += dt;
    if (this.jp === 'crouch') { this.jf = 0; if (this.jt >= JUMP.crouch) { this.jp = 'takeoff'; this.jt = 0; this.vz = JUMP.v; } }
    if (air) {
      this.vz -= JUMP.g * dt; this.z = Math.max(0, this.z + this.vz * dt);
      if (this.jp === 'takeoff' && this.jt >= JUMP.takeoff) this.jp = 'air';
      const v = this.vz / JUMP.v;                     // 1 at launch, 0 at the top, -1 at landing speed
      this.jf = this.jp === 'takeoff' ? 1 : v > 0.35 ? 2 : v > -0.3 ? 3 : v > -0.7 ? 4 : 5;
      if (this.z <= 0 && this.vz < 0) { this.z = 0; this.vz = 0; this.jp = 'land'; this.jt = 0; }
    }
    if (this.jp === 'land') { this.jf = this.jt < JUMP.land ? 6 : this.jt < JUMP.land + JUMP.rise ? 7 : 8; if (this.jt >= JUMP.land + JUMP.rise + JUMP.guard) {
      this.jp = null; this.z = 0; const moving = Math.abs(axis.x) > 0.05 || Math.abs(axis.y) > 0.05;
      if (moving) { this.anim = run ? 'run' : 'walk'; this.t = 0; } else { this.anim = 'idle'; this.t = 0; this.still = 0; } } }   // frame 8 leads straight into idle frame 0
  }
  draw(ctx) {
    const im = this.img[this.anim]; if (!im || !im.complete) return;
    const f = this.frame() + (ANIMS[this.anim].first || 0);
    // soft floor shadow
    ctx.save(); ctx.translate(this.x, this.y); ctx.scale(1, 0.25);
    const g = ctx.createRadialGradient(0, 0, 0, 0, 0, 34); g.addColorStop(0, 'rgba(20,30,60,0.32)'); g.addColorStop(1, 'rgba(20,30,60,0)');
    ctx.fillStyle = g; ctx.beginPath(); ctx.arc(0, 0, 34, 0, Math.PI * 2); ctx.fill(); ctx.restore();
    ctx.save(); ctx.translate(this.x, this.y - (this.z || 0)); ctx.scale(this.face * S, S);
    ctx.imageSmoothingEnabled = true; ctx.imageSmoothingQuality = 'high';
    ctx.drawImage(im, f * CELL_W, 0, CELL_W, CELL_H, -CELL_W / 2, -FEET_Y, CELL_W, CELL_H);
    ctx.restore();
  }
}
