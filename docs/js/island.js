import { actions, demos, noticeContent } from "./demos.js";
import { icon } from "./icons.js";
import { t } from "./language.js";
import { enabledModules, state, update } from "./state.js";

// The same spring as the app: response 0.38 s, damping fraction 0.82.
const stiffness = (2 * Math.PI / 0.38) ** 2;
const damping = 2 * 0.82 * Math.sqrt(stiffness);
const reducedMotion = matchMedia("(prefers-reduced-motion: reduce)");
const canHover = matchMedia("(hover: hover) and (pointer: fine)");
const narrow = matchMedia("(max-width: 700px)");

const element = document.querySelector("#island");
const surface = element.querySelector(".surface");
const pill = element.querySelector(".pill");
const panel = element.querySelector(".panel");
const tabs = element.querySelector(".tabs");
const content = element.querySelector(".content");
const noticeStatus = document.querySelector("#notice-status");

const keys = ["width", "height", "top", "radius"];
let isOpen = false;
let selected = "media";
let notice = null;
let noticeTimer;
let hoverTimer;
let openedAt = 0;
let frame = 0;
let shape = null;
let velocity = { width: 0, height: 0, top: 0, radius: 0 };
let onShape = () => {};

export const currentShape = () => shape;

const hasActivity = () => state.activity !== null && enabledModules().includes(state.activity);

function targetShape() {
  const top = state.hasNotch ? 0 : 5;
  if (isOpen) {
    const width = Math.min(592, innerWidth - 16);
    panel.style.width = `${width}px`;
    return { width, height: panel.offsetHeight, top, radius: 26 };
  }
  const height = state.hasNotch ? 36 : 30;
  const wing = narrow.matches ? 48 : 62;
  if (notice) {
    const width = pill.firstElementChild.offsetWidth + 32;
    return { width, height: state.hasNotch ? 66 : 36, top, radius: state.hasNotch ? 20 : 18 };
  }
  const core = state.hasNotch ? (narrow.matches ? 92 : 180) : (hasActivity() ? 40 : 96);
  return { width: core + (hasActivity() ? wing * 2 : 0), height, top, radius: state.hasNotch ? 12 : 15 };
}

function apply() {
  element.style.setProperty("--width", `${shape.width}px`);
  element.style.setProperty("--height", `${shape.height}px`);
  element.style.setProperty("--top", `${shape.top}px`);
  element.style.setProperty("--radius", `${shape.radius}px`);
  onShape(shape);
}

function animate() {
  const target = targetShape();
  if (!shape || reducedMotion.matches) {
    shape = target;
    apply();
    return;
  }
  cancelAnimationFrame(frame);
  let last = performance.now();
  const step = (now) => {
    let remaining = Math.min((now - last) / 1000, 0.05);
    last = now;
    while (remaining > 0) {
      const slice = Math.min(remaining, 1 / 240);
      for (const key of keys) {
        velocity[key] += (stiffness * (target[key] - shape[key]) - damping * velocity[key]) * slice;
        shape[key] += velocity[key] * slice;
      }
      remaining -= slice;
    }
    const isSettled = keys.every((key) => Math.abs(target[key] - shape[key]) < 0.1 && Math.abs(velocity[key]) < 2);
    if (isSettled) {
      shape = { ...target };
      velocity = { width: 0, height: 0, top: 0, radius: 0 };
    }
    apply();
    if (!isSettled) frame = requestAnimationFrame(step);
  };
  frame = requestAnimationFrame(step);
}

function renderPill() {
  const [left, right] = hasActivity() ? demos[state.activity].activity() : ["", ""];
  pill.innerHTML = notice
    ? `<span class="notice">${noticeContent(notice)}</span>`
    : `<span class="wing">${left}</span><span class="wing">${right}</span>`;
  pill.setAttribute("aria-label", t(["Open the island demo", "Abrir la demo de la isla"]));
}

function renderTabs() {
  const ids = enabledModules();
  const half = Math.ceil(ids.length / 2);
  const tab = (id) => `<button type="button" role="tab" id="tab-${id}" data-tab="${id}" aria-controls="island-content"
    aria-selected="${id === selected}" tabindex="${id === selected ? 0 : -1}" aria-label="${t(demos[id].title)}"
    title="${t(demos[id].title)}">${icon(id)}</button>`;
  tabs.innerHTML = `${ids.slice(0, half).map(tab).join("")}<span class="gap" role="presentation"></span>
    ${ids.slice(half).map(tab).join("")}`;
}

function renderContent() {
  if (enabledModules().length === 0) {
    content.removeAttribute("aria-labelledby");
    content.innerHTML = `<div class="nothing"><p class="strong">${t(["Every module is off", "Todos los módulos están apagados"])}</p>
      <p class="soft">${t(["Turn one on in the list below.", "Enciende uno en la lista de abajo."])}</p></div>`;
    return;
  }
  content.setAttribute("aria-labelledby", `tab-${selected}`);
  content.innerHTML = demos[selected].render();
}

