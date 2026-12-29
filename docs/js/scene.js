import { createSea, drawWord } from "./sea.js";
import { state } from "./state.js";

const reducedMotion = matchMedia("(prefers-reduced-motion: reduce)");
const beat = 0.62;
const idleAfter = 25_000;

/** From best to lightest. A machine that cannot keep up walks down the list; past the end, the sea becomes a photo. */
const qualities = [
  { scale: 1.25, slowest: 22 },
  { scale: 1, slowest: 22 },
  { scale: 0.75, slowest: 26 },
  { scale: 0.75, isLite: true, slowest: 38 },
  { scale: 0.5, isLite: true, slowest: 48 },
];

const ease = (from, to, seconds, duration) => from + (to - from) * (1 - Math.exp(-seconds / duration));
const clamp = (value, low, high) => Math.min(Math.max(value, low), high);
const smooth = (value) => value * value * (3 - 2 * value);

async function loadImage(source) {
  const image = new Image();
  image.src = source;
  await image.decode();
  return image;
}

function firstQuality() {
  const isModest = (navigator.deviceMemory ?? 8) <= 2 || (navigator.hardwareConcurrency ?? 8) <= 2;
  if (isModest) return 3;
  return devicePixelRatio > 1 && innerWidth * innerHeight < 2_300_000 ? 0 : 1;
}

