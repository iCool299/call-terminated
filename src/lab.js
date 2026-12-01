// TEST MODE (the animation lab): control any character and watch every animation, drawn by the same code the game uses.
// Walk with WASD / arrows (hold Shift to run); J punch, K kick; or press any animation button. Nothing here changes the fight.
//   . and ,   step one frame forward / back (pauses)      F  flip left / right      G  size guide on / off
import { CONFIG } from './config.js?v=202612020022';
import { frameAt } from './assets.js?v=202612020022';
import { Enemy, ENEMY_IDS } from './enemy.js?v=202612020022';
import { Zee } from './zee.js?v=202612020022';

const NAMES = { zee: 'Zee', navy: 'Navy', polo: 'Polo', plum: 'Plum', cream: 'Cream', fighter: 'Fighter', gangly: 'Gangly', sporty: 'Sporty', curvy: 'Curvy' };
const VIEWS = ['side', 'front', 'back'];
const baseOf = (n) => n.replace(/_(front|back)$/, '');
const GAIT = /^(walk|run)$/;

export class Lab {
  constructor({ loadChar, zeeChar, input, bounds, onExit }) {
    this.loadChar = loadChar; this.zeeChar = zeeChar; this.input = input; this.bounds = bounds; this.onExit = onExit;
    this.active = false; this.id = 'zee'; this.actor = null; this.x = 330; this.y = (CONFIG.floor.top + CONFIG.floor.bottom) / 2 + 20;
    this.view = 'side'; this.face = 1; this.base = 'idle'; this.manual = false; this.paused = false; this.speed = 1; this.loop = true; this.guide = true;
    this.t = 0; this.holdT = 0; this.stride = 0; this.heights = new Map(); this.token = 0;
    this._buildPanel();
    addEventListener('keydown', (e) => {
      if (!this.active) return;
      const k = e.key.toLowerCase();
      if (k === 'k') this.play('kick', false);
      else if (k === '.') this.step(1);
      else if (k === ',') this.step(-1);
      else if (k === 'f') this.face = -this.face;
      else if (k === 'g') this.guide = !this.guide;
      this._sync();
    });
  }

  async enter(id = this.id) { this.active = true; this.panel.hidden = false; document.body.classList.add('lab'); await this.select(id); }
  exit() { this.active = false; this.panel.hidden = true; document.body.classList.remove('lab'); this.onExit(); }

  async select(id) {
    const token = ++this.token;
    const ch = id === 'zee' ? this.zeeChar : await this.loadChar(id);
    if (token !== this.token) return;                                  // a later click won
    this.id = id;
    if (id === 'zee') this.actor = new Zee(ch, this.x, this.y);
    else { this.actor = new Enemy(id, ch, this.x, this.y); this.actor.speed = CONFIG.enemy.walkSpeed * this.actor.style.speed; }
    this.character = ch; this.manual = false; this.paused = false; this.stride = 0; this.moving = false;
    this._set('idle');
    this._buildAnimButtons(); this._sync();
  }

  // the animation that really shows for a move in the current view (side art is the fallback, and the panel says so)
  _clip(base) { const n = base + '_' + this.view; return this.view !== 'side' && this.character.anims[n] ? n : base; }
  get missing() { return this.view !== 'side' && !this.character.anims[this.base + '_' + this.view]; }
  get anim() { return this.character.anims[this._clip(this.base)]; }
  get frame() { return frameAt(this.anim, this.t); }

  _set(base) { if (!this.character.anims[base]) return false; this.base = base; this.t = 0; this.holdT = 0; return true; }

  // play a move from a button / key. stay = keep showing it (walk and run then play on the spot, like a treadmill)
  play(base, stay = true) {
    if (!this.character) return;
    if (!this.character.anims[base] && !(base === 'punch' && this.character.anims.punch_1)) return;
    if (base === 'punch' && !this.character.anims.punch) base = 'punch_1';
    this.paused = false; this.manual = stay; this._set(base); this._sync();
  }

  setView(v) { this.view = v; this.t = 0; this._sync(); }

  step(d) {
    this.paused = true;
    const a = this.anim, f = (this.frame + d + a.frames) % a.frames;
    this.t = a.pingpong ? f / a.fps + 1e-4 : a.starts[f] + 1e-4;
    this._sync();
  }

