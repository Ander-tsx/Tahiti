import { createSea, drawWord } from "./sea.js";
import { state } from "./state.js";

const reducedMotion = matchMedia("(prefers-reduced-motion: reduce)");
const beat = 0.62;

const ease = (from, to, seconds, duration) => from + (to - from) * (1 - Math.exp(-seconds / duration));

async function loadImage(source) {
  const image = new Image();
  image.src = source;
  await image.decode();
  return image;
}

/** Connects the sea to the page: scrolling flies over it, and every demo changes the weather. */
export async function startScene(canvas) {
  const [sand] = await Promise.all([
    loadImage(new URL("../assets/sand.jpg", import.meta.url).href),
    document.fonts.load("800 40px Anybody"),
  ]);
  const sea = createSea(canvas, sand);
  const { scene } = sea;
  const headings = [...document.querySelectorAll("[data-word]")];
  let current = headings[0].parentElement;
  let quality = Math.min(devicePixelRatio, 1.5);
  let last = 0;
  let slowFrames = 0;
  let nextBeat = 0;
  let islandWidth = 0;
  let isRunning = false;

  const visibleText = (heading) =>
    [...heading.children].find((child) => child.lang === document.documentElement.lang).textContent;

  function redrawWords() {
    sea.setWords(headings.map((heading) => drawWord(visibleText(heading), "Anybody, sans-serif")));
    if (reducedMotion.matches) drawStill();
  }

  function layOut() {
    const { clientWidth: width, clientHeight: height } = canvas;
    sea.resize(width, height, quality);
    scene.beach = [Math.min(width * 0.36, 560), height * (width < 700 ? 0.36 : 0.42), Math.min(width * 0.12, 110)];
    scene.end = document.querySelector("footer").offsetTop + height * 0.30;
  }

  function placeWord() {
    const { clientWidth: width, clientHeight: height } = canvas;
    const heading = current.querySelector("[data-word]");
    if (!heading) return;
    const { top, height: tall } = heading.getBoundingClientRect();
    const wide = Math.min(width * 0.94, height * 1.75);
    scene.wordBox = [(width - wide) / 2, top + tall / 2 - wide / 8, wide, wide / 4];
  }

  function setWeather(seconds) {
    const isFocus = current.dataset.module === "focus";
    const isAwake = current.dataset.module === "awake";
    const { volume, brightness } = state.controls;
    const isDark = isAwake || state.isNight;
    const daylight = 0.12 + 0.88 * (brightness / 100);
    const swell = state.focus.isRunning ? 0.12 : (isFocus ? 0.6 : 0.4 + volume / 100);
    const lamp = isDark ? (state.awake.mode ? 1 : 0.12) : 0;
    scene.light = ease(scene.light, isDark ? 0 : daylight, seconds, 0.7);
    scene.lamp = ease(scene.lamp, lamp, seconds, 0.5);
    scene.swell = ease(scene.swell, swell, seconds, 1.1);
    const layer = headings.indexOf(current.querySelector("[data-word]"));
    if (layer !== scene.word) {
      scene.wordAlpha = ease(scene.wordAlpha, 0, seconds, 0.09);
      if (scene.wordAlpha < 0.02 && layer >= 0) scene.word = layer;
    } else {
      scene.wordAlpha = ease(scene.wordAlpha, 1, seconds, 0.45);
    }
  }

  function keepBeat(now) {
    if (current.dataset.module !== "media" || !state.media.isPlaying || now < nextBeat) return;
    nextBeat = now + beat * 1000;
    scene.push += 0.5;
  }

  /** Lowers the resolution on machines that cannot keep up, once per slow spell. */
  function watchSpeed(seconds) {
    slowFrames = seconds > 1 / 40 ? slowFrames + 1 : Math.max(slowFrames - 0.5, 0);
    if (slowFrames < 40 || quality <= 0.6) return;
    quality = Math.max(quality * 0.75, 0.6);
    slowFrames = 0;
    layOut();
  }

  function paint(seconds) {
    scene.scroll = scrollY;
    placeWord();
    setWeather(seconds);
    sea.advance(seconds);
    sea.draw();
  }

  function tick(now) {
    if (!isRunning) return;
    const seconds = Math.min((now - last) / 1000, 0.1);
    last = now;
    watchSpeed(seconds);
    keepBeat(now);
    paint(seconds);
    requestAnimationFrame(tick);
  }

  /** With reduced motion the sea is a photograph, retaken only when something changes. */
  function drawStill() {
    requestAnimationFrame(() => {
      scene.scroll = scrollY;
      placeWord();
      for (let pass = 0; pass < 8; pass += 1) setWeather(1);
      sea.settle(1 / 60);
      sea.draw();
    });
  }

  function run() {
    const shouldRun = !document.hidden && !reducedMotion.matches;
    if (shouldRun && !isRunning) {
      last = performance.now();
      isRunning = true;
      requestAnimationFrame(tick);
    }
    isRunning = shouldRun;
    if (!shouldRun && !document.hidden) drawStill();
  }

  layOut();
  redrawWords();
  scene.scroll = scrollY;
  sea.settle(3);
  new ResizeObserver(() => {
    layOut();
    if (reducedMotion.matches) drawStill();
  }).observe(document.body);
  addEventListener("resize", layOut);
  addEventListener("scroll", () => reducedMotion.matches && drawStill(), { passive: true });
  addEventListener("pointermove", ({ clientX, clientY }) => sea.movePointer(clientX, clientY), { passive: true });
  addEventListener("pointerup", ({ pointerType }) => pointerType === "touch" && sea.liftPointer());
  addEventListener("pointerdown", ({ clientX, clientY }) => {
    if (!reducedMotion.matches) sea.splash(clientX, clientY, 1);
  }, { passive: true });
  document.addEventListener("visibilitychange", run);
  reducedMotion.addEventListener("change", run);
  canvas.addEventListener("webglcontextlost", () => {
    isRunning = false;
    document.documentElement.classList.remove("is-alive");
  });
  run();

  return {
    redrawWords,
    show(next) {
      current = next;
      if (reducedMotion.matches) drawStill();
    },
    /** The island displaces water as it grows. */
    setIsland({ width, height, top }) {
      scene.island = [canvas.clientWidth / 2, top, width, height];
      scene.push = Math.min(scene.push + Math.abs(width - islandWidth) / 90, 0.8);
      islandWidth = width;
      if (reducedMotion.matches) drawStill();
    },
  };
}
