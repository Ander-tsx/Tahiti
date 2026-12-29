const listeners = new Set();

export const modules = [
  "home", "media", "clipboard", "converter", "notes", "actions", "awake", "controls", "focus", "agenda", "teleprompter", "mirror",
  "monitor", "alerts",
];

export const state = {
  isNight: false,
  shape: { style: "notch", width: 180, height: 36, roundness: 60 },
  /** The demo that owns the closed island. */
  activity: "media",
  /** How the widgets of Home are arranged, one of two samples. */
  home: { layout: 0 },
  media: { isPlaying: true, track: 0, elapsed: 47 },
  clipboard: { order: [0, 1, 2], copied: null },
  /** The format the sample file was converted to. */
  converter: { format: null },
  notes: { selected: 0, done: [[true, false, false], [true, true, false]] },
  teleprompter: { isRunning: false },
  monitor: { order: "memory" },
  awake: { mode: null, until: 0 },
  controls: { volume: 60, brightness: 100 },
  focus: { isRunning: false, left: 25 * 60 },
  /** The macOS version whose first launch the guide explains. */
  system: "15",
};

export function subscribe(listener) {
  listeners.add(listener);
}

/** Changes the state and redraws. `isTick` marks clock updates, which only refresh the live numbers. */
export function update(change, { isTick = false } = {}) {
  change(state);
  for (const listener of listeners) listener({ isTick });
}
