// Runs before first paint so the language does not flash.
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

  root.classList.add("js");
})();