  update(dt) {
    if (!this.actor) { this.input.consume(); return; }
    for (const act of this.input.consume()) {
      if (act === 'light') this.play(this.base === 'punch_1' ? 'punch_2' : this.base === 'punch_2' ? 'punch_3' : 'punch', false);
      else if (act === 'dodge') this.play('dodge', false);
    }
    const a = this.input.axis, moving = this.input.moving, ch = this.character;
    const oneShot = !this.anim.loop && !GAIT.test(this.base) && this.base !== 'idle';
    if (moving && !(oneShot && !this.manual && this.t < this.anim.duration)) {
      const ax = Math.abs(a.x), ay = Math.abs(a.y), was = this.view;
      if (this.view === 'side') { if (ay > 0.2 && ay > ax * 1.4) this.view = a.y > 0 ? 'front' : 'back'; }
      else if (ax > 0.2 && ax > ay) this.view = 'side';
      else if (ay > 0.2) this.view = a.y > 0 ? 'front' : 'back';
      if (ax > 0.05) this.face = a.x > 0 ? 1 : -1;
      const hasRun = !!ch.anims.run, want = this.input.run && hasRun ? 'run' : 'walk';
      if (this.base !== want || !this.moving || was !== this.view) { this._set(want); this.moving = true; }
      const v = this._velocity(this.input.run);
      this.x += a.x * v * dt; this.y += a.y * v * CONFIG.zee.depthSpeedFactor * dt;
      const b = this.bounds;
      this.x = Math.max(b.minX, Math.min(b.maxX, this.x)); this.y = Math.max(b.minY, Math.min(b.maxY, this.y));
      this.manual = false; this.paused = false;
      this._advance(dt, v);
      this._sync();
      return;
    }
    if (this.moving) { this.moving = false; if (GAIT.test(this.base)) { this._set('idle'); this._sync(); } }
    if (this.paused) return;
    this._advance(dt * this.speed, this._velocity(this.base === 'run'));
    if (oneShot && this.t >= this.anim.duration) {                     // a one-time move: rest on the last frame, then repeat it or go back to idle
      this.holdT += dt;
      if (this.holdT > 0.6) { if (this.manual && this.loop) { this.t = 0; this.holdT = 0; } else if (!this.manual) { this._set('idle'); this._sync(); } }
    }
    this._sync();
  }

  _velocity(running) {
    if (this.id === 'zee') return running ? CONFIG.zee.runSpeed : CONFIG.zee.walkSpeed;
    return this.actor.speed * (running && this.character.anims.run ? 1.9 : 1);
  }

  // enemies' walk / run loops are driven by the distance covered (as in the fight), everything else by time
  _advance(dt, v) {
    if (this.id !== 'zee' && GAIT.test(this.base)) {
      const len = this.actor.stepLen * this.anim.steps * (this.base === 'run' ? 1.7 : 1);
      this.stride = (this.stride + v * dt / len) % 1; this.t = this.stride * this.anim.duration;
    } else {
      const rate = this.id !== 'zee' && this.base === 'idle' ? (this.actor.style.idle || 1) : 1;
      this.t += dt * rate;
      if (this.anim.loop && !this.anim.pingpong && this.t >= this.anim.duration) this.t -= this.anim.duration;
    }
  }

  // standing height of a frame as drawn, in game units (top of the highest pixel to the lowest)
  _height(anim, frame) {
    const key = this.id + ':' + anim.name + ':' + frame;
    let h = this.heights.get(key);
    if (h !== undefined) return h;
    const { cw, ch, scale } = this.character, c = document.createElement('canvas'); c.width = cw; c.height = ch;
    const g = c.getContext('2d', { willReadFrequently: true }), i = anim.from + frame;
    g.drawImage(anim.img, (i % anim.cols) * cw, Math.floor(i / anim.cols) * ch, cw, ch, 0, 0, cw, ch);
    const d = g.getImageData(0, 0, cw, ch).data;
    let top = -1, bot = -1;
    for (let y = 0; y < ch; y++) for (let x = 0; x < cw; x++) if (d[(y * cw + x) * 4 + 3] > 128) { if (top < 0) top = y; bot = y; break; }
    h = Math.round((bot - top + 1) * scale);
    this.heights.set(key, h);
    return h;
  }

  get focusX() { return this.x; }

