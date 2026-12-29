const header = `#version 300 es
precision highp float;
precision highp sampler2DArray;
`;

export const vertex = `${header}
void main() {
  vec2 corner = vec2(gl_VertexID & 1, gl_VertexID >> 1);
  gl_Position = vec4(corner * 4.0 - 1.0, 0.0, 1.0);
}`;

/** One tileable texture: fractal height, its slope in x and y, and the walls between Worley cells. */
export const noise = `${header}
uniform float u_size;
out vec4 color;

vec2 hash(vec2 p) {
  vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
  q += dot(q, q.yzx + 33.33);
  return fract((q.xx + q.yz) * q.zy);
}

float value(vec2 p, float period) {
  vec2 cell = floor(p), f = p - cell;
  f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
  #define corner(o) hash(mod(cell + o, period) + period * 7.0).x
  return mix(mix(corner(vec2(0, 0)), corner(vec2(1, 0)), f.x), mix(corner(vec2(0, 1)), corner(vec2(1, 1)), f.x), f.y);
}

float fractal(vec2 uv) {
  float sum = 0.0, weight = 0.5, period = 4.0;
  for (int i = 0; i < 6; i++) {
    sum += weight * value(uv * period, period);
    weight *= 0.5;
    period *= 2.0;
  }
  return sum;
}

float walls(vec2 uv, float period) {
  vec2 p = uv * period, cell = floor(p), f = p - cell;
  float first = 9.0, second = 9.0;
  for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
    vec2 o = vec2(x, y);
    float d = length(o + hash(mod(cell + o, period)) - f);
    if (d < first) { second = first; first = d; } else second = min(second, d);
  }
  return second - first;
}

void main() {
  vec2 uv = gl_FragCoord.xy / u_size;
  vec2 e = vec2(1.0 / u_size, 0.0);
  float h = fractal(uv);
  color = vec4(h, (fractal(uv + e) - h) * u_size, (fractal(uv + e.yx) - h) * u_size, walls(uv, 14.0));
}`;

/** Terrain and swash shared by the simulation and the picture. Distances are in CSS pixels, y points down. */
const shore = `
uniform sampler2D u_noise;
uniform vec2 u_view;
uniform float u_scroll, u_time, u_swell, u_tide, u_end;
uniform vec3 u_beach;
uniform vec3 u_islets[5];
uniform vec4 u_island;
uniform float u_islandRadius;

vec4 tex(vec2 p, float size) { return texture(u_noise, p / size); }

float hanging(vec2 p, vec2 size, float radius) {
  vec2 q = vec2(abs(p.x) - size.x + radius, max(p.y - size.y + radius, 0.0));
  return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - radius;
}

float join(float a, float b, float k) {
  float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
  return mix(b, a, h) - k * h * (1.0 - h);
}

/** Distance to the resting waterline: negative on land. */
float coast(vec2 p) {
  float distance = join(hanging(p, u_beach.xy, u_beach.z), p.y + u_beach.z * 0.4, u_beach.z * 1.5);
  distance = join(distance, u_end - p.y, 120.0);
  for (int i = 0; i < 5; i++) {
    if (u_islets[i].z > 0.0) distance = join(distance, length((p - u_islets[i].xy) * vec2(0.82, 1.0)) - u_islets[i].z, 60.0);
  }
  return distance + (tex(p, 2300.0).x - 0.5) * 90.0 + (tex(p + 90.0, 700.0).x - 0.5) * 60.0 - u_tide;
}

/** Two overlapping waves run up the sand quickly and drain slowly. Returns the waterline; foam is where they break. */
float swash(vec2 p, float distance, out float breaking) {
  float line = 0.0;
  breaking = 0.0;
  for (int i = 0; i < 2; i++) {
    float phase = u_time / 11.0 + float(i) * 0.5 + 0.2, cycle = floor(phase) + float(i) * 17.0, u = fract(phase);
    float lobes = (tex(p + cycle * 371.0, 1500.0).x - 0.5) * 120.0 + (tex(p + cycle * 113.0, 420.0).x - 0.5) * 34.0;
    float reach = (24.0 + 38.0 * fract(sin(cycle * 12.99) * 437.5)) * u_swell;
    float rise = 1.0 - pow(1.0 - min(u / 0.6, 1.0), 1.7);
    float front = u < 0.6 ? mix(330.0, -reach, rise) : mix(-reach, 24.0, smoothstep(0.6, 1.0, u));
    front -= lobes * smoothstep(1.0, 0.75, u) * smoothstep(0.0, 0.3, u);
    line = min(line, front);
    float behind = distance - front;
    float width = behind < 0.0 ? 2.5 : mix(5.0, 15.0, rise);
    float strength = smoothstep(0.08, 0.45, u) * smoothstep(0.78, 0.6, u);
    breaking = max(breaking, exp(-behind * behind / (width * width)) * strength);
  }
  breaking *= min(u_swell, 1.0);
  return line;
}

float islandDistance(vec2 screen) {
  vec2 half_ = u_island.zw * 0.5;
  float radius = min(half_.y, u_islandRadius);
  vec2 q = abs(screen - vec2(u_island.x, u_island.y + half_.y)) - half_ + radius;
  return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - radius;
}`;

