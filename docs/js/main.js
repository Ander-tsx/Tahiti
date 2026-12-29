import { startClock } from "./demos.js";
import { holdIsland, renderIsland, startIsland } from "./island.js";
import { onLanguageChange, startLanguageSwitch } from "./language.js";
import { startScene } from "./scene.js";
import { subscribe, update } from "./state.js";

const root = document.documentElement;
const form = document.querySelector(".shape");

function startShapeControls() {
  form.addEventListener("submit", (event) => event.preventDefault());
  form.addEventListener("input", () => update((current) => {
    const values = new FormData(form);
    current.shape = {
      style: values.get("style"),
      width: Number(values.get("width")),
      height: Number(values.get("height")),
      roundness: Number(values.get("roundness")),
    };
  }));
}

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

function followScenes(onChange) {
  const scenes = [...document.querySelectorAll(".scene, footer")];
  let current = null;
  const refresh = () => {
    const middle = innerHeight * 0.5;
    const scene = scenes.findLast((candidate) => candidate.getBoundingClientRect().top <= middle) ?? scenes[0];
    if (scene === current) return;
    current?.classList.remove("is-current");
    scene.classList.add("is-current");
    current = scene;
    holdIsland(scene.dataset.module ?? null);
    onChange(scene);
  };
  addEventListener("scroll", refresh, { passive: true });
  addEventListener("resize", refresh);
  refresh();
}

startLanguageSwitch(document.querySelectorAll(".languages button"));
const sea = await startScene(document.querySelector("#sea")).catch((error) => {
  console.warn("Showing the still sea:", error.message);
  return null;
});
root.classList.toggle("is-alive", sea !== null);
startIsland((shape) => sea?.setIsland(shape));
startShapeControls();
startButtons();
followScenes((scene) => sea?.show(scene));
subscribe(renderIsland);
onLanguageChange(() => {
  renderIsland();
  sea?.redrawWords();
});
startClock();
