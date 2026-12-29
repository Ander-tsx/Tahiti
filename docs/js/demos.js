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

/** Lines written for this page. */
const lyrics = [
  ["The tide forgets my name", "La marea olvida mi nombre"],
  ["and brings it back by morning", "y lo trae de vuelta al alba"],
  ["Leave the lights along the shore", "Deja luces en la orilla"],
  ["I am slowly coming home", "que despacio voy llegando"],
];

const formats = ["JPEG", "HEIC", "WebP", "PDF"];

const notes = [
  {
    title: ["Trip to Tahiti", "Viaje a Tahití"], tag: ["#travel", "#viaje"],
    items: [
      ["Book the flight", "Reservar el vuelo"], ["Renew the passport", "Renovar el pasaporte"],
      ["Find a place near the lagoon", "Buscar un lugar junto a la laguna"],
    ],
  },
  {
    title: ["Launch day", "Día del lanzamiento"], tag: ["#work", "#trabajo"],
    items: [
      ["Record the demo", "Grabar la demo"], ["Write the notes", "Escribir las notas"],
      ["Tell everyone", "Contárselo a todos"],
    ],
  },
];

const script = [
  "Good morning, and thank you for coming. Today I want to show you something small that changed how I work. It lives at the top of the screen, right where I am looking now, and it stays out of the way until I need it.",
  "Buenos días y gracias por venir. Hoy quiero mostrarles algo pequeño que cambió mi forma de trabajar. Vive en lo alto de la pantalla, justo donde miro ahora, y no estorba hasta que la necesito.",
];

const apps = [
  { name: ["Browser", "Navegador"], memory: 2.4, processor: 6 },
  { name: ["Photo editor", "Editor de fotos"], memory: 1.7, processor: 31 },
  { name: ["Music", "Música"], memory: 0.4, processor: 2 },
];

const durations = [
  { value: "always", minutes: 0, label: ["No limit", "Sin límite"] },
  { value: "30", minutes: 30, label: ["30 min", "30 min"] },
  { value: "60", minutes: 60, label: ["1 h", "1 h"] },
  { value: "120", minutes: 120, label: ["2 h", "2 h"] },
];

