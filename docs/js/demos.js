import { icon } from "./icons.js";
import { language, t } from "./language.js";
import { state, update } from "./state.js";

const tracks = [
  { title: "Outer Reef", artist: "Slow Tide", length: 214 },
  { title: "Black Sand", artist: "Slow Tide", length: 187 },
  { title: "Low Lamps", artist: "Harbour Hours", length: 241 },
];

const clips = [
  ["Gate B12, boarding 18:40", "Puerta B12, abordaje 18:40"],
  ["https://github.com/Ander-tsx/Tahiti", "https://github.com/Ander-tsx/Tahiti"],
  ["The meeting moved to Thursday at ten.", "La reunión pasó al jueves a las diez."],
];

const durations = [
  { value: "always", minutes: 0, label: ["No limit", "Sin límite"] },
  { value: "30", minutes: 30, label: ["30 min", "30 min"] },
  { value: "60", minutes: 60, label: ["1 hour", "1 hora"] },
  { value: "120", minutes: 120, label: ["2 hours", "2 horas"] },
];

const notices = [
  { value: "plug", label: ["Power connected", "Corriente conectada"] },
  { value: "headphones", label: ["Headphones connected", "Audífonos conectados"] },
  { value: "battery", label: ["Battery at 20%", "Batería al 20 %"] },
];

export const clock = (seconds) => {
  const whole = Math.max(0, Math.round(seconds));
  const hours = Math.floor(whole / 3600);
  const minutes = Math.floor((whole % 3600) / 60);
  const pad = (value) => String(value).padStart(2, "0");
  return hours ? `${hours}:${pad(minutes)}:${pad(whole % 60)}` : `${minutes}:${pad(whole % 60)}`;
};

const awakeLeft = () => (state.awake.until - Date.now()) / 1000;

const button = (action, value, content, attributes = "") =>
  `<button type="button" data-action="${action}" data-value="${value}" ${attributes}>${content}</button>`;

const art = () => `<span class="art art-${state.media.track}" aria-hidden="true"></span>`;

const slider = (name, symbol, label) => `
  <label class="slider">${icon(symbol)}<span class="hidden">${label}</span>
    <input type="range" min="0" max="100" value="${state.controls[name]}" data-slider="${name}"
      style="--value:${state.controls[name]}%"></label>`;

function finish(id) {
  if (state.activity === id) state.activity = state.media.isPlaying ? "media" : null;
}

function changeTrack(step) {
  update(({ media }) => {
    media.track = (media.track + step + tracks.length) % tracks.length;
    media.elapsed = 0;
  });
}

function eventTime(hours, minutes) {
  const date = new Date();
  date.setHours(hours, minutes, 0, 0);
  return date.toLocaleTimeString(language(), { hour: "numeric", minute: "2-digit" });
}