/** r: ripple height, g: previous height, b: foam, a: wet sand. */
export const simulation = `${header}${shore}
uniform sampler2D u_state;
uniform vec2 u_cells;
uniform float u_shift, u_push, u_wake;
uniform vec4 u_pointer;
uniform float u_stir;
uniform vec3 u_splashes[6];
out vec4 color;

float segment(vec2 p, vec2 a, vec2 b) {
  vec2 ab = b - a;
  return length(p - a - ab * clamp(dot(p - a, ab) / max(dot(ab, ab), 1e-4), 0.0, 1.0));
}

vec4 state(vec2 uv) {
  vec2 inside = step(vec2(0.0), uv) * step(uv, vec2(1.0));
  return texture(u_state, uv) * inside.x * inside.y;
}

void main() {
  vec2 uv = gl_FragCoord.xy / u_cells;
  vec2 screen = vec2(uv.x, 1.0 - uv.y) * u_view;
  vec2 p = vec2(screen.x - u_view.x * 0.5, screen.y + u_scroll);
  vec2 from = uv - vec2(0.0, u_shift);
  vec2 cell = 1.0 / u_cells;
  vec4 old = state(from);
  float around = state(from + vec2(cell.x, 0)).r + state(from - vec2(cell.x, 0)).r
    + state(from + vec2(0, cell.y)).r + state(from - vec2(0, cell.y)).r;
  float height = (around * 0.5 - old.g) * 0.986;

  float stir = exp(-pow(segment(screen, u_pointer.xy, u_pointer.zw) / 13.0, 2.0)) * u_stir;
  height -= stir * 0.55;
  float foam = stir * 0.35;
  for (int i = 0; i < 6; i++) {
    float d = length(screen - u_splashes[i].xy);
    float power = u_splashes[i].z;
    height += power * exp(-d * d / 420.0) * 1.6;
    foam += abs(power) * exp(-d * d / 900.0) * 0.6;
  }
  float edge = islandDistance(screen);
  height += u_push * exp(-edge * edge / 160.0);
  foam += abs(u_push) * exp(-edge * edge / 90.0) * 1.2;
  height += u_wake * exp(-edge * edge / 220.0) * 0.5;
  foam += abs(u_wake) * exp(-edge * edge / 60.0) * (0.4 + tex(p, 90.0).a);

  float distance = coast(p), breaking;
  float line = swash(p, distance, breaking);
  float water = smoothstep(0.0, 8.0, distance - line);
  height *= mix(0.6, 1.0, smoothstep(0.0, 70.0, distance - line));
  vec2 drift = (tex(p + u_time * 9.0, 600.0).yz) * 0.00035;
  foam = max(state(from + drift).b * mix(0.97, 0.9885, water), min((foam + breaking) * water, 1.0));
  color = vec4(clamp(height, -3.0, 3.0), old.r, foam, max(old.a * 0.9975, water));
}`;

