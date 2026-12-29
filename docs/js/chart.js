const vertexSource = "attribute vec2 p; void main() { gl_Position = vec4(p, 0.0, 1.0); }";

// The water is one distance field around the island, bent by noise and cut into layers, so its coastlines
// follow the island exactly while it changes shape.
const fragmentSource = `
precision highp float;
uniform vec2 size;
uniform float density;
uniform vec4 island;
uniform float corner;
uniform float reach;
uniform float daylight;

float hash(vec2 p) {
  p = fract(p * vec2(123.34, 456.21));
  p += dot(p, p + 45.32);
  return fract(p.x * p.y);
}

float noise(vec2 p) {
  vec2 i = floor(p), f = fract(p);
  f = f * f * (3.0 - 2.0 * f);
  return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float field(vec2 p) {
  vec2 q = abs(p - island.xy) - island.zw + corner;
  float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - corner;
  float bend = noise(p * 0.0042 + 3.7) * 0.7 + noise(p * 0.0105 + 11.0) * 0.3 - 0.5;
  return d + bend * min(max(d, 0.0) * 0.85, 190.0);
}

vec3 layerColor(int i) {
  if (i == 0) return vec3(0.984, 0.894, 0.706);
  if (i == 1) return vec3(0.333, 0.875, 0.812);
  if (i == 2) return vec3(0.078, 0.588, 0.604);
  if (i == 3) return vec3(0.039, 0.447, 0.514);
  if (i == 4) return vec3(0.031, 0.369, 0.443);
  if (i == 5) return vec3(0.020, 0.267, 0.337);
  return vec3(0.012, 0.188, 0.247);
}

float edge(int i) {
  if (i == 0) return 14.0;
  if (i == 1) return 0.12 * reach;
  if (i == 2) return 0.22 * reach;
  if (i == 3) return 0.42 * reach;
  if (i == 4) return 0.7 * reach;
  return 1.05 * reach;
}

void main() {
  vec2 p = vec2(gl_FragCoord.x, size.y - gl_FragCoord.y) / density;
  float d = field(p);
  vec2 above = p - vec2(0.0, 9.0);
  float lifted = field(above);
  vec2 slope = vec2(field(above + vec2(2, 0)) - lifted, field(above + vec2(0, 2)) - lifted) / 2.0;
  float steepness = max(length(slope), 0.25);
  float soft = 0.75 / density;
  vec3 color = layerColor(6);
  for (int i = 5; i >= 0; i--) {
    float at = edge(i);
    float shade = 0.36 * exp(-max(lifted - at, 0.0) / steepness / (i == 0 ? 10.0 : 18.0));
    color = mix(color, vec3(0.0, 0.08, 0.11), shade);
    color = mix(layerColor(i), color, smoothstep(at - soft, at + soft, d));
  }
  color *= mix(0.72, 1.0, daylight);
  gl_FragColor = vec4(color, 1.0);
}`;

function compile(gl, type, source) {
  const shader = gl.createShader(type);
  gl.shaderSource(shader, source);
  gl.compileShader(shader);
  return shader;
}

/** Draws the water around the island. Returns null when WebGL is missing and the CSS background stays. */
export function createChart(canvas) {
  const gl = canvas.getContext("webgl", { antialias: false, alpha: false });
  if (!gl) return null;
  const program = gl.createProgram();
  gl.attachShader(program, compile(gl, gl.VERTEX_SHADER, vertexSource));
  gl.attachShader(program, compile(gl, gl.FRAGMENT_SHADER, fragmentSource));
  gl.linkProgram(program);
  if (!gl.getProgramParameter(program, gl.LINK_STATUS)) return null;
  gl.useProgram(program);
  gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer());
  gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 3, -1, -1, 3]), gl.STATIC_DRAW);
  const position = gl.getAttribLocation(program, "p");
  gl.enableVertexAttribArray(position);
  gl.vertexAttribPointer(position, 2, gl.FLOAT, false, 0, 0);
  const at = (name) => gl.getUniformLocation(program, name);
  const uniforms = {
    size: at("size"), density: at("density"), island: at("island"),
    corner: at("corner"), reach: at("reach"), daylight: at("daylight"),
  };
  let width = 0;
  let height = 0;
  let density = 1;

  const resize = () => {
    density = Math.min(devicePixelRatio, 2);
    width = canvas.clientWidth;
    height = canvas.clientHeight;
    canvas.width = Math.round(width * density);
    canvas.height = Math.round(height * density);
    gl.viewport(0, 0, canvas.width, canvas.height);
  };
  resize();

  return {
    resize,
    draw({ width: islandWidth, height: islandHeight, top, radius, daylight }) {
      gl.uniform2f(uniforms.size, canvas.width, canvas.height);
      gl.uniform1f(uniforms.density, density);
      gl.uniform4f(uniforms.island, width / 2, top + islandHeight / 2, islandWidth / 2, islandHeight / 2);
      gl.uniform1f(uniforms.corner, Math.min(radius, islandHeight / 2));
      gl.uniform1f(uniforms.reach, Math.min(height, 900, width * 0.95));
      gl.uniform1f(uniforms.daylight, daylight);
      gl.drawArrays(gl.TRIANGLES, 0, 3);
    },
  };
}
