import { icon } from "./icons.js";
import { t } from "./language.js";

const reducedMotion = matchMedia("(prefers-reduced-motion: reduce)");

/** What the recording shows from each second on. */
const chapters = [
  [0, ["Point at the notch and it opens", "Apunta al notch y se abre"]],
  [2.1, ["Drag out anything you copied", "Arrastra lo que hayas copiado"]],
  [5.8, ["Your apps and actions, one click away", "Tus apps y acciones, a un clic"]],
  [7, ["Keep your Mac awake", "Mantén tu Mac despierta"]],
  [10.8, ["Volume, brightness and sound output", "Volumen, brillo y salida de sonido"]],
  [16.3, ["Focus in sessions", "Concéntrate por sesiones"]],
  [22.3, ["Your day at a glance", "Tu día de un vistazo"]],
  [25, ["Battery, power and network alerts", "Avisos de batería, energía y red"]],
  [26.6, ["A teleprompter next to the camera", "Un teleprompter junto a la cámara"]],
  [31.1, ["Drop a file to convert it", "Suelta un archivo para convertirlo"]],
  [35.5, ["And drag the result wherever you want", "Y arrastra el resultado a donde quieras"]],
  [41.1, ["What your Mac is busy with", "En qué se ocupa tu Mac"]],
  [44.6, ["Notes without leaving your work", "Notas sin dejar lo que haces"]],
  [49.1, ["Checklists too", "También listas de tareas"]],
];

let isEnlarged = false;

const chapterAt = (time) => chapters.findLast(([start]) => time >= start)[1];

/** A screen recording of the real app. It plays in the open island, which can grow into a large screen. */
export const film = {
  title: ["Demo", "Demo"],
  render: () => `<div class="film">
    <video src="assets/demo.mp4" poster="assets/demo.jpg" width="1440" height="900" preload="none" muted loop playsinline></video>
    <input type="range" min="0" max="1" step="any" value="0">
    <div class="film-bar">
      <button type="button" data-action="film" data-value="toggle">${icon("play")}</button>
      <p></p>
      <button type="button" data-action="film" data-value="resize"></button>
      <button type="button" data-action="film" data-value="close">${icon("close")}</button>
    </div>
  </div>`,
};

/** Enlarged, the film fills the window except for the controls and a margin. */
export function filmWidth(normal) {
  return isEnlarged ? Math.max(Math.min(innerWidth - 48, (innerHeight - 168) * 1.6), normal) : normal;
}

export function resizeFilm() {
  isEnlarged = !isEnlarged;
}

export function startFilm(container) {
  isEnlarged = false;
  const video = container.querySelector("video");
  video.muted = true;
  for (const event of ["timeupdate", "play", "pause"]) video.addEventListener(event, () => refreshFilm(container));
  container.querySelector("input").addEventListener("input", ({ target }) => {
    if (video.duration) video.currentTime = target.value * video.duration;
  });
  video.addEventListener("click", () => toggleFilm(container));
  refreshFilm(container);
  if (!reducedMotion.matches) video.play().catch(() => {});
}

export function toggleFilm(container) {
  const video = container.querySelector("video");
  if (video.paused) video.play().catch(() => {});
  else video.pause();
}

/** Only touches what changed, because the time updates several times per second. */
export function refreshFilm(container) {
  const video = container.querySelector("video");
  // The page that slides away still reports its time for a moment.
  if (!video) return;
  const caption = container.querySelector(".film-bar p");
  const [toggle, resize, close] = container.querySelectorAll(".film-bar button");
  const text = t(chapterAt(video.currentTime));
  if (caption.textContent !== text) caption.textContent = text;
  const label = t(video.paused ? ["Play", "Reproducir"] : ["Pause", "Pausar"]);
  if (toggle.ariaLabel !== label) {
    toggle.ariaLabel = label;
    toggle.innerHTML = icon(video.paused ? "play" : "pause");
  }
  const size = t(isEnlarged ? ["Make smaller", "Reducir"] : ["Enlarge", "Ampliar"]);
  if (resize.ariaLabel !== size) {
    resize.ariaLabel = size;
    resize.title = size;
    resize.innerHTML = icon(isEnlarged ? "shrink" : "enlarge");
  }
  const position = container.querySelector(".film input");
  const played = video.duration ? video.currentTime / video.duration : 0;
  position.value = played;
  position.style.setProperty("--played", `${played * 100}%`);
  position.ariaLabel = t(["Position in the video", "Posición en el video"]);
  close.ariaLabel = t(["Close", "Cerrar"]);
  video.ariaLabel = t(["Tahiti on a Mac, without sound", "Tahití en una Mac, sin sonido"]);
}