export const picture = `${header}${shore}
uniform sampler2D u_state, u_sand;
uniform sampler2DArray u_words;
uniform float u_scale, u_light, u_lamp, u_grain, u_frame, u_height, u_islandFill, u_grainSize, u_shelf, u_rush, u_shoals;
uniform vec4 u_wordBoxes[2];
uniform vec2 u_wordStates[2];
out vec4 color;

float random(vec2 p) {
  vec3 q = fract(vec3(p.xyx) * 0.1031);
  q += dot(q, q.yzx + 33.33);
  return fract((q.x + q.y) * q.z);
}

float word(vec2 screen, int index, float blur) {
  vec2 uv = (screen - u_wordBoxes[index].xy) / u_wordBoxes[index].zw;
  return textureLod(u_words, vec3(uv, u_wordStates[index].x), blur).r;
}

vec3 sand(vec2 p) {
  vec3 mean = textureLod(u_sand, vec2(0.5), 10.0).rgb;
  vec3 near = texture(u_sand, p / 620.0).rgb / mean;
#ifdef LITE
  return vec3(0.66, 0.47, 0.295) * pow(near, vec3(2.4));
#else
  vec3 far = texture(u_sand, mat2(0.8, 0.6, -0.6, 0.8) * p / 1500.0).rgb / mean;
  vec2 dunes = tex(p * vec2(0.55, 1.0), 900.0).yz * 0.034 + tex(p, 210.0).yz * 0.012;
  float relief = 1.0 - dot(dunes, vec2(0.45, 0.8)) * 1.5;
  vec3 tone = mix(vec3(0.60, 0.40, 0.235), vec3(0.72, 0.545, 0.36), tex(p + 300.0, 1300.0).x);
  return tone * pow(near * far, vec3(1.9)) * relief * (0.86 + 0.28 * random(floor(p * 1.4)));
#endif
}

float caustics(vec2 p) {
#ifdef LITE
  return pow(1.0 - tex(p + vec2(u_time * 11.0, u_time * 5.0), 1150.0).a, 7.0) + 0.1;
#else
  vec2 bend = tex(p + u_time * 7.0, 520.0).yz * 7.0;
  float a = tex(p + bend + vec2(u_time * 11.0, u_time * 5.0), 1150.0).a;
  float b = tex(p * 1.21 - bend - vec2(u_time * 7.0, -u_time * 9.0), 1250.0).a;
  return pow(1.0 - min(a, b), 7.0) + 0.35 * pow(1.0 - max(a, b), 3.0);
#endif
}

void main() {
  vec2 screen = vec2(gl_FragCoord.x, u_height - gl_FragCoord.y) / u_scale;
  vec2 uv = vec2(screen.x, u_view.y - screen.y) / u_view;
  vec2 p = vec2(screen.x - u_view.x * 0.5, screen.y + u_scroll);
  vec2 cell = 1.0 / vec2(textureSize(u_state, 0));
  vec4 state = texture(u_state, uv);

  float distance = coast(p), breaking;
  float line = swash(p, distance, breaking);
  float sheet = distance - line;
  float water = smoothstep(0.0, 5.0, sheet);
  float shoal = smoothstep(0.50, 0.70, tex(p + 1700.0, 4200.0).x) * u_shoals;
  float deep = (1.0 - exp(-max(distance, 0.0) / u_shelf)) * (1.0 - shoal);
  float open = smoothstep(0.0, 260.0, sheet);

  vec2 ripple = vec2(
    texture(u_state, uv + vec2(cell.x, 0)).r - texture(u_state, uv - vec2(cell.x, 0)).r,
    texture(u_state, uv - vec2(0, cell.y)).r - texture(u_state, uv + vec2(0, cell.y)).r);
  float t = u_time;
  vec2 slope = tex(p + vec2(21.0, 34.0) * t, 2600.0).yz * 0.030
    + tex(p * vec2(1.0, 1.5) + vec2(-26.0, 30.0) * t, 1100.0).yz * 0.034
    + tex(p * vec2(1.5, 1.0) + vec2(17.0, -23.0) * t, 430.0).yz * 0.026
    + tex(p + vec2(-13.0, -19.0) * t, 170.0).yz * 0.014;
  float calm = mix(0.25, 1.0, open) * mix(0.25, 1.0, min(u_swell, 1.6)) * (1.0 + u_rush);
  slope *= calm;
  slope += ripple * 0.75;
  vec2 swell = tex(p * vec2(0.45, 1.0) + vec2(9.0, 38.0) * t, 3400.0).yz * 0.05 * calm;
  vec2 lens = (swell * 1.6 + clamp(ripple, -0.35, 0.35) * 0.8
    + tex(p + vec2(-26.0, 30.0) * t, 2400.0).yz * 0.02 * calm) * 20.0;

  float depth = 0.05 + 3.6 * deep;
  vec2 bent = p - slope * (6.0 + 46.0 * deep);
  vec3 ground = sand(bent);
  float wet = max(state.a, water);
  ground *= mix(vec3(1.0), vec3(0.42, 0.37, 0.35), smoothstep(0.35, 1.0, wet));
  ground *= 1.0 + (caustics(bent) - 0.28) * 1.15 * smoothstep(4.0, 90.0, sheet) * exp(-depth * 0.35);

  vec3 through = exp(-vec3(1.25, 0.27, 0.19) * depth * 1.25);
  vec3 body = mix(vec3(0.012, 0.235, 0.265), vec3(0.004, 0.042, 0.150), smoothstep(0.25, 0.97, deep));
  body *= exp(clamp(dot(slope * 1.6 + swell * 3.2, vec2(-0.55, -0.8)) * 1.2, -0.7, 0.8));
  vec3 sea = ground * through + body * (1.0 - exp(-depth * 0.85));

  float lap = 0.0;
  for (int i = 0; i < 2; i++) {
    vec4 box = u_wordBoxes[i];
    vec2 from = (screen - box.xy) / box.zw;
    if (box.z <= 0.0 || abs(from.x - 0.5) > 0.55 || abs(from.y - 0.5) > 0.62) continue;
    float sunk = u_wordStates[i].y;
    vec2 bend = lens * (1.0 + 2.2 * sunk);
    float letters = word(screen - bend, i, sunk * 3.5);
    float shade = word(screen - bend * 1.5 - vec2(-9.0, -16.0) * (1.0 - 0.6 * sunk), i, 2.0 + sunk * 3.0);
    sea *= 1.0 - 0.5 * (1.0 - sunk) * shade * (1.0 - letters);
    vec3 paint = vec3(1.75, 1.9, 1.95) * (0.88 + 0.30 * caustics(bent * 1.4));
    sea = mix(sea, mix(paint, body * 3.2, sunk * 0.82), letters * (0.95 - 0.35 * sunk));
    float rim = word(screen - bend, i, 4.6);
    lap = max(lap, smoothstep(0.16, 0.50, rim) * (1.0 - letters) * (1.0 - smoothstep(0.0, 0.5, sunk))
      * (0.22 + 0.42 * tex(p + vec2(30.0, 50.0) * t, 800.0).x));
  }

  vec3 normal = normalize(vec3(-slope * 1.5, 1.0));
  vec3 sun = normalize(vec3(-0.34, -0.52, 0.80));
  float facing = max(dot(normal, normalize(sun + vec3(0, 0, 1))), 0.0);
#ifdef LITE
  vec2 sparkle = tex(p + vec2(31.0, -17.0) * t, 64.0).yz * 0.045;
#else
  vec2 sparkle = tex(p + vec2(31.0, -17.0) * t, 74.0).yz * 0.030 + tex(p - vec2(19.0, 23.0) * t, 41.0).yz * 0.022;
#endif
  vec3 facet = normalize(vec3(-(slope * 1.5 + swell * 2.0 + sparkle * calm), 1.0));
  float glint = max(dot(facet, normalize(sun + vec3(0, 0, 1))), 0.0);
  float glitter = pow(glint, 1500.0) * 3.0 + pow(facing, 70.0) * 0.05;
  float fresnel = 0.02 + 0.98 * pow(1.0 - normal.z, 4.0);
  sea += (vec3(0.55, 0.75, 1.0) * fresnel * 1.2 + vec3(1.0, 0.95, 0.86) * glitter) * mix(0.35, 1.0, open);

  float lace = tex(bent + slope * 20.0, 420.0).a * 0.55 + tex(bent * 1.1 + 40.0, 150.0).a * 0.45;
  float bubbles = tex(p, 60.0).x;
  float foam = clamp(max(max(state.b, breaking), lap), 0.0, 1.0);
  float cover = smoothstep(lace * 1.05 + 0.02, lace * 1.05 + 0.34, foam * 0.98) * mix(0.6, 1.0, bubbles);
  float whitecap = smoothstep(0.71, 0.80, tex(p + vec2(21.0, 34.0) * t, 2600.0).x) * open
    * smoothstep(0.45, 0.1, lace) * 0.5 * smoothstep(0.8, 1.8, u_swell);
  float lip = exp(-pow((sheet - 3.0) / 3.5, 2.0)) * 0.55 * wet;
  cover = clamp(max(cover, max(whitecap, lip * (0.6 + bubbles))), 0.0, 1.0);

  vec3 shoreShadow = ground * (1.0 - 0.35 * exp(-max(-sheet, 0.0) / 9.0) * step(sheet, 0.0));
  float sheen = pow(max(state.a - 0.72, 0.0) / 0.28, 2.0) * (1.0 - water);
  shoreShadow += vec3(0.35, 0.50, 0.62) * sheen * 0.16;
  vec3 light = mix(shoreShadow, sea, water);
  light = mix(light, vec3(1.55, 1.62, 1.66) * (0.70 + 0.35 * bubbles), cover * 0.93);

  float edge = islandDistance(screen - vec2(5.0, 12.0));
  light *= 1.0 - 0.55 * exp(-max(edge, 0.0) / 16.0);

  vec3 night = light * vec3(0.045, 0.085, 0.17) + vec3(0.5, 0.65, 0.9) * glitter * 0.10 * water;
  float reach = max(islandDistance(screen), 0.0);
  vec3 lamp = light * vec3(1.35, 0.72, 0.30) * exp(-reach / 210.0) * u_lamp * 0.9
    + vec3(1.0, 0.62, 0.28) * glitter * exp(-reach / 330.0) * u_lamp * 1.2;
  night += lamp;
  light = mix(night, light, u_light);

  light = light * (2.51 * light + 0.03) / (light * (2.43 * light + 0.59) + 0.14);
  light = pow(clamp(light, 0.0, 1.0), vec3(1.0 / 2.2));
  light = mix(light, vec3(0.012), smoothstep(1.0, -1.0, islandDistance(screen)) * u_islandFill);
  vec2 centered = screen / u_view - 0.5;
  light *= 1.0 - 0.7 * dot(centered, centered);

  float luma = dot(light, vec3(0.3, 0.59, 0.11));
  float seed = u_frame * 17.13;
  vec2 grain = floor(gl_FragCoord.xy / max(floor(u_grainSize * u_scale + 0.5), 1.0));
  vec3 speck = vec3(random(grain + seed), random(grain + seed + 31.3), random(grain + seed + 57.9)) - 0.5;
  speck = mix(vec3(speck.x + speck.y), speck * 1.5, 0.28);
  float clump = random(floor(grain / 2.0) + seed + 9.1) - 0.5;
  light = light * 0.96 + 0.018;
  light += (speck + clump * 0.55) * u_grain * mix(1.0, 0.6, luma);
  color = vec4(light, 1.0);
}`;
