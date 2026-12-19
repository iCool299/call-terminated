// Character finishing effects drawn with the plain 2D canvas (they work on every phone):
//  FLOOR REFLECTION: the glossy tiles mirror each character under its feet. The mirror image fades out with the distance from the floor
//  (a jump lifts her away from her reflection), takes on a little of the floor's blue, and is cut into thin rows that waver by a
//  fraction of a pixel, like the reflection on real polished tiles.
//  RIM LIGHT: a thin warm edge on the side of the figure that faces the windows (room.light), brighter where the floor in the art is
//  sunlit. The edge is found by removing the figure shifted away from the light from the figure itself.
// Both work on the actor's current frame through actor.sprite() (player.js) and never change the art.
const cache = new Map();
// one canvas per effect and actor; rebuilt only when the shown frame (or what it depends on) changes, so at 60 fps most frames just
// reuse it (the animations run at 10-14 frames a second)
function scratch(key, w, h, state) {
  let c = cache.get(key);
  if (!c) { c = document.createElement('canvas'); cache.set(key, c); }
  if (c.state === state && c.width === w && c.height === h) return { c, fresh: false };
  if (c.width !== w || c.height !== h) { c.width = w; c.height = h; } else c.getContext('2d').clearRect(0, 0, w, h);
  c.state = state; return { c, fresh: true };
}

const REFL_LEN = 150;                                  // how far down the mirror image reaches before it is gone (strip pixels)
const ROW = 5;                                         // rows of the waver (strip pixels)

export function drawReflection(ctx, sp, strength, time) {
  if (!sp || strength <= 0) return;
  const zpx = sp.z / sp.s, len = REFL_LEN - zpx;      // her height above the floor, in strip pixels: the higher, the less is seen
  if (len <= 8) return;
  const { c, fresh } = scratch('refl' + (sp.id || ''), sp.cw, REFL_LEN, `${sp.im.src}|${sp.sx}|${Math.round(zpx)}`), x = c.getContext('2d');
  if (fresh) {
  // the cell upside down: row r of the canvas = the strip row r pixels above the feet (the reflection starts zpx below the floor line)
  x.save(); x.translate(0, -sp.oy); x.scale(1, -1); x.drawImage(sp.im, sp.sx, 0, sp.cw, sp.ch, 0, 0, sp.cw, sp.ch); x.restore();
  x.globalCompositeOperation = 'source-atop'; x.fillStyle = 'rgba(150,190,240,0.18)'; x.fillRect(0, 0, sp.cw, REFL_LEN);   // the floor's colour
  x.globalCompositeOperation = 'destination-in';
  const g = x.createLinearGradient(0, 0, 0, len);
  g.addColorStop(0, 'rgba(0,0,0,1)'); g.addColorStop(0.5, 'rgba(0,0,0,0.55)'); g.addColorStop(1, 'rgba(0,0,0,0)');
  x.fillStyle = g; x.fillRect(0, 0, sp.cw, REFL_LEN); x.globalCompositeOperation = 'source-over';
  }
  const fade = Math.max(0, 1 - zpx / REFL_LEN);
  ctx.save(); ctx.translate(sp.x, sp.y + sp.z); ctx.scale(sp.face * sp.s, sp.s);
  ctx.globalAlpha = Math.min(1, strength * 1.7) * fade; ctx.imageSmoothingEnabled = true; ctx.imageSmoothingQuality = 'high';
  for (let r = 0; r < len; r += ROW) {
    const h = Math.min(ROW, len - r), w = Math.sin(r * 0.21 + time * 2.6) * 0.5 * Math.min(1, r / 40);   // waver grows with distance
    ctx.drawImage(c, 0, r, sp.cw, h, sp.ox + w, r, sp.cw, h);
  }
  ctx.restore();
}

