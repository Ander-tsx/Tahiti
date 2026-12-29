import { startClock } from "./demos.js";
import { startEditor } from "./editor.js";
import { holdIsland, openIsland, renderIsland, startIsland } from "./island.js";
import { onLanguageChange, startLanguageSwitch } from "./language.js";
import { startScene } from "./scene.js";
import { startSound } from "./sound.js";
import { state, subscribe } from "./state.js";
import { startTour, stopTour } from "./tour.js";

const root = document.documentElement;

/** Buttons lean towards the pointer and fill with water from where it came in. */
function startButtons() {
  if (!matchMedia("(hover: hover) and (prefers-reduced-motion: no-preference)").matches) return;
  for (const button of document.querySelectorAll(".action")) {
    const place = ({ clientX, clientY }) => {
      const { left, top, width, height } = button.getBoundingClientRect();
      return [clientX - left, clientY - top, width, height];
    };
    button.addEventListener("pointerenter", (event) => {
      const [x, y] = place(event);
      button.style.setProperty("--x", `${x}px`);
      button.style.setProperty("--y", `${y}px`);
    });
    button.addEventListener("pointermove", (event) => {
      const [x, y, width, height] = place(event);
      button.style.setProperty("--pull-x", `${(x - width / 2) * 0.12}px`);
      button.style.setProperty("--pull-y", `${(y - height / 2) * 0.25}px`);
    });
    button.addEventListener("pointerleave", () => {
      button.style.removeProperty("--pull-x");
      button.style.removeProperty("--pull-y");
    });
  }
}

/** The first demo answers the first turn of the wheel; the rest wait until their part of the page is close. */
function followScenes(onChange) {
  const scenes = [...document.querySelectorAll(".scene, footer")];
  let current = null;
  const refresh = () => {
    const isNear = (scene, index) =>
      index === 0 || scene.getBoundingClientRect().top <= innerHeight * (index === 1 ? 0.9 : 0.55);
    const scene = scenes.findLast(isNear);
    if (scene === current) return;
    current?.classList.remove("is-current");
    scene.classList.add("is-current");
    current = scene;
    onChange(scene);
  };
  addEventListener("scroll", refresh, { passive: true });
  addEventListener("resize", refresh);
  refresh();
}

/** Downloads out of sight, so that the page and its guide stay whatever the server answers. */
function download(address) {
  const frame = document.createElement("iframe");
  frame.hidden = true;
  frame.src = address;
  document.body.append(frame);
  setTimeout(() => frame.remove(), 60_000);
}

/** Help opens in the island. Without scripts, the same links lead to the readme. */
function startGuides() {
  for (const link of document.querySelectorAll("[data-guide]")) {
    link.addEventListener("click", (event) => {
      event.preventDefault();
      if (link.matches("[data-download]")) download(link.href);
      stopTour();
      openIsland(link.dataset.guide, { movesFocus: event.detail === 0 });
    });
  }
}

/** The recording plays inside the island. Its address, #demo, can be shared. */
function startFilmLinks() {
  const open = (movesFocus) => {
    stopTour();
    openIsland("film", { movesFocus });
  };
  for (const link of document.querySelectorAll("[data-film]")) {
    link.addEventListener("click", (event) => {
      event.preventDefault();
      open(event.detail === 0);
    });
  }
  if (location.hash === "#demo") open(false);
}

/** Text on the sand turns white when the visitor dims the sun. */
function followLight() {
  root.classList.toggle("is-dim", state.isNight || state.controls.brightness < 55);
}

function useStillSea() {
  root.classList.remove("is-alive");
  root.classList.add("is-still");
  for (const caption of document.querySelectorAll(".caption")) caption.removeAttribute("style");
}

startLanguageSwitch(document.querySelectorAll(".languages button"));
const sea = await startScene(document.querySelector("#sea"), { onGiveUp: useStillSea }).catch((error) => {
  console.warn("Showing the still sea:", error.message);
  useStillSea();
  return null;
});
if (sea) root.classList.add("is-alive");
startIsland((shape) => sea?.setIsland(shape));
startEditor();
startButtons();
startGuides();
startSound(document.querySelector(".sound"), sea?.now ?? (() => performance.now() / 1000));
document.querySelector("#island").addEventListener("pointerdown", stopTour);
document.querySelector("#island").addEventListener("keydown", stopTour);
document.querySelector(".editor").addEventListener("pointerdown", stopTour);
followScenes((scene) => {
  const { module, tour } = scene.dataset;
  stopTour();
  sea?.show(scene);
  holdIsland(module ?? null, () => startTour(module));
  if (tour) startTour(tour);
});
startFilmLinks();
subscribe(renderIsland);
subscribe(followLight);
onLanguageChange(() => {
  renderIsland();
  sea?.redrawWords();
});
startClock();
document.querySelector("[data-year]").textContent = new Date().getFullYear();
