import { actions, demos, noticeContent } from "./demos.js";
import { icon } from "./icons.js";
import { t } from "./language.js";
import { modules, state, update } from "./state.js";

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
let held = null;
let frame = 0;
let shape = null;
let velocity = { width: 0, height: 0, top: 0, radius: 0 };
let onShape = () => {};

const hasActivity = () => state.activity !== null;

const isNotch = () => state.shape.style === "notch";

function targetShape() {
  const { height, roundness } = state.shape;
  const top = isNotch() ? 0 : 8;
  if (isOpen) {
    const width = Math.min(592, innerWidth - 16);
    panel.style.width = `${width}px`;
    return { width, height: panel.offsetHeight, top, radius: 26 };
  }
  const radius = (height / 2) * (roundness / 100);
  if (notice) {
    const width = Math.max(pill.firstElementChild.offsetWidth + 32, coreWidth());
    return { width, height: height + (isNotch() ? 30 : 4), top, radius: Math.max(radius, 18) };
  }
  return { width: coreWidth() + (hasActivity() ? (narrow.matches ? 96 : 124) : 0), height, top, radius };
}

const coreWidth = () => Math.max(state.shape.width * (narrow.matches ? 0.5 : 1), 40);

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
  const half = Math.ceil(modules.length / 2);
  const tab = (id) => `<button type="button" role="tab" id="tab-${id}" data-tab="${id}" aria-controls="island-content"
    aria-selected="${id === selected}" tabindex="${id === selected ? 0 : -1}" aria-label="${t(demos[id].title)}"
    title="${t(demos[id].title)}">${icon(id)}</button>`;
  tabs.innerHTML = `${modules.slice(0, half).map(tab).join("")}<span class="gap" role="presentation"></span>
    ${modules.slice(half).map(tab).join("")}`;
}

function renderContent() {
  content.setAttribute("aria-labelledby", `tab-${selected}`);
  content.innerHTML = demos[selected].render();
}

function refreshLiveValues() {
  const values = { ...demos[selected].live?.() };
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
  const focused = panel.contains(document.activeElement) ? { ...document.activeElement.dataset } : null;
  element.classList.toggle("has-notch", isNotch());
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
  renderIsland();
  if (movesFocus) tabs.querySelector("[aria-selected=\"true\"]").focus();
}

export function closeIsland({ returnsFocus = false } = {}) {
  clearTimeout(hoverTimer);
  if (!isOpen) return;
  const hadFocus = panel.contains(document.activeElement);
  isOpen = false;
  renderIsland();
  if (returnsFocus || hadFocus) pill.focus({ preventScroll: true });
}

/** Keeps a module open while its part of the page is in view; null lets the island close again. */
export function holdIsland(id) {
  held = id;
  if (id) openIsland(id);
  else closeIsland();
}

function showNotice(value) {
  isOpen = false;
  notice = value;
  noticeStatus.innerHTML = noticeContent(value);
  renderIsland();
  noticeTimer = setTimeout(() => {
    notice = null;
    noticeStatus.textContent = "";
    if (held) openIsland(held);
    else renderIsland();
  }, 2600);
}

function select(id, { movesFocus = false } = {}) {
  selected = id;
  renderIsland();
  if (movesFocus) tabs.querySelector(`[data-tab="${id}"]`).focus();
}

function handleTabKey(event) {
  const index = modules.indexOf(selected);
  const next = {
    ArrowRight: (index + 1) % modules.length,
    ArrowLeft: (index - 1 + modules.length) % modules.length,
    Home: 0,
    End: modules.length - 1,
  }[event.key];
  if (next === undefined) return;
  event.preventDefault();
  select(modules[next], { movesFocus: true });
}

function handleSlider({ target }) {
  if (!target.dataset.slider) return;
  target.style.setProperty("--value", `${target.value}%`);
  update(({ controls }) => { controls[target.dataset.slider] = Number(target.value); }, { isTick: true });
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
  document.addEventListener("keydown", ({ key }) => {
    if (key === "Escape") closeIsland();
  });
  document.addEventListener("pointerdown", ({ target }) => {
    if (isOpen && !held && !element.contains(target)) closeIsland();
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
      if (!held && !element.querySelector(":focus-visible")) closeIsland();
    }, 420);
  });
  addEventListener("resize", () => animate());
  renderIsland();
}