export const demos = {
  media: {
    title: ["Now Playing", "En reproducción"],
    render() {
      const { track, isPlaying, elapsed } = state.media;
      const { title, artist, length } = tracks[track];
      const toggle = isPlaying ? t(["Pause", "Pausar"]) : t(["Play", "Reproducir"]);
      return `<div class="media">${art()}<div class="media-body">
        <p class="strong">${title}</p><p class="soft">${artist}</p>
        <div class="progress"><span data-live="elapsed">${clock(elapsed)}</span>
          <span class="track"><i data-live="progress" style="width:${(elapsed / length) * 100}%"></i></span>
          <span>${clock(length)}</span></div>
        <div class="transport">
          ${button("track", -1, icon("previous"), `aria-label="${t(["Previous track", "Pista anterior"])}"`)}
          ${button("play", "", icon(isPlaying ? "pause" : "play"), `class="large" aria-label="${toggle}"`)}
          ${button("track", 1, icon("next"), `aria-label="${t(["Next track", "Pista siguiente"])}"`)}
        </div></div></div>`;
    },
    live: () => ({
      elapsed: clock(state.media.elapsed),
      progress: { width: `${(state.media.elapsed / tracks[state.media.track].length) * 100}%` },
    }),
    activity: () => [art(), `<span class="bars" aria-hidden="true"><i></i><i></i><i></i><i></i></span>`],
  },

  clipboard: {
    title: ["Clipboard", "Portapapeles"],
    render() {
      const { order, copied } = state.clipboard;
      const items = order.map((index) => `<li>${button("copy", index, `<span>${t(clips[index])}</span>
        <em>${copied === index ? t(["Copied", "Copiado"]) : t(["Copy", "Copiar"])}</em>`)}</li>`);
      return `<ul class="clips">${items.join("")}</ul>
        <p class="skipped">${icon("lock")}${t([
          "A private password was copied. It was not saved.",
          "Se copió una contraseña privada. No se guardó.",
        ])}</p>`;
    },
  },

  actions: {
    title: ["Quick Actions", "Acciones rápidas"],
    render() {
      const isDark = document.documentElement.dataset.theme === "dark";
      const theme = isDark ? t(["Light Mode", "Modo claro"]) : t(["Dark Mode", "Modo oscuro"]);
      return `<div class="tiles">
        ${button("theme", "", `${icon(isDark ? "sun" : "moon")}<span>${theme}</span>`)}
        ${button("notice", "lock", `${icon("lock")}<span>${t(["Lock Screen", "Bloquear pantalla"])}</span>`)}
        ${button("notice", "capture", `${icon("capture")}<span>${t(["Screenshot", "Captura"])}</span>`)}
        ${button("notice", "shortcut", `${icon("shortcut")}<span>${t(["Run Shortcut", "Usar atajo"])}</span>`)}
      </div>`;
    },
  },

  awake: {
    title: ["Keep Awake", "Mantener despierta"],
    render() {
      const { mode } = state.awake;
      const options = durations.map(({ value, label }) =>
        button("awake", value, t(label), `aria-pressed="${mode === value}"`));
      return `<div class="awake ${mode ? "is-on" : ""}"><span class="lamp" aria-hidden="true"></span>
        <div><p class="strong">${mode ? t(["Your Mac is staying awake", "Tu Mac sigue despierta"])
          : t(["Your Mac can sleep", "Tu Mac puede dormir"])}</p>
        <p class="soft" data-live="awake">${demos.awake.live().awake}</p></div>
        <div class="choices">${options.join("")}</div></div>`;
    },
    live() {
      const { mode } = state.awake;
      if (!mode) return { awake: t(["Choose how long to keep it awake", "Elige cuánto tiempo debe seguir despierta"]) };
      if (mode === "always") return { awake: t(["Until you turn it off", "Hasta que lo apagues"]) };
      return { awake: t([`${clock(awakeLeft())} left`, `Quedan ${clock(awakeLeft())}`]) };
    },
    activity: () => [
      `<span class="lamp small" aria-hidden="true"></span>`,
      state.awake.mode === "always" ? t(["On", "Sí"]) : `<span data-live="short">${clock(awakeLeft())}</span>`,
    ],
  },

  controls: {
    title: ["Controls", "Controles"],
    render: () => `<div class="sliders">
      ${slider("volume", "speaker", t(["Volume", "Volumen"]))}
      ${slider("brightness", "sun", t(["Brightness", "Brillo"]))}
      <p class="soft">${t(["Brightness changes the water on this page.", "El brillo cambia el agua de esta página."])}</p>
    </div>`,
  },

  focus: {
    title: ["Focus", "Concentración"],
    render() {
      const { isRunning, left } = state.focus;
      const label = isRunning ? t(["Pause", "Pausar"]) : t(["Start", "Empezar"]);
      return `<div class="focus"><span class="ring" data-live="ring" style="--done:${1 - left / 1500}">
          <span data-live="left">${clock(left)}</span></span>
        <div><p class="strong">${t(["One thing at a time", "Una cosa a la vez"])}</p>
          <p class="soft">${t(["Close the island and the countdown stays in view.",
            "Cierra la isla y la cuenta sigue a la vista."])}</p>
          <div class="row">${button("focus", "", label, `class="prominent"`)}
          ${button("focus-reset", "", t(["Reset", "Reiniciar"]))}</div></div></div>`;
    },
    live: () => ({ left: clock(state.focus.left), ring: { "--done": 1 - state.focus.left / 1500 } }),
    activity: () => [icon("focus"), `<span data-live="short">${clock(state.focus.left)}</span>`],
  },

  agenda: {
    title: ["Agenda", "Agenda"],
    render() {
      const day = new Date().toLocaleDateString(language(), { weekday: "long" });
      const events = [
        [10, 0, ["Design review", "Revisión de diseño"], "lagoon"],
        [13, 30, ["Coffee with Nora", "Café con Nora"], "warm"],
        [16, 0, ["Send the invoice", "Enviar la factura"], "rose"],
      ];
      return `<div class="agenda"><p class="day"><span>${day}</span><b>${new Date().getDate()}</b></p><ul>
        ${events.map(([hours, minutes, title, tint]) => `<li class="${tint}"><span>${t(title)}</span>
          <time>${eventTime(hours, minutes)}</time></li>`).join("")}</ul></div>`;
    },
  },

  mirror: {
    title: ["Mirror", "Espejo"],
    render: () => `<div class="mirror"><span class="glass" aria-hidden="true"><i></i></span>
      <div><p class="strong">${t(["A quick look before the call", "Un vistazo antes de la llamada"])}</p>
      <p class="soft">${t([
        "In the app you see your camera here. This page never asks for it.",
        "En la app ves aquí tu cámara. Esta página nunca la pide.",
      ])}</p></div></div>`,
  },

  alerts: {
    title: ["Alerts", "Avisos"],
    render: () => `<div class="alerts"><p class="soft">${t([
      "Pick one. The island closes and shows it for a moment.",
      "Elige uno. La isla se cierra y lo muestra un momento.",
    ])}</p><div class="tiles three">${notices.map(({ value, label }) =>
      button("notice", value, `${icon(value)}<span>${t(label)}</span>`)).join("")}</div></div>`,
  },
};