const notices = [
  { value: "plug", label: ["Charger connected", "Cargador conectado"] },
  { value: "headphones", label: ["AirPods Pro", "AirPods Pro"] },
  { value: "battery", label: ["Low battery", "Batería baja"] },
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

const lyricAt = (seconds) => t(lyrics[Math.floor(seconds / 5) % lyrics.length]);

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

/** The arrangement on screen, so that only a new one moves in. */
let drawnLayout = 0;

export const demos = {
  home: {
    title: ["Home", "Inicio"],
    render() {
      const { home, media, awake, isNight } = state;
      const { title, artist } = tracks[media.track];
      const isFresh = drawnLayout !== home.layout;
      drawnLayout = home.layout;
      const toggle = media.isPlaying ? t(["Pause", "Pausar"]) : t(["Play", "Reproducir"]);
      const player = `<li class="${home.layout ? "wide" : "large"} player">${art()}<p><b>${title}</b><span class="soft">${artist}</span></p>
        ${button("play", "", icon(media.isPlaying ? "pause" : "play"), `aria-label="${toggle}"`)}</li>`;
      const keepAwake = `<li class="${awake.mode ? "is-on" : ""}">${button("awake", "always",
        `<span class="lamp" aria-hidden="true"></span><b>${awake.mode ? t(["Awake", "Despierta"]) : t(["Keep Awake", "Sin reposo"])}</b>`,
        `aria-pressed="${awake.mode !== null}"`)}</li>`;
      const battery = `<li class="stat">${icon("battery")}<b>82%</b><span class="soft">${t(["Battery", "Batería"])}</span></li>`;
      const timer = `<li class="tall">${button("focus", "", `<span class="ring" data-live="ring" style="--done:${1 - state.focus.left / 1500}">
        <span data-live="left">${clock(state.focus.left)}</span></span><b>${t(["Focus", "Enfoque"])}</b>`)}</li>`;
      const shortcuts = `<li class="wide pair">
        ${button("theme", "", `${icon(isNight ? "sun" : "moon")}<span>${t(["Dark Mode", "Modo oscuro"])}</span>`)}
        ${button("visit", "", `${icon("globe")}<span>GitHub</span>`)}</li>`;
      const widgets = home.layout ? [player, timer, keepAwake, shortcuts, battery] : [player, keepAwake, battery, shortcuts];
      return `<div class="home-page"><ul class="widgets ${isFresh ? "is-fresh" : ""}">${widgets.join("")}</ul>
        ${button("home-layout", "", icon("pencil"), `aria-label="${t(["Rearrange", "Reacomodar"])}" title="${t(["Rearrange", "Reacomodar"])}"`)}</div>`;
    },
    live: () => demos.focus.live(),
  },

  media: {
    title: ["Now Playing", "Ahora suena"],
    render() {
      const { track, isPlaying, elapsed } = state.media;
      const { title, artist, length } = tracks[track];
      const toggle = isPlaying ? t(["Pause", "Pausar"]) : t(["Play", "Reproducir"]);
      return `<div class="media">${art()}<div class="media-body">
        <p class="strong">${title}</p><p class="soft">${artist}</p>
        <p class="lyric" data-live="lyric">${lyricAt(elapsed)}</p>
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
      lyric: lyricAt(state.media.elapsed),
      progress: { width: `${(state.media.elapsed / tracks[state.media.track].length) * 100}%` },
    }),
    activity: () => [art(), `<span class="bars" aria-hidden="true"><i></i><i></i><i></i><i></i></span>`],
  },

  clipboard: {
    title: ["Clipboard", "Portapapeles"],
    render() {
      const { order, copied } = state.clipboard;
      const items = order.map((index) => `<li class="${copied === index ? "is-new" : ""}">${button("copy", index, `<span>${t(clips[index])}</span>
        <em>${copied === index ? t(["Copied", "Copiado"]) : t(["Copy", "Copiar"])}</em>`)}</li>`);
      return `<ul class="clips">${items.join("")}</ul>
        <p class="skipped">${icon("lock")}${t([
          "The app never saves passwords marked as private.",
          "La app nunca guarda las contraseñas marcadas como privadas.",
        ])}</p>`;
    },
  },

  converter: {
    title: ["Converter", "Conversor"],
    render() {
      const { format } = state.converter;
      const name = `${t(["Beach", "Playa"])}.${(format ?? "png").toLowerCase()}`;
      const choices = formats.map((value) => button("convert", value, value, `aria-pressed="${format === value}"`));
      return `<div class="converter"><p class="file ${format ? "is-done" : ""}">${icon("file")}<b>${name}</b></p>
        <div><p class="strong">${format ? t(["Ready", "Listo"]) : t(["Convert to", "Convertir a"])}</p>
          <p class="soft">${format
            ? t(["In the app you drag it wherever you need it.", "En la app lo arrastras a donde lo necesites."])
            : t(["Images, documents, audio and video.", "Imágenes, documentos, audio y video."])}</p>
          <div class="choices">${choices.join("")}</div></div></div>`;
    },
  },

  notes: {
    title: ["Notes", "Notas"],
    render() {
      const { selected, done } = state.notes;
      const list = notes.map(({ title, tag }, index) => button("note", index,
        `<b>${t(title)}</b><span class="soft">${done[index].filter(Boolean).length}/${done[index].length} ${t(tag)}</span>`,
        `aria-current="${index === selected}"`));
      const items = notes[selected].items.map((item, index) => {
        const isDone = done[selected][index];
        return `<li>${button("note-item", index, `${icon(isDone ? "boxed" : "box")}<span>${t(item)}</span>`,
          `role="checkbox" aria-checked="${isDone}"`)}</li>`;
      });
      return `<div class="notes"><div class="note-list">${list.join("")}</div>
        <div class="note"><p class="strong">${t(notes[selected].title)} <span>${t(notes[selected].tag)}</span></p>
          <ul>${items.join("")}</ul></div></div>`;
    },
  },

  teleprompter: {
    title: ["Teleprompter", "Teleprompter"],
    render() {
      const { isRunning } = state.teleprompter;
      const label = isRunning ? t(["Pause", "Pausar"]) : t(["Start", "Iniciar"]);
      return `<div class="teleprompter ${isRunning ? "is-running" : ""}"><div class="script"><p>${t(script)}</p></div>
        <div class="row">${button("teleprompter", "", `${icon(isRunning ? "pause" : "play")}<span>${label}</span>`, `class="prominent"`)}
          <p class="soft">${t(["You read it while looking at the camera.", "Lo lees mirando a la cámara."])}</p></div></div>`;
    },
  },

  monitor: {
    title: ["System", "Sistema"],
    render() {
      const { order } = state.monitor;
      const tile = (symbol, label, value, share) => `<li>${icon(symbol)}<span>${t(label)}</span><b>${value}</b>
        <i class="track"><i style="width:${share}%"></i></i></li>`;
      const rows = [...apps].sort((a, b) => b[order] - a[order]).map((app) => `<li><span>${t(app.name)}</span>
        <b>${order === "memory" ? `${app.memory} GB` : `${app.processor}%`}</b></li>`);
      return `<div class="monitor"><ul class="gauges">
          ${tile("monitor", ["Processor", "Procesador"], "24%", 24)}${tile("memory", ["Memory", "Memoria"], "6.1 GB", 76)}
          ${tile("network", ["Network", "Red"], "2.3 MB/s", 38)}${tile("battery", ["Battery", "Batería"], "82%", 82)}</ul>
        <div class="usage"><div class="choices two">
          ${button("order", "memory", t(["Memory", "Memoria"]), `aria-pressed="${order === "memory"}"`)}
          ${button("order", "processor", t(["Processor", "Procesador"]), `aria-pressed="${order === "processor"}"`)}</div>
          <ul>${rows.join("")}</ul></div></div>`;
    },
  },

  actions: {
    title: ["Quick Actions", "Acciones"],
    render() {
      const { isNight } = state;
      return `<div class="tiles">
        ${button("theme", "", `${icon(isNight ? "sun" : "moon")}<span>${t(["Dark Mode", "Modo oscuro"])}</span>`)}
        ${button("visit", "", `${icon("globe")}<span>github.com</span>`)}
        ${button("notice", "command", `${icon("command")}<span>${t(noticeText.command)}</span>`)}
        ${button("notice", "shortcut", `${icon("shortcut")}<span>${t(noticeText.shortcut)}</span>`)}
      </div>`;
    },
  },

  awake: {
    title: ["Keep Awake", "Sin reposo"],
    render() {
      const { mode } = state.awake;
      const options = durations.map(({ value, label }) =>
        button("awake", value, t(label), `aria-pressed="${mode === value}"`));
      return `<div class="awake ${mode ? "is-on" : ""}"><span class="lamp" aria-hidden="true"></span>
        <div><p class="strong">${mode ? t(["Awake", "Despierta"]) : t(["Off", "Desactivado"])}</p>
        <p class="soft" data-live="awake">${demos.awake.live().awake}</p></div>
        <div class="choices">${options.join("")}</div></div>`;
    },
    live() {
      const { mode } = state.awake;
      if (!mode) return { awake: t(["Choose how long to keep it awake", "Elige cuánto tiempo debe seguir despierta"]) };
      if (mode === "always") return { awake: t(["Until you turn it off", "Hasta que lo desactives"]) };
      return { awake: t([`${clock(awakeLeft())} left`, `Quedan ${clock(awakeLeft())}`]) };
    },
    activity: () => [
      `<span class="lamp small" aria-hidden="true"></span>`,
      state.awake.mode === "always" ? icon("infinity") : `<span data-live="short">${clock(awakeLeft())}</span>`,
    ],
  },

  controls: {
    title: ["Controls", "Controles"],
    render: () => `<div class="sliders">
      ${slider("volume", "speaker", t(["Volume", "Volumen"]))}
      ${slider("brightness", "sun", t(["Brightness", "Brillo"]))}
    </div>`,
  },

  focus: {
    title: ["Focus", "Enfoque"],
    render() {
      const { isRunning, left } = state.focus;
      const label = isRunning ? t(["Pause", "Pausar"]) : t(["Start", "Iniciar"]);
      return `<div class="focus"><span class="ring" data-live="ring" style="--done:${1 - left / 1500}">
          <span data-live="left">${clock(left)}</span></span>
        <div><p class="strong">${t(["Focus", "Enfoque"])}</p>
          <p class="soft">${t(["Start it and the sea goes quiet.", "Inícialo y el mar se calma."])}</p>
          <div class="row">${button("focus", "", label, `class="prominent"`)}
          ${button("focus-reset", "", t(["Reset", "Restablecer"]))}</div></div></div>`;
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
  command: ["Build Site", "Compilar sitio"],
  shortcut: ["Morning Routine", "Rutina matutina"],
  ...Object.fromEntries(notices.map(({ value, label }) => [value, label])),
};

const finishedActions = ["command", "shortcut"];

export const noticeContent = (value) =>
  `${icon(finishedActions.includes(value) ? "check" : value)}<span>${t(noticeText[value])}</span>`;

/** Actions on demo content. `notice` is handled by the island because it closes the panel. */
export const actions = {
  "home-layout": () => update(({ home }) => { home.layout = 1 - home.layout; }),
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
  convert: (value) => update(({ converter }) => { converter.format = value; }),
  note: (value) => update((current) => { current.notes.selected = Number(value); }),
  "note-item": (value) => update((current) => {
    const done = current.notes.done[current.notes.selected];
    done[value] = !done[value];
  }),
  teleprompter: () => update(({ teleprompter }) => { teleprompter.isRunning = !teleprompter.isRunning; }),
  order: (value) => update(({ monitor }) => { monitor.order = value; }),
  theme: () => update((current) => { current.isNight = !current.isNight; }),
  visit: () => window.open("https://github.com/Ander-tsx/Tahiti", "_blank", "noopener"),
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
  system: (value) => update((current) => { current.system = value; }),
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