  draw(ctx) {
    const act = this.actor;
    if (!act) return;
    const anim = this.anim, flat = /_(front|back)$/.test(anim.name), face = flat ? 1 : this.face;
    if (this.guide) {                                                 // floor line + the height of the side idle: the size every standing pose should keep
      const h = this._height(this.character.anims.idle, 0);
      ctx.save(); ctx.lineWidth = 1; ctx.setLineDash([5, 4]);
      for (const [yy, col] of [[this.y, '#10101a'], [this.y - h, '#e0337a']]) { ctx.strokeStyle = col; ctx.beginPath(); ctx.moveTo(this.x - 110, yy); ctx.lineTo(this.x + 110, yy); ctx.stroke(); }
      ctx.restore();
    }
    const common = { x: this.x, y: this.y, px: this.x, py: this.y, face, anim, animName: anim.name, t: this.t, flash: 0 };
    if (this.id === 'zee') Object.assign(act, common, { z: 0, pz: 0, state: 'idle', blur: 0, xfade: null, smear: null, invuln: 0 });
    else {
      const lying = ['knockdown', 'defeat'].includes(this.base);
      Object.assign(act, common, { state: lying ? 'down' : GAIT.test(this.base) ? 'walk' : 'idle', base: this.base, view: this.view, stride: this.stride,
        leanK: GAIT.test(this.base) ? 1 : 0, tellT: 0, barT: 0, holdingZee: false });
    }
    act.draw(ctx, 1);
  }

  // ---------- panel ----------
  _button(parent, label, onClick, cls = '') {
    const b = document.createElement('button');
    b.className = 'ui ' + cls; b.textContent = label; b.tabIndex = -1;
    b.addEventListener('pointerdown', (e) => { e.preventDefault(); onClick(); });          // never takes focus, so Space / Enter stay game keys
    parent.appendChild(b);
    return b;
  }

  _row(title) {
    const row = document.createElement('div'); row.className = 'lab-row';
    if (title) { const s = document.createElement('span'); s.textContent = title; row.appendChild(s); }
    this.panel.appendChild(row);
    return row;
  }

  _buildPanel() {
    const p = this.panel = document.createElement('div'); p.id = 'lab-panel'; p.hidden = true; document.body.appendChild(p);
    const who = this._row('Character');
    this.charButtons = ['zee', ...ENEMY_IDS].map((id) => [id, this._button(who, NAMES[id], () => this.select(id))]);
    const views = this._row('Side shown');
    this.viewButtons = VIEWS.map((v) => [v, this._button(views, v, () => this.setView(v))]);
    this._button(views, 'flip (F)', () => { this.face = -this.face; });
    this.animRow = this._row('Animation');
    const play = this._row('Playback');
    this.pauseBtn = this._button(play, 'pause', () => { this.paused = !this.paused; this._sync(); });
    this._button(play, '< frame', () => this.step(-1));
    this._button(play, 'frame >', () => this.step(1));
    this.speedButtons = [1, 0.5, 0.25].map((s) => [s, this._button(play, s + 'x', () => { this.speed = s; this._sync(); })]);
    this.loopBtn = this._button(play, 'repeat', () => { this.loop = !this.loop; this._sync(); });
    this._button(play, 'size guide (G)', () => { this.guide = !this.guide; });
    this._button(play, 'exit test mode', () => this.exit(), 'lab-exit');
    this.info = document.createElement('div'); this.info.id = 'lab-info'; p.appendChild(this.info);
  }

  _buildAnimButtons() {
    this.animRow.querySelectorAll('button').forEach((b) => b.remove());
    const bases = [...new Set(Object.keys(this.character.anims).map(baseOf))];
    this.animButtons = bases.map((n) => [n, this._button(this.animRow, n, () => this.play(n, true))]);
  }

  _sync() {
    if (!this.character || !this.animButtons) return;
    const mark = (list, cur) => { for (const [k, b] of list) b.classList.toggle('sel', k === cur); };
    mark(this.charButtons, this.id); mark(this.viewButtons, this.view); mark(this.animButtons, this.base); mark(this.speedButtons, this.speed);
    this.loopBtn.classList.toggle('sel', this.loop); this.pauseBtn.classList.toggle('sel', this.paused);
    const has = (b, v) => v === 'side' || !!this.character.anims[b + '_' + v];
    for (const [n, b] of this.animButtons) b.classList.toggle('noart', !has(n, this.view));
    const a = this.anim, f = this.frame;
    const art = VIEWS.map((v) => `${v}: ${has(this.base, v) ? 'yes' : 'NO'}`).join('   ');
    const noRun = this.character.anims.run ? '' : '  |  no run art yet (Shift just walks)';
    const text = `${NAMES[this.id]}  |  ${a.name}  frame ${f + 1}/${a.frames}  |  height ${this._height(a, f)} (side idle ${this._height(this.character.anims.idle, 0)})\n`
      + `art for "${this.base}" -> ${art}${noRun}` + (this.missing ? `\nNo ${this.view} art for this move: showing the side version.` : '');
    if (this.info.textContent !== text) this.info.textContent = text;
  }
}
