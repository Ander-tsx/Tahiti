import { actions, demos, noticeContent } from "./demos.js";
import { film, filmWidth, refreshFilm, resizeFilm, startFilm, toggleFilm } from "./film.js";
import { guides } from "./guides.js";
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

const pages = { ...demos, ...guides, film };
const guideIds = Object.keys(guides);
const siblings = (id) => (id === "film" ? ["film"] : guides[id] ? guideIds : modules);
const isFilmOpen = () => isOpen && selected === "film";

const keys = ["width", "height", "top", "radius"];
let isOpen = false;
let selected = "media";
let notice = null;
let noticeTimer;
let hoverTimer;
let held = null;
let announced = null;
let stageTimer;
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
    const normal = Math.min(592, innerWidth - 16);
    const width = isFilmOpen() ? filmWidth(normal) : normal;
    panel.style.width = `${width}px`;
    return { width, height: panel.offsetHeight, top, radius: 26 };
  }
  const radius = (height / 2) * (roundness / 100);
  if (notice || announced) {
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
  const message = notice ? noticeContent(notice) : announced && `${icon(announced)}<span>${t(pages[announced].title)}</span>`;
  pill.innerHTML = message
    ? `<span class="notice">${message}</span>`
    : `<span class="wing">${left}</span><span class="wing">${right}</span>`;
  pill.setAttribute("aria-label", t(["Open the island demo", "Abrir la demo de la isla"]));
}

/** The buttons stay in place between redraws so that the selected one can stretch to show its name. */
function renderTabs() {
  const group = siblings(selected);
  const { lang } = document.documentElement;
  if (tabs.lang !== lang || tabs.firstElementChild?.dataset.tab !== group[0]) {
    tabs.lang = lang;
    tabs.innerHTML = group.map((id) => `<button type="button" role="tab" id="tab-${id}" data-tab="${id}"
      aria-controls="island-content" title="${t(pages[id].title)}">${icon(id)}<span>${t(pages[id].title)}</span></button>`).join("");
  }
  for (const tab of tabs.children) {
    const isSelected = tab.dataset.tab === selected;
    tab.setAttribute("aria-selected", String(isSelected));
    tab.tabIndex = isSelected ? 0 : -1;
    // On narrow screens the row scrolls.
    if (isSelected) tabs.scrollTo({ left: tab.offsetLeft - tabs.clientWidth / 2 + 40, behavior: "smooth" });
  }
}

let shown = null;

/** Lets the previous page slide away while the next one comes in, so the open island never blinks. */
function dismissPage(side) {
  panel.querySelector(".is-leaving")?.remove();
  const page = document.createElement("div");
  page.className = "content is-leaving";
  page.inert = true;
  page.style.setProperty("--side", side);
  page.append(...content.childNodes);
  panel.append(page);
  setTimeout(() => page.remove(), 240);
}

function renderContent() {
  // Drawing the film again would start it over.
  if (isFilmOpen() && shown === "film") {
    refreshFilm(content);
    return;
  }
  const entrance = isOpen ? selected : null;
  const order = [...modules, ...guideIds, "film"];
  const side = order.indexOf(selected) >= order.indexOf(shown ?? selected) ? 1 : -1;
  if (entrance && shown && entrance !== shown && !reducedMotion.matches) dismissPage(side);
  content.setAttribute("aria-labelledby", `tab-${selected}`);
  content.innerHTML = pages[selected].render();
  content.classList.toggle("is-guide", selected in guides);
  content.classList.toggle("is-film", selected === "film");
  content.classList.toggle("is-entering", entrance !== null && entrance !== shown);
  content.style.setProperty("--side", side);
  shown = entrance;
  if (isFilmOpen()) startFilm(content);
}

function refreshLiveValues() {
  const values = { ...pages[selected].live?.() };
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
  clearTimeout(stageTimer);
  notice = null;
  announced = null;
  selected = id ?? (modules.includes(selected) ? selected : modules[0]);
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

/**
 * Keeps a module open while its part of the page is in view; null lets the island close again.
 * A closed island first announces the module's name; an open one stays open and turns to the new page.
 */
export function holdIsland(id, onOpen = () => {}) {
  clearTimeout(stageTimer);
  held = id;
  announced = null;
  if (!id) {
    closeIsland();
    renderIsland();
    return;
  }
  if (reducedMotion.matches) {
    openIsland(id);
    return;
  }
  if (!isOpen) {
    clearTimeout(noticeTimer);
    notice = null;
    announced = id;
    renderIsland();
  }
  // The short wait keeps a fast scroll from flicking through every page on the way.
  stageTimer = setTimeout(() => {
    openIsland(id);
    onOpen();
  }, isOpen ? 110 : 620);
}

const findControl = (action, value) => content.querySelector(`[data-action="${action}"][data-value="${value}"]`);

/** Presses a control of the open demo visibly, as a visitor would. */
export async function pressControl(action, value, signal) {
  const control = findControl(action, value);
  if (!control) return;
  control.classList.add("is-pressed");
  await new Promise((resolve) => setTimeout(resolve, 420));
  if (!signal.aborted) actions[action](value);
  else control.classList.remove("is-pressed");
}

export function moveSlider(name, value) {
  const slider = content.querySelector(`[data-slider="${name}"]`);
  if (!slider) return;
  slider.value = value;
  slider.dispatchEvent(new Event("input", { bubbles: true }));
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

function controlFilm(value) {
  if (value === "close") {
    closeIsland();
  } else if (value === "resize") {
    resizeFilm();
    renderIsland();
  } else {
    toggleFilm(content);
  }
}

function select(id, { movesFocus = false } = {}) {
  selected = id;
  renderIsland();
  if (movesFocus) tabs.querySelector(`[data-tab="${id}"]`).focus();
}

function handleTabKey(event) {
  const group = siblings(selected);
  const index = group.indexOf(selected);
  const next = {
    ArrowRight: (index + 1) % group.length,
    ArrowLeft: (index - 1 + group.length) % group.length,
    Home: 0,
    End: group.length - 1,
  }[event.key];
  if (next === undefined) return;
  event.preventDefault();
  select(group[next], { movesFocus: true });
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
    else if (action === "guide") select(value, { movesFocus: true });
    else if (action === "film") controlFilm(value);
    else actions[action](value);
  });
  content.addEventListener("input", handleSlider);
  document.addEventListener("keydown", ({ key }) => {
    if (key === "Escape") closeIsland();
  });
  document.addEventListener("pointerdown", ({ target }) => {
    if (isOpen && !held && !element.contains(target) && !target.closest("[data-guide], [data-film]")) closeIsland();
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
      if (!held && !isFilmOpen() && !element.querySelector(":focus-visible")) closeIsland();
    }, 420);
  });
  addEventListener("resize", () => animate());
  renderIsland();
}