function refreshLiveValues() {
  const values = { ...demos[selected]?.live?.() };
  if (state.activity === "focus") values.short = demos.focus.live().left;
  if (state.activity === "awake") values.short = demos.awake.live().awake.match(/[\d:]+/)?.[0] ?? "";
  for (const node of element.querySelectorAll("[data-live]")) {
    const value = values[node.dataset.live];
    if (value === undefined) continue;
    if (typeof value === "object") {
      for (const [property, setting] of Object.entries(value)) node.style.setProperty(property, setting);
    } else {
      node.textContent = value;
    }
  }
}

/** Redraws everything and puts keyboard focus back on the control that caused the change. */
export function renderIsland({ isTick = false } = {}) {
  if (isTick) {
    refreshLiveValues();
    return;
  }
  const ids = enabledModules();
  if (!ids.includes(selected)) selected = ids[0] ?? null;
  const focused = panel.contains(document.activeElement) ? { ...document.activeElement.dataset } : null;
  element.classList.toggle("has-notch", state.hasNotch);
  element.classList.toggle("is-open", isOpen);
  element.classList.toggle("is-playing", state.media.isPlaying);
  pill.setAttribute("aria-expanded", String(isOpen));
  pill.tabIndex = isOpen ? -1 : 0;
  panel.inert = !isOpen;
  renderPill();
  renderTabs();
  renderContent();
  if (focused?.tab) tabs.querySelector(`[data-tab="${selected}"]`)?.focus();
  if (focused?.action) {
    content.querySelector(`[data-action="${focused.action}"][data-value="${focused.value}"]`)?.focus();
  }
  animate();
}

export function openIsland(id, { movesFocus = false } = {}) {
  clearTimeout(hoverTimer);
  clearTimeout(noticeTimer);
  notice = null;
  if (id) selected = id;
  isOpen = true;
  openedAt = scrollY;
  renderIsland();
  if (movesFocus) (tabs.querySelector('[aria-selected="true"]') ?? panel.querySelector(".close")).focus();
}

export function closeIsland({ returnsFocus = false } = {}) {
  clearTimeout(hoverTimer);
  if (!isOpen) return;
  const hadFocus = panel.contains(document.activeElement);
  isOpen = false;
  renderIsland();
  if (returnsFocus || hadFocus) pill.focus({ preventScroll: true });
}

function showNotice(value) {
  closeIsland();
  notice = value;
  noticeStatus.innerHTML = noticeContent(value);
  renderIsland();
  noticeTimer = setTimeout(() => {
    notice = null;
    noticeStatus.textContent = "";
    renderIsland();
  }, 2600);
}

function select(id, { movesFocus = false } = {}) {
  selected = id;
  renderIsland();
  if (movesFocus) tabs.querySelector(`[data-tab="${id}"]`).focus();
}

function handleTabKey(event) {
  const ids = enabledModules();
  const index = ids.indexOf(selected);
  const next = {
    ArrowRight: (index + 1) % ids.length,
    ArrowLeft: (index - 1 + ids.length) % ids.length,
    Home: 0,
    End: ids.length - 1,
  }[event.key];
  if (next === undefined) return;
  event.preventDefault();
  select(ids[next], { movesFocus: true });
}

function handleSlider({ target }) {
  if (!target.dataset.slider) return;
  target.style.setProperty("--value", `${target.value}%`);
  update(({ controls }) => { controls[target.dataset.slider] = Number(target.value); }, { isTick: true });
  onShape(shape);
}

export function startIsland(shapeListener) {
  onShape = shapeListener;
  // A press on touch screens reports detail 1 and a key press 0; only the keyboard should move focus.
  pill.addEventListener("click", (event) => openIsland(null, { movesFocus: event.detail === 0 }));
  tabs.addEventListener("click", ({ target }) => {
    const tab = target.closest("[data-tab]");
    if (tab) select(tab.dataset.tab);
  });
  tabs.addEventListener("keydown", handleTabKey);
  content.addEventListener("click", ({ target }) => {
    const control = target.closest("[data-action]");
    if (!control) return;
    const { action, value } = control.dataset;
    if (action === "notice") showNotice(value);
    else actions[action](value);
  });
  content.addEventListener("input", handleSlider);
  panel.querySelector(".close").addEventListener("click", () => closeIsland({ returnsFocus: true }));
  document.addEventListener("keydown", ({ key }) => {
    if (key === "Escape") closeIsland();
  });
  document.addEventListener("pointerdown", ({ target }) => {
    if (isOpen && !element.contains(target) && !target.closest("[data-keeps-island]")) closeIsland();
  });
  surface.addEventListener("pointerenter", () => {
    if (!canHover.matches) return;
    clearTimeout(hoverTimer);
    if (!isOpen) hoverTimer = setTimeout(() => openIsland(), 90);
  });
  surface.addEventListener("pointerleave", ({ buttons }) => {
    if (!canHover.matches || buttons !== 0) return;
    clearTimeout(hoverTimer);
    hoverTimer = setTimeout(() => {
      if (!element.querySelector(":focus-visible")) closeIsland();
    }, 420);
  });
  addEventListener("scroll", () => {
    if (isOpen && Math.abs(scrollY - openedAt) > 90) closeIsland();
  }, { passive: true });
  addEventListener("resize", () => animate());
  renderIsland();
}