// light = room.light ({ rim:[r,g,b], rimAlpha, rimPx, lightX, lightY }), sun = 0..1 how sunlit the floor is where she stands
export function drawRim(ctx, sp, light, sun) {
  if (!sp || !light) return;
  const lx = (light.lightX || -1) * sp.face, r = light.rimPx || 3;        // the light's side in the strip's own (unmirrored) frame
  const { c, fresh } = scratch('rim' + (sp.id || ''), sp.cw, sp.ch, `${sp.im.src}|${sp.sx}|${lx}`), x = c.getContext('2d');
  if (fresh) {
  x.drawImage(sp.im, sp.sx, 0, sp.cw, sp.ch, 0, 0, sp.cw, sp.ch);
  x.globalCompositeOperation = 'source-in'; x.fillStyle = `rgb(${light.rim.join(',')})`; x.fillRect(0, 0, sp.cw, sp.ch);
  x.globalCompositeOperation = 'destination-out';
  x.drawImage(sp.im, sp.sx, 0, sp.cw, sp.ch, -lx * r, -(light.lightY || 0) * r, sp.cw, sp.ch);   // the figure moved away from the light
  x.globalCompositeOperation = 'source-over';
  }
  ctx.save(); ctx.translate(sp.x, sp.y - sp.z); ctx.scale(sp.face * sp.s, sp.s);
  ctx.globalCompositeOperation = 'screen'; ctx.globalAlpha = (light.rimAlpha || 0.5) * (0.45 + 0.55 * sun);
  ctx.imageSmoothingEnabled = true; ctx.imageSmoothingQuality = 'high';
  ctx.drawImage(c, sp.ox, sp.oy);
  ctx.restore();
}

// a flat-coloured copy of the frame (cached per frame and colour): used by the depth haze
function silhouette(key, sp, rgb) {
  const { c, fresh } = scratch(key + (sp.id || ''), sp.cw, sp.ch, `${sp.im.src}|${sp.sx}|${rgb}`);
  if (fresh) {
    const x = c.getContext('2d'); x.drawImage(sp.im, sp.sx, 0, sp.cw, sp.ch, 0, 0, sp.cw, sp.ch);
    x.globalCompositeOperation = 'source-in'; x.fillStyle = `rgb(${rgb})`; x.fillRect(0, 0, sp.cw, sp.ch); x.globalCompositeOperation = 'source-over';
  }
  return c;
}
function place(ctx, sp) { ctx.save(); ctx.translate(sp.x, sp.y - sp.z); ctx.scale(sp.face * sp.s, sp.s); ctx.imageSmoothingEnabled = true; ctx.imageSmoothingQuality = 'high'; }

// MOTION BLUR (on the character, the room stays sharp). Two parts, both scaled by amount 0..1 (level.js: how fast she moves plus how
// long the current string of hits is; standing still shows nothing):
//  smear: the current frame repeated a few times along the way she came, close together and fading, like a camera's shutter blur
//  frame blend: during attacks the previous 2 frames stay faintly visible, so fast limbs (a punch, a kick) leave a blur behind them
export function drawTrail(ctx, actor, sp, amount) {
  const h = actor._trail || (actor._trail = []);
  if (sp && (!h.length || h[h.length - 1].sx !== sp.sx || h[h.length - 1].im !== sp.im)) { h.push({ ...sp }); if (h.length > 3) h.shift(); }
  if (!sp || amount < 0.02) return;
  const vx = actor._v || 0, len = Math.min(46, vx * 0.075) * Math.min(1, amount * 1.4), dir = -Math.sign(sp.x - (actor._px === undefined ? sp.x : actor._px)) || -sp.face;
  actor._px = sp.x;
  if (len > 2) {
    const n = 7;
    for (let i = n; i >= 1; i--) {
      const g = { ...sp, x: sp.x + dir * len * i / n };
      place(ctx, g); ctx.globalAlpha = amount * 0.2 * (1 - i / (n + 1));
      ctx.drawImage(g.im, g.sx, 0, g.cw, g.ch, g.ox, g.oy, g.cw, g.ch); ctx.restore();
    }
  }
  if (actor.anim === 'combo') for (let i = 0; i < h.length - 1; i++) {       // the previous frames, at her current place
    const g = { ...h[i], x: sp.x, y: sp.y, z: sp.z, face: sp.face };
    place(ctx, g); ctx.globalAlpha = amount * (i === h.length - 2 ? 0.3 : 0.15);
    ctx.drawImage(g.im, g.sx, 0, g.cw, g.ch, g.ox, g.oy, g.cw, g.ch); ctx.restore();
  }
}

// DEPTH HAZE: a character further back in the floor band takes on a little of the room's cool air, so it is easy to read who is in
// front. depth 0 = the front of the floor, 1 = the back wall
export function drawDepth(ctx, sp, depth) {
  if (!sp || depth <= 0.02) return;
  const c = silhouette('haze', sp, '178,200,236');
  place(ctx, sp); ctx.globalAlpha = 0.2 * depth; ctx.drawImage(c, sp.ox, sp.oy); ctx.restore();
}
