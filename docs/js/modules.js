import { icon } from "./icons.js";
import { openIsland } from "./island.js";
import { t } from "./language.js";
import { demos } from "./demos.js";
import { state, update } from "./state.js";

const list = document.querySelector("#modules");
const reducedMotion = matchMedia("(prefers-reduced-motion: reduce)");

function refreshButtons() {
  const rows = [...list.children];
  rows.forEach((row, index) => {
    const module = state.modules.find(({ id }) => id === row.dataset.module);
    const title = t(demos[module.id].title);
    const [up, down] = row.querySelectorAll("[data-move]");
    up.disabled = index === 0;
    down.disabled = index === rows.length - 1;
    up.setAttribute("aria-label", t([`Move ${title} up`, `Subir ${title}`]));
    down.setAttribute("aria-label", t([`Move ${title} down`, `Bajar ${title}`]));
    const toggle = row.querySelector("[role=switch]");
    toggle.checked = module.isOn;
    toggle.setAttribute("aria-label", title);
    row.querySelector(".try").disabled = !module.isOn;
    row.classList.toggle("is-off", !module.isOn);
  });
}

function move(row, step) {
  const from = state.modules.findIndex(({ id }) => id === row.dataset.module);
  const to = from + step;
  if (to < 0 || to >= state.modules.length) return;
  const before = new Map([...list.children].map((item) => [item, item.offsetTop]));
  update(({ modules }) => { modules.splice(to, 0, modules.splice(from, 1)[0]); });
  for (const { id } of state.modules) list.append(list.querySelector(`[data-module="${id}"]`));
  refreshButtons();
  if (reducedMotion.matches) return;
  for (const [item, top] of before) {
    const distance = top - item.offsetTop;
    if (distance) {
      item.animate(
        [{ transform: `translateY(${distance}px)` }, { transform: "none" }],
        { duration: 320, easing: "cubic-bezier(.2, .8, .2, 1)" },
      );
    }
  }
}

export function startModules() {
  for (const row of list.children) {
    row.querySelector(".symbol").innerHTML = icon(row.dataset.module);
    const [up, down] = row.querySelectorAll("[data-move]");
    up.innerHTML = icon("up");
    down.innerHTML = icon("down");
  }
  list.addEventListener("click", ({ target }) => {
    const row = target.closest("[data-module]");
    const mover = target.closest("[data-move]");
    if (mover) {
      move(row, Number(mover.dataset.move));
      const other = row.querySelector("[data-move]:not(:disabled)");
      (mover.disabled ? other : mover).focus({ preventScroll: true });
    } else if (target.closest(".try")) {
      openIsland(row.dataset.module);
    }
  });
  list.addEventListener("change", ({ target }) => {
    const id = target.closest("[data-module]").dataset.module;
    update(({ modules }) => { modules.find((module) => module.id === id).isOn = target.checked; });
    refreshButtons();
  });
  refreshButtons();
}

export { refreshButtons as refreshModules };
