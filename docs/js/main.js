import { createChart } from "./chart.js";
import { startClock } from "./demos.js";
import { closeIsland, currentShape, openIsland, renderIsland, startIsland } from "./island.js";
import { onLanguageChange, startLanguageSwitch } from "./language.js";
import { refreshModules, startModules } from "./modules.js";
import { state, subscribe, update } from "./state.js";

const canvas = document.querySelector("#water");
const chart = createChart(canvas);
let isScheduled = false;

function drawWater() {
  const shape = currentShape();
  if (!chart || isScheduled || !shape || scrollY > canvas.clientHeight) return;
  isScheduled = true;
  requestAnimationFrame(() => {
    isScheduled = false;
    chart.draw({ ...currentShape(), top: currentShape().top + scrollY, daylight: state.controls.brightness / 100 });
  });
}

canvas.classList.toggle("is-ready", chart !== null);
new ResizeObserver(() => {
  chart?.resize();
  drawWater();
}).observe(canvas);
addEventListener("scroll", drawWater, { passive: true });

startLanguageSwitch(document.querySelectorAll("[name=language]"));
startIsland(drawWater);
startModules();
startClock();
subscribe(renderIsland);
onLanguageChange(() => {
  renderIsland();
  refreshModules();
});

// Links can ask for a state, such as ?island=focus, ?island=closed or ?display=pill.
const query = new URLSearchParams(location.search);
const requested = query.get("island");
if (query.get("display") === "pill") update((current) => { current.hasNotch = false; });

for (const choice of document.querySelectorAll("[name=display]")) {
  choice.checked = (choice.value === "notch") === state.hasNotch;
  choice.addEventListener("change", () => update((current) => { current.hasNotch = choice.value === "notch"; }));
}

if (requested !== "closed" && scrollY < 40) {
  setTimeout(() => openIsland(state.modules.some(({ id }) => id === requested) ? requested : "media"), 700);
}
