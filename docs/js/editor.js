import { state, subscribe, update } from "./state.js";

const form = document.querySelector(".editor");
const ranges = [...form.querySelectorAll('input[type="range"]')];

function refresh() {
  form.dataset.style = state.shape.style;
  form.elements.style.value = state.shape.style;
  for (const range of ranges) {
    const value = state.shape[range.name];
    range.value = value;
    range.parentElement.style.setProperty("--part", (value - range.min) / (range.max - range.min));
    range.previousElementSibling.textContent = range.name === "roundness" ? `${value}%` : value;
  }
}

export function setShape(shape) {
  update((current) => { current.shape = shape; });
}

export function startEditor() {
  form.addEventListener("submit", (event) => event.preventDefault());
  form.addEventListener("input", () => {
    const values = new FormData(form);
    setShape({
      style: values.get("style"),
      ...Object.fromEntries(ranges.map(({ name }) => [name, Number(values.get(name))])),
    });
  });
  subscribe(refresh);
  refresh();
}