const noticeText = {
  lock: ["Screen locked", "Pantalla bloqueada"],
  capture: ["Screenshot saved", "Captura guardada"],
  shortcut: ["Shortcut finished", "Atajo terminado"],
  ...Object.fromEntries(notices.map(({ value, label }) => [value, label])),
};

export const noticeContent = (value) => `${icon(value)}<span>${t(noticeText[value])}</span>`;

/** Actions on demo content. `notice` is handled by the island because it closes the panel. */
export const actions = {
  play: () => update((current) => {
    current.media.isPlaying = !current.media.isPlaying;
    if (current.media.isPlaying) current.activity = "media";
    else finish("media");
  }),
  track: (value) => changeTrack(Number(value)),
  copy: (value) => update(({ clipboard }) => {
    const index = Number(value);
    clipboard.order = [index, ...clipboard.order.filter((other) => other !== index)];
    clipboard.copied = index;
  }),
  theme: () => update(() => {
    const { dataset } = document.documentElement;
    dataset.theme = dataset.theme === "dark" ? "light" : "dark";
  }),
  awake: (value) => update((current) => {
    const isSame = current.awake.mode === value;
    const { minutes } = durations.find((duration) => duration.value === value);
    current.awake = { mode: isSame ? null : value, until: Date.now() + minutes * 60_000 };
    if (isSame) finish("awake");
    else current.activity = "awake";
  }),
  focus: () => update((current) => {
    current.focus.isRunning = !current.focus.isRunning;
    if (current.focus.isRunning) current.activity = "focus";
    else finish("focus");
  }),
  "focus-reset": () => update((current) => {
    current.focus = { isRunning: false, left: 25 * 60 };
    finish("focus");
  }),
};

export function startClock() {
  setInterval(() => {
    const { media, focus, awake } = state;
    if (document.hidden || !(media.isPlaying || focus.isRunning || awake.mode)) return;
    const trackEnded = media.isPlaying && media.elapsed + 1 >= tracks[media.track].length;
    const focusEnded = focus.isRunning && focus.left <= 1;
    const awakeEnded = awake.mode && awake.mode !== "always" && awakeLeft() <= 0;
    update(() => {
      if (media.isPlaying) media.elapsed += 1;
      if (focus.isRunning) focus.left -= 1;
    }, { isTick: true });
    if (trackEnded) changeTrack(1);
    if (focusEnded) actions["focus-reset"]();
    if (awakeEnded) actions.awake(awake.mode);
  }, 1000);
}
