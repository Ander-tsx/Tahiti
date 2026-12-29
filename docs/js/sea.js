import { noise, picture, simulation, vertex } from "./shaders.js";

const cellSize = 3;
const stepLength = 1 / 60;
const noiseSize = 512;
const maximumSplashes = 6;
const wordSize = [2048, 512];

const nextFrame = () => new Promise((resolve) => setTimeout(resolve, 16));

/** Compiles without blocking the page where the driver can do so in the background. */
async function makeProgram(gl, fragment) {
  const program = gl.createProgram();
  for (const [type, source] of [[gl.VERTEX_SHADER, vertex], [gl.FRAGMENT_SHADER, fragment]]) {
    const shader = gl.createShader(type);
    gl.shaderSource(shader, source);
    gl.compileShader(shader);
    gl.attachShader(program, shader);
  }
  gl.linkProgram(program);
  const parallel = gl.getExtension("KHR_parallel_shader_compile");
  while (parallel && !gl.isContextLost() && !gl.getProgramParameter(program, parallel.COMPLETION_STATUS_KHR)) {
    await nextFrame();
  }
  if (!gl.getProgramParameter(program, gl.LINK_STATUS)) {
    const logs = gl.getAttachedShaders(program).map((shader) => gl.getShaderInfoLog(shader));
    throw new Error([gl.getProgramInfoLog(program), ...logs].join("\n"));
  }
  const uniforms = {};
  for (let index = 0; index < gl.getProgramParameter(program, gl.ACTIVE_UNIFORMS); index += 1) {
    const { name } = gl.getActiveUniform(program, index);
    uniforms[name.replace("[0]", "")] = gl.getUniformLocation(program, name);
  }
  return { program, uniforms };
}

/** Browsers without a real graphics processor fall back to one of these, at a few frames per second. */
function isSoftware(gl) {
  const info = gl.getExtension("WEBGL_debug_renderer_info");
  const name = gl.getParameter(info ? info.UNMASKED_RENDERER_WEBGL : gl.RENDERER);
  return /swiftshader|llvmpipe|softpipe|software|basic render/i.test(name);
}

/** Uniform arrays have a fixed length; missing entries are zero. */
function padded(entries, length) {
  const values = new Float32Array(length);
  values.set(entries.flat().slice(0, length));
  return values;
}

function makeTarget(gl, width, height, wrap) {
  const texture = gl.createTexture();
  gl.bindTexture(gl.TEXTURE_2D, texture);
  gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA16F, width, height, 0, gl.RGBA, gl.HALF_FLOAT, null);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, wrap);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, wrap);
  const framebuffer = gl.createFramebuffer();
  gl.bindFramebuffer(gl.FRAMEBUFFER, framebuffer);
  gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, texture, 0);
  return { texture, framebuffer, width, height };
}

