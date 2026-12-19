// Zee, the player. Side-view art faces right; facing left draws it mirrored.
// Strips: one row of 300x320 cells, feet at y 308 in the cell, legs centred on x 150 (made by tools/idle-breath.ps1 and
// tools/makeup-strip.ps1). The figure is 267 px tall in the strip and 132 world units tall in the game.
// States so far: idle (loops), makeup (after 5 s of idle; its first and last frames are idle frame 0, so the switch is seamless).
// walk (tools/walk-rig.ps1 -Keys): 8 clear poses per step (contact, down, passing, up for each leg) like hand-animated
// sprites, body moving in whole pixels, hand-drawn arms, a blink. Starting and stopping pass through a bridge pose (guard lowering,
// feet half apart) so stance -> walk and walk -> stance never pop; walk starts on its contact frame, idle on frame 0.
// run (tools/run-reference.ps1 -> ChatGPT -> tools/run-cycle.ps1): an 8-frame run cycle drawn by ChatGPT over a pose
// reference (contact, down, push-off, airborne, both legs), used as drawn: one scale, feet on the floor, hair recoloured to the master colours (tools/hair-match.ps1). Shift runs; walk <-> run switch on the next frame.
import { CONFIG } from './config.js?v=202612191900';

const CELL_W = 300, CELL_H = 320, FEET_Y = 308, FIG_H = 267.3;
const SIZE = 1.3;                                     // her size vs the office (1.3 = about 80% of a door's height); the art is only scaled, never redrawn
const HEIGHT = 132 * SIZE;                            // world units
const S = HEIGHT / FIG_H;                             // world units per strip pixel
const ANIMS = {
  idle:   { src: 'assets/characters/zee/zee_idle_right.png',   frames: 48, fps: 12, loop: true },
  makeup: { src: 'assets/characters/zee/zee_makeup_right.png', frames: 83, fps: 10, loop: false },
  walk:   { src: 'assets/characters/zee/zee_walk_right.png',   frames: 24, fps: 12, loop: true },   // 8 hand-style key poses per step cycle (tools/walk-rig.ps1 -Keys): 3 cycles with one blink, 84.4 units per cycle, 12 fps -> 127 units/s, so the planted foot stays still
  run:    { src: 'assets/characters/zee/zee_run_right.png',    frames: 8,  fps: 14, loop: true },   // run cycle (tools/run-build.ps1, sprites/zee/run7): one ChatGPT run sheet drawn from idle (top row: contact, down, passing, flight) plus single-frame arm edits (fresh chat each) so the arms swing: near arm back, back, passing, forward, forward, forward, passing, back; ONE uniform scale for all frames (head tops 52-57 vs idle 57), flight frames 4 and 8 off the floor; frame 3/7 (p_pass) re-edited so only one fist shows; colour pipeline to idle
  jump:   { src: 'assets/characters/zee/zee_jump_right.png',   frames: 4,  fps: 1,  loop: false },  // jump from idle (sprites/zee/jump2: ChatGPT edits of idle -> edit-frame -> hair-match -> part-match): frame picked by the jump phase, not by time
  roll:   { src: 'assets/characters/zee/zee_roll_right.png',   frames: 8,  fps: 1,  loop: false },  // dodge roll (tools/roll-reference.ps1 -> ChatGPT -> tools/run-cycle.ps1 -CenterBox -> tools/hair-match.ps1 -Full 3,4,5): frame picked by roll time
  combo:  { src: 'assets/characters/zee/zee_combo_right.png', frames: 29, fps: 1, loop: false },  // combos (power punch 24-28 (sprites/zee/power: one 4-frame ChatGPT sheet from idle_edit_base.png, top row cut to q_* canvases, tools/run-build.ps1 -Height 255, head tops 52-54 vs idle 56): coil (twisted away, rear fist behind the hip, lead hand open and aiming), full charge (tighter coil, held), step in (front knee up, rear fist at the chest), impact (rear arm straight across the chest, lead fist tucked, back heel up), guard = idle frame 0; run attack 16-20 (sprites/zee/dash, tools/run-build.ps1 at the run's scale so she is as tall as idle): two run frames as wind-up and smear, held dash punch, punching arm pulling back (ChatGPT edits of run frame c0), guard = idle frame 0; jump kick 21-23: tuck, snap, held kick, drawn in a fresh ChatGPT chat from idle_edit_base.png so her look stays exact), jab/cross/uppercut/kick redrawn from idle (sprites/zee/redo/f; edit-frame -Scale 1.04) then the colour pipeline; guard frames 2, 6, 10, 20, 28 are idle frame 0 so every move ends at full height, posed the beat 'em up way: wind-up, smear, held hit, recover. jab 0-2 (smear, hit, recover), cross 3-6 (wind-up, smear, hit, recover), uppercut 7-10 (crouch, smear, hit, recover), kick 11-15 (wind-up, knee snap, smear, hit, landing)
  // hurt (sprites/zee/redo/h, ChatGPT edits of idle_edit_base.png -> tools/edit-frame.ps1 -CellW 400 -> colour pipeline; frame 9 = idle frame 0):
  // 400 px cells so lying down fits. hit 0 impact, 1 flinch, 2 recover; knockdown 3 knocked back, 4 falling, 5 lands, 6 lying, 7 sits up, 8 kneels, 9 rising -> idle frame 0
  hurt:   { src: 'assets/characters/zee/zee_hurt_right.png',   frames: 10,  fps: 1,  loop: false, w: 400 },
  // bridge: the last cell of the walk strip (guard lowering, feet half apart) shown briefly between the stance and the walk
  bridge: { src: 'assets/characters/zee/zee_walk_right.png',   frames: 1,  fps: 1,  loop: true, first: 24 },
};
const MAKEUP_AFTER = 5;                               // seconds of standing still before the makeup break
const SPEED = { x: 127 * SIZE, y: 80 * SIZE };   // scaled with her size so the planted foot stays still;                     // walking speed (world units / s)
const BRIDGE = 0.12;                                  // seconds on the bridge pose when starting or stopping
// jump: crouch on the ground, launch, fly under gravity, land in a crouch and stand up. Height z is drawn above the
// floor shadow; she can still steer left/right in the air. Strip frames: 0 crouch, 1 take-off, 2 rising, 3 top,
// 4 falling, 5 reaching down, 6 landing crouch, 7 rising with fists coming up, 8 almost the guard stance -> idle frame 0.
const JUMP = { h: 62 * SIZE, up: 0.33, crouch: 0, takeoff: 0.06, land: 0.05 };   // no crouch: she leaves the ground from idle. frames 0 take-off, 1 rising, 2 top, 3 falling/landing
JUMP.v = 2 * JUMP.h / JUMP.up; JUMP.g = JUMP.v / JUMP.up;
// dodge roll: seconds on each frame (crouch, dive, roll x3, feet land, rising, almost guard -> idle frame 0) and how far
// she travels on it (world units, forward); 0.55 s and 120 units in all.
// combo A: each hit = strip frames, seconds on each, and a small step forward (world units) spread over the hit.
// Pressing attack again during a hit chains the next one when it ends; otherwise she steps back to idle through the hit's
// exit in-between (the punch stance is wider and lower than the idle guard, so it never pops).
const COMBO = [
  { f: [0, 1, 2], t: [0.04, 0.11, 0.06], imp: 1, step: 3, exit: [] },          // jab: no wind-up, smear, held hit
  { f: [3, 4, 5, 6], t: [0.08, 0.04, 0.13, 0.07], imp: 5, step: 9, exit: [] },  // cross: wind-up, smear, held hit, recover
  { f: [7, 8, 9, 10], t: [0.09, 0.04, 0.15, 0.08], imp: 9, step: 7, exit: [] }, // uppercut to the chin: crouch, smear, held hit, recover
];
// the near-leg roundhouse kick: the 4th hit of the chain (see CHAIN)
const KICK = { f: [11, 12, 13, 14, 15], t: [0.07, 0.05, 0.04, 0.16, 0.08], imp: 14, step: 6, exit: [] };  // wind-up, knee snap, smear, held roundhouse, landing
// ONE BUTTON: every attack press during a hit queues the next move of the chain, jab -> cross -> uppercut -> roundhouse kick -> jab ... with
// no pause, so a long string of hits flows on for as long as the player keeps pressing (K does the same as J). After the dash punch or
// the power punch the chain carries on from the jab. this.streak counts the hits in a row (main.js turns it into motion blur).
const CHAIN = [COMBO[0], COMBO[1], COMBO[2], KICK];
// run attack: J while running = a lunging dash punch that carries her run forward (no chain after it)
const RUNATK = { f: [16, 17, 18, 19, 20], t: [0.05, 0.05, 0.16, 0.08, 0.08], imp: 18, step: 60, exit: [] };
// air attack: J or K in the air = flying jump kick (tuck, snap, then the kick held until she lands; landing uses the jump frames)
const AIRK = { f: [21, 22, 23], t: [0.05, 0.05] };
// power punch ("coiled spring"): a J press from the guard waits up to CHARGE.tap s: let go = the normal jab (starts on
// release), still held = she coils (cell 24 for CHARGE.coilT s), then holds the charge pose (cell 25) for as long as J is
// held (up to CHARGE.max s), trembling and glowing more as the charge builds (draw()), with one white flash when it is full
// (CHARGE.full s); release = big step in (front knee up, fist at the chest), held impact with a strong shake, then idle frame 0
const CHARGE = { coil: 24, f: 25, coilT: 0.1, tap: 0.14, full: 0.8, max: 1.5 };
const POWER = { f: [26, 27, 28], t: [0.07, 0.26, 0.12], imp: 27, step: 26, exit: [], shake: 0.28 };
// getting hurt: f = hurt strip frame, t = seconds on it, d = how far she is pushed back (world units, before SIZE), z = height of the arc
const HURT = { f: [0, 1, 2], t: [0.06, 0.16, 0.12], d: [6, 8, 2] };
const KNOCK = { f: [3, 4, 5, 6, 7, 8, 9], t: [0.16, 0.2, 0.1, 0.45, 0.18, 0.16, 0.12], d: [30, 38, 10, 0, 0, 0, 0], z: 34 };   // z arc over frames 0-1, lands on 2
const COMBO_EXIT = 0.045;                             // seconds on each exit in-between
const ROLL = { t: [0.06, 0.06, 0.07, 0.07, 0.07, 0.07, 0.08, 0.07], d: [4, 26, 26, 24, 20, 12, 6, 2] };

