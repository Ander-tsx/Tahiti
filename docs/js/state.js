const listeners = new Set();

export const state = {
  modules: ["media", "clipboard", "actions", "awake", "controls", "focus", "agenda", "mirror", "alerts"]
    .map((id) => ({ id, isOn: true })),
  hasNotch: true,
  /** The demo that owns the closed island. */
  activity: "media",
  media: { isPlaying: true, track: 0, elapsed: 47 },
  clipboard: { order: [0, 1, 2], copied: null },
  awake: { mode: null, until: 0 },
  controls: { volume: 60, brightness: 100 },
  focus: { isRunning: false, left: 25 * 60 },
};

export const enabledModules = () => state.modules.filter((module) => module.isOn).map((module) => module.id);

export function subscribe(listener) {
  listeners.add(listener);
}

/** Changes the state and redraws. `isTick` marks clock updates, which only refresh the live numbers. */
export function update(change, { isTick = false } = {}) {
  change(state);
  for (const listener of listeners) listener({ isTick });
}
