const listeners = new Set();
const root = document.documentElement;

export const language = () => root.lang;

/** Picks the current language from an [English, Spanish] pair. */
export const t = ([english, spanish]) => (language() === "es" ? spanish : english);

export function onLanguageChange(listener) {
  listeners.add(listener);
}

function applyTitle() {
  document.title = t(["Tahiti: an island for the top of your Mac", "Tahití: una isla en lo alto de tu Mac"]);
}

export function startLanguageSwitch(buttons) {
  const refresh = () => {
    applyTitle();
    for (const button of buttons) button.setAttribute("aria-pressed", String(button.value === language()));
  };
  for (const button of buttons) {
    button.addEventListener("click", () => {
      root.lang = button.value;
      try {
        localStorage.setItem("language", button.value);
      } catch {
        // Private windows can refuse storage; the choice then lasts for this visit only.
      }
      refresh();
      for (const listener of listeners) listener();
    });
  }
  refresh();
}
