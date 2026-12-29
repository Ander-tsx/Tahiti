import { moveSlider, pressControl } from "./island.js";
import { setShape } from "./editor.js";
import { state } from "./state.js";

const wait = (milliseconds, signal) => new Promise((resolve, reject) => {
  const timer = setTimeout(resolve, milliseconds);
  signal.addEventListener("abort", () => {
    clearTimeout(timer);
    reject(signal.reason);
  }, { once: true });
});

async function glide(from, to, milliseconds, signal, change) {
  const start = performance.now();
  for (let part = 0; part < 1;) {
    await wait(16, signal);
    part = Math.min((performance.now() - start) / milliseconds, 1);
    change(from + (to - from) * (0.5 - Math.cos(part * Math.PI) / 2));
  }
}

async function morph(target, milliseconds, signal) {
  const start = { ...state.shape };
  await glide(0, 1, milliseconds, signal, (part) => {
    const mix = (key) => Math.round(start[key] + (target[key] - start[key]) * part);
    setShape({ style: target.style, width: mix("width"), height: mix("height"), roundness: mix("roundness") });
  });
}

/** What the island shows by itself when its part of the page arrives. */
const tours = {
  async home(signal) {
    await wait(1600, signal);
    if (state.home.layout === 0) await pressControl("home-layout", "", signal);
  },
  async media(signal) {
    await wait(1500, signal);
    await pressControl("track", "1", signal);
  },
  async clipboard(signal) {
    await wait(1100, signal);
    await pressControl("copy", String(state.clipboard.order.at(-1)), signal);
  },
  async converter(signal) {
    await wait(1100, signal);
    await pressControl("convert", "PDF", signal);
  },
  async notes(signal) {
    await wait(1100, signal);
    if (!state.notes.done[state.notes.selected][1]) await pressControl("note-item", "1", signal);
  },
  async teleprompter(signal) {
    await wait(900, signal);
    if (!state.teleprompter.isRunning) await pressControl("teleprompter", "", signal);
  },
  async monitor(signal) {
    await wait(1300, signal);
    await pressControl("order", "processor", signal);
  },
  async awake(signal) {
    await wait(1000, signal);
    if (!state.awake.mode) await pressControl("awake", "60", signal);
  },
  async focus(signal) {
    await wait(1000, signal);
    if (!state.focus.isRunning) await pressControl("focus", "", signal);
  },
  async controls(signal) {
    await wait(900, signal);
    const move = (name) => (value) => moveSlider(name, value);
    const { volume, brightness } = state.controls;
    try {
      await glide(volume, 100, 800, signal, move("volume"));
      await glide(100, 20, 1300, signal, move("volume"));
      await glide(20, 60, 700, signal, move("volume"));
      await glide(brightness, 15, 1200, signal, move("brightness"));
      await glide(15, 100, 1200, signal, move("brightness"));
    } finally {
      // Leaving halfway must not keep the rest of the page dark.
      move("volume")(60);
      move("brightness")(100);
    }
  },
  async yours(signal) {
    await wait(700, signal);
    await morph({ style: "notch", width: 280, height: 44, roundness: 100 }, 900, signal);
    await wait(250, signal);
    await morph({ style: "pill", width: 110, height: 34, roundness: 100 }, 900, signal);
    await wait(900, signal);
    await morph({ style: "notch", width: 180, height: 36, roundness: 60 }, 900, signal);
  },
};

const reducedMotion = matchMedia("(prefers-reduced-motion: reduce)");
let controller = new AbortController();

export function stopTour() {
  controller.abort();
}

export function startTour(name) {
  stopTour();
  if (!tours[name] || reducedMotion.matches) return;
  controller = new AbortController();
  const { signal } = controller;
  tours[name](signal).catch((error) => {
    if (!signal.aborted) throw error;
  });
}
