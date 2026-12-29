import { icon } from "./icons.js";
import { t } from "./language.js";
import { state } from "./state.js";

const list = (items) => items.map((item) => `<li>${item}</li>`).join("");

const systems = [
  { value: "15", label: ["macOS 15 or later", "macOS 15 o posterior"] },
  { value: "14", label: ["macOS 14", "macOS 14"] },
];

const launchSteps = {
  15: [
    ["Open Tahiti and close the warning.", "Abre Tahití y cierra la advertencia."],
    ["Go to <b>System Settings › Privacy &amp; Security</b>.", "Ve a <b>Configuración del Sistema › Privacidad y seguridad</b>."],
    ["Under Security, click <b>Open Anyway</b> and enter your password.", "En Seguridad, haz clic en <b>Abrir de todos modos</b> y escribe tu contraseña."],
  ],
  14: [
    ["In Applications, Control-click Tahiti.", "En Aplicaciones, haz Control-clic en Tahití."],
    ["Choose <b>Open</b>.", "Elige <b>Abrir</b>."],
    ["Click <b>Open</b> again.", "Haz clic otra vez en <b>Abrir</b>."],
  ],
};

const promises = [
  ["privacy", ["No account or analytics. The network is used only for lyrics and updates, if you accept them.", "Sin cuentas ni analíticas. Solo usa la red para la letra y las actualizaciones, si las aceptas."]],
  ["clipboard", ["Your clipboard and notes stay on your Mac. Content marked as private is never saved.", "Tu portapapeles y tus notas se quedan en tu Mac. Lo marcado como privado nunca se guarda."]],
  ["mirror", ["The camera is on only while Mirror is open.", "La cámara solo se enciende con Espejo abierto."]],
  ["launch", ["Each permission is requested when you first use it.", "Cada permiso se pide cuando lo usas por primera vez."]],
];

/** Help that the island shows in place of the demos. */
export const guides = {
  install: {
    title: ["Install", "Instalar"],
    render: () => `<ol class="install">
      <li><span class="figure">${icon("disk")}</span><span>${t(["Open <b>Tahiti.dmg</b>", "Abre <b>Tahiti.dmg</b>"])}</span></li>
      <li><span class="figure"><img src="assets/icon.png" width="44" height="44" alt="">${icon("arrow")}${icon("folder")}</span>
        <span>${t(["Drag it to <b>Applications</b>", "Arrástrala a <b>Aplicaciones</b>"])}</span></li>
      <li><span class="figure">${icon("launch")}</span>
        <button type="button" data-action="guide" data-value="launch" class="prominent">${t(["Allow it", "Permítela"])}</button></li>
    </ol>`,
  },
  launch: {
    title: ["First launch", "Primera apertura"],
    render: () => `<div class="launch"><div class="choices two">${systems.map(({ value, label }) => `<button type="button"
        data-action="system" data-value="${value}" aria-pressed="${state.system === value}">${t(label)}</button>`).join("")}</div>
      <ol class="steps">${list(launchSteps[state.system].map(t))}</ol>
      <p class="soft">${t([
        "macOS asks because Tahiti is not registered with Apple’s paid developer program. You only do this once.",
        "macOS lo pide porque Tahití no está en el programa de desarrolladores de Apple, que es de pago. Solo se hace una vez.",
      ])}</p></div>`,
  },
  privacy: {
    title: ["Privacy", "Privacidad"],
    render: () => `<ul class="promises">${list(promises.map(([symbol, text]) => `${icon(symbol)}<span>${t(text)}</span>`))}</ul>`,
  },
};
