// FINAL LOOK (a WebGL shader over the finished frame). The game draws every frame into the 2D canvas as before; this copies it to a
// WebGL canvas on screen and runs one small shader over it:
//   colour grade: a gentle S-curve (a touch more contrast), slightly richer colour, warm highlights (the daylight) and cool shadows
//   vignette:     the corners a little darker, which pulls the eye to the middle of the fight
//   speed blur:   while the view moves fast (running) the sides of the screen smear along the motion; during a long string of hits
//                 the edges get a slight burst blur outwards. The middle (where the fight is) always stays sharp. blur = 0..1
//   low health:   below 30% health the screen edges pulse a faint red and the colour drains a little (low = 0..1)
// No grain and no bloom haze. If WebGL is missing or lost, the 2D canvas is shown instead and the game looks as it did before.
const VS = `attribute vec2 p; varying vec2 uv; void main() { uv = p * 0.5 + 0.5; gl_Position = vec4(p, 0.0, 1.0); }`;
const FS = `precision mediump float;
varying vec2 uv; uniform sampler2D tex; uniform float on; uniform vec2 aspect; uniform vec2 px; uniform float speed; uniform float burst; uniform float low; uniform float time;
void main() {
  vec3 c = texture2D(tex, uv).rgb;
  if (on > 0.5 && speed + burst > 0.01) {
    vec2 d = uv - 0.5;
    float edge = smoothstep(0.16, 0.5, length(d * aspect * vec2(1.0, 1.6)));      // 0 in the middle, 1 at the edges
    vec2 dir = vec2(speed * 26.0, 0.0) * px + d * burst * 0.045;                  // sideways smear + outward burst
    dir *= edge;
    vec3 acc = c;
    for (int i = 1; i <= 6; i++) { float f = float(i) / 6.0 - 0.5; acc += texture2D(tex, uv + dir * f).rgb; }
    c = acc / 7.0;
  }
  if (on > 0.5) {
    float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
    c = mix(vec3(l), c, 1.07);                                         // a little richer colour
    c = mix(c, c * c * (3.0 - 2.0 * c), 0.14);                         // gentle S-curve
    float h = smoothstep(0.55, 1.0, l), s = 1.0 - smoothstep(0.0, 0.45, l);
    c *= mix(vec3(1.0), vec3(1.035, 1.01, 0.97), h);                   // warm daylight in the highlights
    c *= mix(vec3(1.0), vec3(0.96, 0.99, 1.05), s);                    // cool shadows
    vec2 d = (uv - 0.5) * aspect;
    float v = smoothstep(0.35, 0.95, length(d));
    c *= 1.0 - 0.2 * v;                                                // soft vignette
    if (low > 0.0) {
      float pulse = 0.6 + 0.4 * sin(time * 4.2);                                       // a slow heartbeat
      c = mix(c, vec3(dot(c, vec3(0.2126, 0.7152, 0.0722))), 0.4 * low);             // the colour drains
      c = mix(c, vec3(0.78, 0.04, 0.07), low * pulse * 0.75 * smoothstep(0.22, 0.75, length(d)));   // red at the edges
    }
  }
  gl_FragColor = vec4(clamp(c, 0.0, 1.0), 1.0);
}`;

export class Post {
  constructor(src) {
    this.src = src; this.on = true; this.ok = false;
    const cv = document.createElement('canvas'); cv.id = 'gl';
    const gl = cv.getContext('webgl', { alpha: false, antialias: false, depth: false, stencil: false, premultipliedAlpha: false, preserveDrawingBuffer: false });
    if (!gl) return;
    const sh = (type, code) => { const s = gl.createShader(type); gl.shaderSource(s, code); gl.compileShader(s); if (!gl.getShaderParameter(s, gl.COMPILE_STATUS)) throw new Error(gl.getShaderInfoLog(s)); return s; };
    try {
      const pr = gl.createProgram(); gl.attachShader(pr, sh(gl.VERTEX_SHADER, VS)); gl.attachShader(pr, sh(gl.FRAGMENT_SHADER, FS)); gl.linkProgram(pr);
      if (!gl.getProgramParameter(pr, gl.LINK_STATUS)) throw new Error(gl.getProgramInfoLog(pr));
      gl.useProgram(pr);
      gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer()); gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 1, -1, -1, 1, 1, 1]), gl.STATIC_DRAW);
      const loc = gl.getAttribLocation(pr, 'p'); gl.enableVertexAttribArray(loc); gl.vertexAttribPointer(loc, 2, gl.FLOAT, false, 0, 0);
      const t = gl.createTexture(); gl.bindTexture(gl.TEXTURE_2D, t);
      for (const [k, v] of [[gl.TEXTURE_MIN_FILTER, gl.NEAREST], [gl.TEXTURE_MAG_FILTER, gl.NEAREST], [gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE], [gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE]]) gl.texParameteri(gl.TEXTURE_2D, k, v);
      gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL, true);
      this.u = {}; for (const n of ['on', 'aspect', 'px', 'speed', 'burst', 'low', 'time']) this.u[n] = gl.getUniformLocation(pr, n);
      this.speed = 0; this.burst = 0; this.low = 0;
    } catch (e) { console.warn('post effects off: ' + e.message); return; }
    this.gl = gl; this.cv = cv; this.ok = true;
    cv.addEventListener('webglcontextlost', (e) => { e.preventDefault(); this.ok = false; this.cv.style.display = 'none'; this.src.style.display = ''; });
    src.after(cv); src.style.display = 'none';
  }
  // match the 2D canvas (call after it is resized)
  resize() {
    if (!this.ok) return;
    this.cv.width = this.src.width; this.cv.height = this.src.height;
    this.cv.style.width = this.src.style.width; this.cv.style.height = this.src.style.height;
  }
  render() {
    if (!this.ok) return;
    const gl = this.gl;
    if (this.cv.width !== this.src.width || this.cv.height !== this.src.height) this.resize();
    gl.viewport(0, 0, this.cv.width, this.cv.height);
    gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGB, gl.RGB, gl.UNSIGNED_BYTE, this.src);
    const u = this.u; gl.uniform1f(u.on, this.on ? 1 : 0); gl.uniform2f(u.aspect, 1, this.cv.height / this.cv.width);
    gl.uniform2f(u.px, 1 / this.cv.width * (this.cv.width / 1280), 1 / this.cv.height * (this.cv.width / 1280));   // blur lengths are for a 1280-wide screen
    gl.uniform1f(u.speed, this.speed); gl.uniform1f(u.burst, this.burst); gl.uniform1f(u.low, this.low); gl.uniform1f(u.time, performance.now() / 1000);
    gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);
  }
}