export class Player {
  constructor(x, y) {
    this.x = x; this.y = y; this.face = 1;
    this.anim = 'idle'; this.t = 0; this.still = 0;
    this.maxHp = 100; this.hp = 100;                 // health (no game over yet: the test hits H / G stop at 1)
    this.img = {};
    this.ready = Promise.all(Object.entries(ANIMS).map(([k, a]) => new Promise((ok, bad) => {
      const im = new Image(); im.onload = () => ok(); im.onerror = () => bad(new Error(a.src)); im.src = a.src + '?v=202612191900'; this.img[k] = im; })));
  }
  frame() { if (this.anim === 'hurt') return this.hf; if (this.anim === 'jump') return this.jf; if (this.anim === 'roll') return this.rf; if (this.anim === 'combo') return this.cf; const a = ANIMS[this.anim]; const f = Math.floor(this.t * a.fps); return a.loop ? f % a.frames : Math.min(f, a.frames - 1); }
  set(anim) { if (this.anim !== anim) { this.anim = anim; this.t = 0; } }
  update(dt, axis, run, bounds, jump = false, roll = false, attack = false, held = false) {
    this.held = held;                              // J still down (power punch charge)
    if (this.flash > 0) this.flash -= dt;         // full-charge white flash (draw())
    if (this.hs) { this.updateHurt(dt, bounds); return; }   // hurt: no control until she is back in her guard
    const moving = Math.abs(axis.x) > 0.05 || Math.abs(axis.y) > 0.05;
    if (this.pendJ !== undefined) {               // J pressed: tap (jab) or hold (power charge)?
      this.pendJ += dt; if (roll || jump) this.pendJ = undefined;
      else if (!held) { this.pendJ = undefined; this.startCombo(axis, bounds, 'punch'); return; }
      else if (this.pendJ >= CHARGE.tap) { this.pendJ = undefined; this.attacking = true; this.anim = 'combo'; this.t = 0; this.still = 0; this.queued = []; this.h = COMBO[0]; this.charging = 0; this.cf = CHARGE.coil; return; }
      else return; }
    if (this.attacking) {
      if (attack && this.queued.length < 1) this.queued.push(attack);    // one press is buffered: each press = one more hit, so letting go ends the chain right away
      if (roll) { this.attacking = false; this.exitT = undefined; this.charging = undefined; }        // a roll cancels the punch
      else { this.updateCombo(dt, bounds); return; } }
    else if (attack && !this.jp && !this.rolling) {
      if (attack === 'punch' && this.anim !== 'run' && held) { if (Math.abs(axis.x) > 0.05) this.face = axis.x > 0 ? 1 : -1; this.pendJ = 0; return; }
      this.startCombo(axis, bounds, attack); return; }
    if (roll && !this.jp && !this.rolling) {      // roll the way she is pushed, else the way she faces
      if (Math.abs(axis.x) > 0.05) this.face = axis.x > 0 ? 1 : -1;
      this.rolling = true; this.rt = 0; this.rf = 0; this.anim = 'roll'; this.t = 0; this.still = 0; }
    if (this.rolling) { this.updateRoll(dt, bounds); return; }
    if (jump && !this.jp) { this.jp = 'crouch'; this.jt = 0; this.z = 0; this.vz = 0; this.jf = 0; this.anim = 'jump'; this.t = 0; this.still = 0; }
    if (attack && (this.jp === 'takeoff' || this.jp === 'air') && this.ak === undefined) this.ak = 0;   // one air kick per jump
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
  // hit from the front (dir = side the hit comes from: 1 right, -1 left); heavy = knocked down
  hurt(heavy = false, dir = this.face) {
    this.hp = Math.max(1, this.hp - (heavy ? 25 : 10));
    if (this.hs === KNOCK) return;                 // already going down
    this.face = dir; this.hs = heavy ? KNOCK : HURT; this.ht = 0; this.hf = this.hs.f[0];
    this.attacking = false; this.exitT = undefined; this.charging = undefined; this.pendJ = undefined; this.streak = 0;
    this.rolling = false; this.jp = null; this.ak = undefined; this.akf = undefined; this.z = 0;
    this.anim = 'hurt'; this.t = 0; this.still = 0; this.shake = heavy ? 0.18 : 0.1;
  }
  updateHurt(dt, bounds) {
    const h = this.hs; this.ht += dt; let t = this.ht, k = 0;
    while (k < h.t.length && t >= h.t[k]) { t -= h.t[k]; k++; }
    if (k >= h.t.length) { this.hs = null; this.z = 0; this.anim = 'idle'; this.t = 0; this.still = 0; return; }   // last frame leads into idle frame 0
    this.hf = h.f[k];
    this.x = Math.max(bounds.x0, Math.min(bounds.x1, this.x - this.face * h.d[k] * SIZE / h.t[k] * dt));
    const T = h.t[0] + h.t[1], a = (k ? h.t[0] : 0) + t;
    this.z = h.z && k < 2 ? h.z * SIZE * 4 * (a / T) * (1 - a / T) : 0;   // knocked up in an arc over the first two frames, lands on the third
  }
  startCombo(axis, bounds, attack) {             // first hit: the jab, or the dash punch out of a run
    if (Math.abs(axis.x) > 0.05) this.face = axis.x > 0 ? 1 : -1;
    const dash = this.anim === 'run'; this.attacking = true; this.hit = dash ? -1 : 0; this.streak = 1; this.ct = 0; this.queued = []; this.key0 = attack; this.h = dash ? RUNATK : COMBO[0]; this.cf = this.h.f[0]; this.anim = 'combo'; this.t = 0; this.still = 0;
    this.updateCombo(0, bounds);
  }
  updateCombo(dt, bounds) {
    if (this.charging !== undefined) {             // power punch: hold to charge, release to punch
      if (this.held && this.charging < CHARGE.max) { const c0 = this.charging; this.charging += dt; this.cf = this.charging < CHARGE.coilT ? CHARGE.coil : CHARGE.f; if (c0 < CHARGE.full && this.charging >= CHARGE.full) this.flash = 0.12; return; }
      this.charging = undefined; this.h = POWER; this.hit = -1; this.streak = (this.streak || 0) + 1; this.ct = 0; this.queued = []; this.cf = POWER.f[0];   // released: punch
      return; }
    if (this.exitT !== undefined) {                 // stepping back to the guard
      this.exitT += dt; const k = Math.floor(this.exitT / COMBO_EXIT), ex = this.h.exit; if (k < ex.length) this.cf = ex[k]; else { this.exitT = undefined; this.attacking = false; this.anim = 'idle'; this.t = 0; this.still = 0; }
      return; }
    const h = this.h, total = h.t.reduce((a, b) => a + b, 0);
    this.ct += dt; let t = this.ct, k = 0;
    while (k < h.t.length && t >= h.t[k]) { t -= h.t[k]; k++; }
    this.x = Math.max(bounds.x0, Math.min(bounds.x1, this.x + this.face * h.step * SIZE / total * dt));
    if (k >= h.t.length) {                         // hit finished: chain or back to the guard
      if (this.queued.length) { this.queued.shift(); this.hit = (this.hit + 1) % CHAIN.length; this.ct = 0; this.h = CHAIN[this.hit]; this.cf = this.h.f[0]; this.streak++; }
      else if (h.exit.length) { this.exitT = 0; this.cf = h.exit[0]; } else { this.attacking = false; this.anim = 'idle'; this.t = 0; this.still = 0; this.streak = 0; }
      return; }
    if (h.f[k] === h.imp && this.cf !== h.imp) { this.shake = h.shake || 0.12; }   // impact: screen shake (main.js)
    this.cf = h.f[k];
  }
  updateRoll(dt, bounds) {
    this.rt += dt; let t = this.rt, f = 0;
    while (f < ROLL.t.length && t >= ROLL.t[f]) { t -= ROLL.t[f]; f++; }
    if (f >= ROLL.t.length) { this.rolling = false; this.anim = 'idle'; this.t = 0; this.still = 0; return; }   // frame 7 leads into idle frame 0
    this.rf = f;
    this.x = Math.max(bounds.x0, Math.min(bounds.x1, this.x + this.face * ROLL.d[f] * SIZE / ROLL.t[f] * dt));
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
      this.jf = this.jp === 'takeoff' || v > 0.55 ? 0 : v > 0.2 ? 1 : v > -0.35 ? 2 : 3;
      if (this.ak !== undefined) { this.ak += dt; const k = this.ak < AIRK.t[0] ? 0 : this.ak < AIRK.t[0] + AIRK.t[1] ? 1 : 2; if (k === 2 && this.akf !== 2) this.shake = 0.12; this.akf = k; }
      if (this.z <= 0 && this.vz < 0) { this.z = 0; this.vz = 0; this.jp = 'land'; this.jt = 0; this.ak = undefined; this.akf = undefined; }
    }
    if (this.jp === 'land') { this.jf = 3; if (this.jt >= JUMP.land) {
      this.jp = null; this.z = 0; const moving = Math.abs(axis.x) > 0.05 || Math.abs(axis.y) > 0.05;
      if (moving) { this.anim = run ? 'run' : 'walk'; this.t = 0; } else { this.anim = 'idle'; this.t = 0; this.still = 0; } } }   // landing frame leads straight into idle frame 0
  }
  // the frame being shown, for the floor reflection and the rim light (fx.js): image, source cell, where the feet are, scale and facing
  sprite() {
    const air = this.anim === 'jump' && this.akf !== undefined;   // jump kick: drawn from the combo strip
    const im = this.img[air ? 'combo' : this.anim]; if (!im || !im.complete) return null;
    const f = air ? AIRK.f[this.akf] : this.frame() + (ANIMS[this.anim].first || 0);
    const cw = (!air && ANIMS[this.anim].w) || CELL_W;   // the hurt strip has wider cells
    const ch = this.anim === 'combo' && this.charging !== undefined && this.charging >= CHARGE.coilT ? Math.min(1, this.charging / CHARGE.full) : 0;   // charge level 0..1
    const dx = ch ? (Math.sin(this.charging * 95) > 0 ? 1 : -1) * (0.6 + 1.6 * ch) : 0;   // tremble, stronger as the charge builds
    const glow = ch * 0.22 * (0.65 + 0.35 * Math.sin(this.charging * 16)) + (this.flash > 0 ? 0.75 * this.flash / 0.12 : 0);
    return { im, sx: f * cw, cw, ch: CELL_H, ox: -cw / 2 + dx, oy: -FEET_Y, face: this.face, s: S, x: this.x, y: this.y, z: this.z || 0, glow, charge: ch };
  }
  draw(ctx) {
    const sp = this.sprite(); if (!sp) return;
    // soft floor shadow (the window light comes from the left, so it lies a little to her right)
    ctx.save(); ctx.translate(this.x + 4 * SIZE, this.y); ctx.scale(1.12, 0.25);
    const g = ctx.createRadialGradient(0, 0, 0, 0, 0, 34 * SIZE); g.addColorStop(0, 'rgba(20,30,60,0.32)'); g.addColorStop(1, 'rgba(20,30,60,0)');
    ctx.fillStyle = g; ctx.beginPath(); ctx.arc(0, 0, 34 * SIZE, 0, Math.PI * 2); ctx.fill(); ctx.restore();
    ctx.save(); ctx.translate(this.x, this.y - sp.z); ctx.scale(this.face * S, S);
    ctx.imageSmoothingEnabled = true; ctx.imageSmoothingQuality = 'high';
    ctx.drawImage(sp.im, sp.sx, 0, sp.cw, CELL_H, sp.ox, -FEET_Y, sp.cw, CELL_H);
    if (sp.glow > 0.01) { ctx.globalCompositeOperation = 'lighter'; ctx.globalAlpha = Math.min(1, sp.glow); ctx.drawImage(sp.im, sp.sx, 0, sp.cw, CELL_H, sp.ox, -FEET_Y, sp.cw, CELL_H); }   // power glow: the sprite added onto itself
    ctx.restore();
  }
}