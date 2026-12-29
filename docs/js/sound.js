import { state } from "./state.js";

const storageKey = "sound";

/** Noise with equal energy per octave, which is what surf sounds like. Loops without a seam. */
function makeNoise(context, seconds, isBrown) {
  const length = Math.round(seconds * context.sampleRate);
  const fade = Math.round(context.sampleRate * 0.5);
  const buffer = context.createBuffer(2, length, context.sampleRate);
  for (let channel = 0; channel < 2; channel += 1) {
    const samples = new Float32Array(length + fade);
    let a = 0, b = 0, c = 0, brown = 0;
    for (let index = 0; index < samples.length; index += 1) {
      const white = Math.random() * 2 - 1;
      a = 0.99765 * a + white * 0.099046;
      b = 0.963 * b + white * 0.2965164;
      c = 0.57 * c + white * 1.0526913;
      brown = (brown + 0.02 * white) / 1.02;
      samples[index] = isBrown ? brown * 3.5 : (a + b + c + white * 0.1848) * 0.2;
    }
    const output = buffer.getChannelData(channel);
    output.set(samples.subarray(0, length));
    for (let index = 0; index < fade; index += 1) {
      const mix = index / fade;
      output[index] = samples[index] * Math.sqrt(mix) + samples[length + index] * Math.sqrt(1 - mix);
    }
  }
  return buffer;
}

/** A sea made in the browser: each wave is heard as it breaks on screen. `clock` is the time of the waves. */
function createSurf(clock) {
  const context = new AudioContext({ latencyHint: "playback" });
  const output = context.createGain();
  output.gain.value = 0;
  output.connect(context.destination);
  const pink = makeNoise(context, 9, false);
  const brown = makeNoise(context, 7, true);

  function layer(buffer, type, frequency, pan, offset) {
    const source = new AudioBufferSourceNode(context, { buffer, loop: true });
    const filter = new BiquadFilterNode(context, { type, frequency, Q: 0.4 });
    const gain = new GainNode(context, { gain: 0 });
    source.connect(filter).connect(gain).connect(new StereoPannerNode(context, { pan })).connect(output);
    source.start(0, offset);
    return { filter, gain };
  }

  const depths = layer(brown, "lowpass", 220, 0, 0);
  const waves = [-0.4, 0.4].map((pan, index) => ({
    roll: layer(pink, "lowpass", 500, pan, index * 3),
    foam: layer(pink, "highpass", 2600, pan * 1.4, index * 4 + 1),
  }));

  function follow() {
    const now = context.currentTime;
    const time = clock();
    const swell = state.focus.isRunning ? 0.35 : 0.5 + state.controls.volume / 120;
    depths.gain.gain.setTargetAtTime(0.32 + 0.08 * Math.sin(time * 0.37), now, 0.6);
    waves.forEach(({ roll, foam }, index) => {
      const phase = (time / 11 + index * 0.5 + 0.2) % 1;
      const rise = Math.max(0, Math.min((phase - 0.08) / 0.44, 1));
      const fall = Math.max(0, Math.min((phase - 0.55) / 0.42, 1));
      const surge = rise ** 2 * (1 - fall) ** 1.6;
      roll.gain.gain.setTargetAtTime((0.05 + 0.62 * surge) * swell, now, 0.18);
      roll.filter.frequency.setTargetAtTime(320 + 1500 * surge, now, 0.2);
      foam.gain.gain.setTargetAtTime((0.008 + 0.17 * rise ** 4 * (1 - fall) ** 2.4) * swell, now, 0.15);
      foam.filter.frequency.setTargetAtTime(1900 + 2800 * fall, now, 0.2);
    });
  }

  let timer;
  return {
    context,
    play() {
      clearInterval(timer);
      timer = setInterval(follow, 120);
      follow();
      output.gain.cancelScheduledValues(context.currentTime);
      output.gain.setTargetAtTime(0.55, context.currentTime, 0.9);
      return context.resume();
    },
    pause() {
      clearInterval(timer);
      output.gain.setTargetAtTime(0, context.currentTime, 0.15);
      timer = setTimeout(() => context.suspend(), 700);
    },
  };
}

function savedChoice() {
  try {
    return localStorage.getItem(storageKey);
  } catch {
    return null;
  }
}

/** Sound is on unless the visitor turned it off. Browsers hold it back until the first click, tap or key press. */
export function startSound(button, clock) {
  let isOn = savedChoice() !== "off";
  let surf = null;
  const gestures = ["pointerup", "keydown", "touchend"];

  function refresh() {
    button.setAttribute("aria-pressed", String(isOn));
    button.classList.toggle("is-audible", isOn && surf?.context.state === "running");
    if (!surf) return;
    if (isOn && !document.hidden) surf.play();
    else surf.pause();
  }

  function begin(event) {
    if (!isOn || surf || event.target.closest?.(".sound")) return;
    create();
  }

  function create() {
    surf = createSurf(clock);
    surf.context.addEventListener("statechange", () => {
      button.classList.toggle("is-audible", isOn && surf.context.state === "running");
    });
    for (const gesture of gestures) removeEventListener(gesture, begin);
    refresh();
  }

  for (const gesture of gestures) addEventListener(gesture, begin, { passive: true });
  button.addEventListener("click", () => {
    // The first click on a button that already says "on" should make it so, not turn it off.
    if (surf) isOn = !isOn;
    else isOn = true;
    try {
      localStorage.setItem(storageKey, isOn ? "on" : "off");
    } catch {
      // Without storage the choice lasts for this visit only.
    }
    if (surf) refresh();
    else create();
  });
  document.addEventListener("visibilitychange", refresh);
  refresh();
}