/** A lit sea seen from above. The caller changes `scene`; everything else is private. Throws without WebGL 2. */
export async function createSea(canvas, sandImage, { isLite = false } = {}) {
  const gl = canvas.getContext("webgl2", { alpha: false, antialias: false, depth: false, stencil: false, powerPreference: "high-performance" });
  if (!gl?.getExtension("EXT_color_buffer_float") && !gl?.getExtension("EXT_color_buffer_half_float")) {
    throw new Error("The sea needs WebGL 2 with float targets");
  }
  if (isSoftware(gl)) throw new Error("The sea needs a graphics processor");
  const compilePicture = (lite) => makeProgram(gl, lite ? picture.replace("precision highp float;", "precision highp float;\n#define LITE") : picture);
  let paint;
  const [simulate, firstPaint, noiseProgram] = await Promise.all([
    makeProgram(gl, simulation), compilePicture(isLite), makeProgram(gl, noise),
  ]);
  paint = firstPaint;
  const scene = {
    scroll: 0, swell: 1, tide: 0, light: 1, lamp: 0, grain: 0.3, grainSize: 1.5, shelf: 330, wake: 0, rush: 0, shoals: 0.62,
    beach: [400, 300, 90], end: 1e5, island: [0, 0, 0, 0], islandRadius: 22, islandFill: 0, push: 0,
    islets: [],
    /** At most two: { layer, sunk, box: [x, y, width, height] }. */
    words: [],
  };
  let view = [1, 1];
  let scale = 1;
  let states = [];
  let time = 0;
  let pending = 0;
  let frame = 0;
  let previousScroll = 0;
  let splashes = [];
  const pointer = { x: 0, y: 0, fromX: 0, fromY: 0, isKnown: false };

  gl.bindVertexArray(gl.createVertexArray());
  const noiseTarget = makeTarget(gl, noiseSize, noiseSize, gl.REPEAT);
  gl.useProgram(noiseProgram.program);
  gl.uniform1f(noiseProgram.uniforms.u_size, noiseSize);
  gl.viewport(0, 0, noiseSize, noiseSize);
  gl.drawArrays(gl.TRIANGLES, 0, 3);
  gl.bindTexture(gl.TEXTURE_2D, noiseTarget.texture);
  gl.generateMipmap(gl.TEXTURE_2D);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR_MIPMAP_LINEAR);

  const sand = gl.createTexture();
  gl.bindTexture(gl.TEXTURE_2D, sand);
  gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, sandImage);
  gl.generateMipmap(gl.TEXTURE_2D);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR_MIPMAP_LINEAR);

  const words = gl.createTexture();

  function setWords(canvases) {
    gl.bindTexture(gl.TEXTURE_2D_ARRAY, words);
    gl.texImage3D(gl.TEXTURE_2D_ARRAY, 0, gl.R8, ...wordSize, canvases.length, 0, gl.RED, gl.UNSIGNED_BYTE, null);
    canvases.forEach((source, layer) => {
      gl.texSubImage3D(gl.TEXTURE_2D_ARRAY, 0, 0, 0, layer, ...wordSize, 1, gl.RED, gl.UNSIGNED_BYTE, source);
    });
    gl.generateMipmap(gl.TEXTURE_2D_ARRAY);
    gl.texParameteri(gl.TEXTURE_2D_ARRAY, gl.TEXTURE_MIN_FILTER, gl.LINEAR_MIPMAP_LINEAR);
    gl.texParameteri(gl.TEXTURE_2D_ARRAY, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
    gl.texParameteri(gl.TEXTURE_2D_ARRAY, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
  }

  function resize(width, height, newScale) {
    const hasSameView = view[0] === width && view[1] === height;
    view = [width, height];
    scale = newScale;
    canvas.width = Math.round(width * scale);
    canvas.height = Math.round(height * scale);
    if (hasSameView && states.length) return;
    for (const { texture, framebuffer } of states) {
      gl.deleteTexture(texture);
      gl.deleteFramebuffer(framebuffer);
    }
    const cells = view.map((side) => Math.max(1, Math.round(side / cellSize)));
    states = [0, 1].map(() => makeTarget(gl, ...cells, gl.CLAMP_TO_EDGE));
  }

  function bind(unit, target, texture, location) {
    gl.activeTexture(gl.TEXTURE0 + unit);
    gl.bindTexture(target, texture);
    gl.uniform1i(location, unit);
  }

  function useShared({ program, uniforms }) {
    gl.useProgram(program);
    bind(0, gl.TEXTURE_2D, noiseTarget.texture, uniforms.u_noise);
    bind(1, gl.TEXTURE_2D, states[0].texture, uniforms.u_state);
    gl.uniform2f(uniforms.u_view, ...view);
    gl.uniform1f(uniforms.u_scroll, scene.scroll);
    gl.uniform1f(uniforms.u_time, time);
    gl.uniform1f(uniforms.u_swell, scene.swell);
    gl.uniform1f(uniforms.u_tide, scene.tide);
    gl.uniform1f(uniforms.u_end, scene.end);
    gl.uniform3f(uniforms.u_beach, ...scene.beach);
    gl.uniform3fv(uniforms.u_islets, padded(scene.islets, 15));
    gl.uniform4f(uniforms.u_island, ...scene.island);
    gl.uniform1f(uniforms.u_islandRadius, scene.islandRadius);
  }

  function step() {
    const { uniforms } = simulate;
    time += stepLength;
    useShared(simulate);
    const [current, next] = states;
    gl.uniform2f(uniforms.u_cells, current.width, current.height);
    gl.uniform1f(uniforms.u_shift, (scene.scroll - previousScroll) / view[1]);
    previousScroll = scene.scroll;
    gl.uniform1f(uniforms.u_push, scene.push);
    gl.uniform1f(uniforms.u_wake, scene.wake);
    scene.push = 0;
    const travelled = Math.hypot(pointer.x - pointer.fromX, pointer.y - pointer.fromY);
    gl.uniform4f(uniforms.u_pointer, pointer.fromX, pointer.fromY, pointer.x, pointer.y);
    gl.uniform1f(uniforms.u_stir, Math.min(travelled / 26, 1));
    pointer.fromX = pointer.x;
    pointer.fromY = pointer.y;
    gl.uniform3fv(uniforms.u_splashes, padded(splashes.splice(0, maximumSplashes), maximumSplashes * 3));
    gl.bindFramebuffer(gl.FRAMEBUFFER, next.framebuffer);
    gl.viewport(0, 0, next.width, next.height);
    gl.drawArrays(gl.TRIANGLES, 0, 3);
    states.reverse();
  }

  function draw() {
    const { uniforms } = paint;
    useShared(paint);
    bind(2, gl.TEXTURE_2D, sand, uniforms.u_sand);
    bind(3, gl.TEXTURE_2D_ARRAY, words, uniforms.u_words);
    gl.uniform1f(uniforms.u_scale, scale);
    gl.uniform1f(uniforms.u_height, canvas.height);
    gl.uniform1f(uniforms.u_light, scene.light);
    gl.uniform1f(uniforms.u_islandFill, scene.islandFill);
    gl.uniform1f(uniforms.u_lamp, scene.lamp);
    gl.uniform1f(uniforms.u_grain, scene.grain);
    gl.uniform1f(uniforms.u_shoals, scene.shoals);
    gl.uniform1f(uniforms.u_shelf, scene.shelf);
    gl.uniform1f(uniforms.u_grainSize, scene.grainSize);
    gl.uniform1f(uniforms.u_frame, Math.floor(frame / 3) % 251);
    gl.uniform1f(uniforms.u_rush, scene.rush);
    gl.uniform4fv(uniforms.u_wordBoxes, padded(scene.words.map(({ box }) => box), 8));
    gl.uniform2fv(uniforms.u_wordStates, padded(scene.words.map(({ layer, sunk }) => [layer, sunk]), 4));
    gl.bindFramebuffer(gl.FRAMEBUFFER, null);
    gl.viewport(0, 0, canvas.width, canvas.height);
    gl.drawArrays(gl.TRIANGLES, 0, 3);
    frame += 1;
  }

  setWords([Object.assign(document.createElement("canvas"), { width: wordSize[0], height: wordSize[1] })]);

  return {
    scene,
    setWords,
    resize,
    draw,
    /** The clock that moves the waves, so that sound can follow them. */
    now: () => time,
    async useLite() {
      paint = await compilePicture(true);
    },
    /** Advances the simulation by real time, in fixed steps so that every display sees the same waves. */
    advance(seconds) {
      pending = Math.min(pending + seconds, stepLength * 4);
      while (pending >= stepLength) {
        step();
        pending -= stepLength;
      }
    },
    /** Runs ahead so that the first frame already has foam and wet sand. */
    settle(seconds) {
      for (let elapsed = 0; elapsed < seconds; elapsed += stepLength) step();
    },
    movePointer(x, y) {
      Object.assign(pointer, pointer.isKnown ? { x, y } : { x, y, fromX: x, fromY: y, isKnown: true });
    },
    liftPointer() {
      pointer.isKnown = false;
    },
    splash(x, y, power = 1) {
      splashes.push([x, y, power]);
    },
  };
}

/** Draws a word as large as its texture allows and reports how wide it became. */
export function drawWord(text, font) {
  const canvas = document.createElement("canvas");
  [canvas.width, canvas.height] = wordSize;
  const context = canvas.getContext("2d");
  context.textAlign = "center";
  context.textBaseline = "alphabetic";
  let size = 400;
  context.font = `800 ${size}px ${font}`;
  size *= Math.min(1, 1960 / context.measureText(text).width);
  context.font = `800 ${size}px ${font}`;
  context.fillStyle = "#fff";
  context.fillText(text, wordSize[0] / 2, wordSize[1] / 2 + size * 0.35);
  return canvas;
}