/** Connects the sea to the page: scrolling flies over it, and every demo changes the weather. */
export async function startScene(canvas, { onGiveUp }) {
  let level = firstQuality();
  const [sand] = await Promise.all([
    loadImage(new URL("../assets/sand.jpg", import.meta.url).href),
    document.fonts.load("800 40px Anybody"),
  ]);
  const sea = await createSea(canvas, sand, { isLite: qualities[level].isLite });
  const { scene } = sea;
  const headings = [...document.querySelectorAll("[data-word]")];
  const captions = headings.map((heading) => heading.parentElement.querySelector(".caption"));
  let wordCenters = [];
  let view = { width: 1, height: 1 };
  let current = headings[0].parentElement;
  let last = 0;
  let lastScroll = scrollY;
  let lastInput = performance.now();
  let nextBeat = 0;
  let islandWidth = 0;
  let isRunning = false;
  let isChangingQuality = false;
  let samples = [];
  let request = 0;

  const visibleText = (heading) =>
    [...heading.children].find((child) => child.lang === document.documentElement.lang).textContent;

  function redrawWords() {
    sea.setWords(headings.map((heading) => drawWord(visibleText(heading), "Anybody, sans-serif")));
    if (reducedMotion.matches) drawStill();
  }

  /** Reads the page once per layout, so that no frame has to. */
  function layOut() {
    const { clientWidth: width, clientHeight: height } = canvas;
    view = { width, height };
    sea.resize(width, height, qualities[level].scale);
    const isNarrow = width < 700;
    const unit = Math.min(width, 1500);
    scene.beach = [Math.min(width * (isNarrow ? 0.34 : 0.25), 400), height * (isNarrow ? 0.2 : 0.22), isNarrow ? 70 : 100];
    wordCenters = headings.map((heading) => {
      const { top, height: tall } = heading.getBoundingClientRect();
      return top + scrollY + tall / 2;
    });
    const landing = document.querySelector("#download");
    const footer = document.querySelector("footer");
    const between = (index) => (wordCenters[index] + wordCenters[index + 1]) / 2;
    // The tide stops short of the first line of text.
    scene.end = footer.offsetTop + footer.querySelector(".about").offsetTop - 170;
    scene.islets = [
      [-0.47 * width, between(1), unit * 0.10],
      [0.45 * width, between(2) + 60, unit * 0.13],
      [-0.44 * width, between(4), unit * 0.12],
      [0.47 * width, between(5), unit * 0.09],
      [0, landing.offsetTop + landing.offsetHeight / 2, Math.min(width * 0.42, height * 0.33, 330)],
    ];
  }

  /** Words lie at fixed places in the sea: they rise to the surface near the middle of the view and sink away from it. */
  function placeWords() {
    const { width, height } = view;
    const wide = Math.min(width * 0.94, height * 1.5);
    scene.words = [];
    wordCenters.forEach((center, index) => {
      const offset = center - scene.scroll - height * 0.56;
      if (Math.abs(offset) > height * 0.8 + wide / 8) return;
      const isHome = index === 0;
      const sunk = isHome && offset > 0 ? 0 : smooth(clamp((Math.abs(offset) / height - 0.12) / 0.5, 0, 1));
      const drift = -offset * 0.10;
      scene.words.push({
        layer: index, sunk, box: [(width - wide) / 2, center - scene.scroll + drift - wide / 8, wide, wide / 4],
      });
      captions[index].style.transform = `translate3d(0, ${drift.toFixed(1)}px, 0)`;
      captions[index].style.opacity = (1 - sunk * sunk).toFixed(2);
    });
    if (scene.words.length > 2) scene.words.sort((a, b) => a.sunk - b.sunk).length = 2;
  }

  function setWeather(seconds) {
    const { module } = current.dataset;
    const { volume, brightness } = state.controls;
    const isDark = module === "awake" || state.isNight;
    const daylight = 0.12 + 0.88 * (brightness / 100);
    const swell = state.focus.isRunning && module === "focus" ? 0.1 : (module === "focus" ? 0.7 : 0.35 + volume / 90);
    const lamp = isDark ? (state.awake.mode ? 1 : 0.12) : 0;
    scene.light = ease(scene.light, isDark ? 0 : daylight, seconds, 0.45);
    scene.lamp = ease(scene.lamp, lamp, seconds, 0.4);
    scene.swell = ease(scene.swell, swell, seconds, 0.9);
  }

  /** The island ploughs through the water as the page moves under it. */
  function feelScroll(seconds) {
    const speed = (scene.scroll - lastScroll) / Math.max(seconds, 1 / 120) / view.height;
    lastScroll = scene.scroll;
    scene.wake = clamp(speed * 0.22, -0.5, 0.5);
    scene.rush = ease(scene.rush, clamp(Math.abs(speed) * 0.35, 0, 0.8), seconds, 0.18);
  }

  function keepBeat(now) {
    if (current.dataset.module !== "media" || !state.media.isPlaying || now < nextBeat) return;
    nextBeat = now + beat * 1000;
    scene.push += 0.5;
  }

  async function changeQuality() {
    level += 1;
    samples = [];
    if (level >= qualities.length) {
      stop();
      onGiveUp();
      return;
    }
    isChangingQuality = true;
    if (qualities[level].isLite && !qualities[level - 1].isLite) await sea.useLite();
    layOut();
    lastInput = performance.now();
    setTimeout(() => { isChangingQuality = false; }, 700);
  }

  /** Judges the median of about a second, so one hiccup never costs quality. */
  function watchSpeed(milliseconds) {
    if (isChangingQuality) return;
    samples.push(milliseconds);
    if (samples.length < 50) return;
    const median = samples.sort((a, b) => a - b)[25];
    samples = [];
    if (median > qualities[level].slowest) changeQuality();
  }

  function tick(now) {
    if (!isRunning) return;
    request = requestAnimationFrame(tick);
    const elapsed = now - last;
    const isIdle = now - lastInput > idleAfter;
    // Fast displays would only burn power on more than 60 frames, and an idle page needs half of that.
    if (elapsed < (isIdle ? 30 : 14)) return;
    last = now;
    if (!isIdle) watchSpeed(elapsed);
    else samples = [];
    const seconds = Math.min(elapsed / 1000, 0.1);
    scene.scroll = scrollY;
    feelScroll(seconds);
    placeWords();
    setWeather(seconds);
    keepBeat(now);
    sea.advance(seconds);
    sea.draw();
  }

  /** With reduced motion the sea is a photograph, retaken only when something changes. */
  function drawStill() {
    cancelAnimationFrame(request);
    request = requestAnimationFrame(() => {
      scene.scroll = scrollY;
      placeWords();
      for (let pass = 0; pass < 8; pass += 1) setWeather(1);
      sea.settle(1 / 60);
      sea.draw();
    });
  }

  function stop() {
    isRunning = false;
    cancelAnimationFrame(request);
  }

  function run() {
    stop();
    if (document.hidden) return;
    if (reducedMotion.matches) {
      drawStill();
      return;
    }
    samples = [];
    last = performance.now();
    lastInput = last;
    isRunning = true;
    request = requestAnimationFrame(tick);
  }

  const noticeInput = () => { lastInput = performance.now(); };

  layOut();
  redrawWords();
  scene.scroll = scrollY;
  sea.settle(3);
  new ResizeObserver(() => {
    layOut();
    if (reducedMotion.matches) drawStill();
  }).observe(document.body);
  addEventListener("resize", layOut);
  addEventListener("scroll", () => {
    noticeInput();
    if (reducedMotion.matches) drawStill();
  }, { passive: true });
  addEventListener("pointermove", ({ clientX, clientY }) => {
    noticeInput();
    sea.movePointer(clientX, clientY);
  }, { passive: true });
  addEventListener("pointerup", ({ pointerType }) => pointerType === "touch" && sea.liftPointer());
  addEventListener("pointerdown", ({ clientX, clientY }) => {
    noticeInput();
    if (!reducedMotion.matches) sea.splash(clientX, clientY, 1);
  }, { passive: true });
  document.addEventListener("visibilitychange", run);
  reducedMotion.addEventListener("change", run);
  canvas.addEventListener("webglcontextlost", () => {
    stop();
    onGiveUp();
  });
  run();

  return {
    redrawWords,
    now: sea.now,
    show(next) {
      current = next;
      if (reducedMotion.matches) drawStill();
    },
    /** The island displaces water as it grows. */
    setIsland({ width, height, top }) {
      scene.island = [view.width / 2, top, width, height];
      scene.push = Math.min(scene.push + Math.abs(width - islandWidth) / 90, 0.8);
      islandWidth = width;
      if (reducedMotion.matches) drawStill();
    },
    splash: sea.splash,
  };
}
