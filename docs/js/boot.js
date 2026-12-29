// Runs before first paint so neither the language nor the theme flashes.
(() => {
  const root = document.documentElement;
  let language = new URLSearchParams(location.search).get("lang");
  if (!language) {
    try {
      language = localStorage.getItem("language");
    } catch {
      language = null;
    }
  }
  language ??= navigator.language;
  root.lang = language.toLowerCase().startsWith("es") ? "es" : "en";

  const dark = matchMedia("(prefers-color-scheme: dark)");
  const applyTheme = () => { root.dataset.theme = dark.matches ? "dark" : "light"; };
  dark.addEventListener("change", applyTheme);
  applyTheme();
  root.classList.add("js");
})();
