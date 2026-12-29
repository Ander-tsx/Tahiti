const paths = {
  media: '<circle cx="12" cy="12" r="9"/><path d="M10 8.6v6.8l5.6-3.4z" fill="currentColor"/>',
  clipboard: '<rect x="5" y="4.5" width="14" height="16.5" rx="3"/><path d="M9 4.5a2 2 0 0 1 2-2h2a2 2 0 0 1 2 2v1.5H9zM9 11h6M9 15h4"/>',
  actions: '<path d="M13 2.8 5.5 13.4H11l-1 7.8 7.5-10.6H12z"/>',
  awake: '<path d="M4.5 9.5h12v5a5 5 0 0 1-5 5h-2a5 5 0 0 1-5-5zM16.5 11H18a2.5 2.5 0 0 1 0 5h-1.7M8.5 3.5v2.5M12.5 3.5v2.5"/>',
  controls: '<path d="M4 7h7M17 7h3M4 17h3M13 17h7"/><circle cx="14" cy="7" r="2.8"/><circle cx="10" cy="17" r="2.8"/>',
  focus: '<circle cx="12" cy="13.5" r="7.5"/><path d="M12 13.5V9.5M9.5 2.8h5"/>',
  agenda: '<rect x="4" y="5" width="16" height="15.5" rx="3.5"/><path d="M4 10h16M8.5 3v3.5M15.5 3v3.5"/>',
  mirror: '<circle cx="12" cy="10.5" r="7.5"/><circle cx="12" cy="10.5" r="2.8"/><path d="M7.5 21h9"/>',
  alerts: '<path d="M6 16.5V11a6 6 0 0 1 12 0v5.5l1.5 1.5h-15zM10 20.8h4"/>',
  play: '<path d="M7 4.5v15l12.5-7.5z" fill="currentColor"/>',
  pause: '<path d="M8 5v14M16 5v14" stroke-width="4"/>',
  previous: '<path d="M20 6v12l-8-6zM12 6v12l-8-6z" fill="currentColor"/>',
  next: '<path d="M4 6v12l8-6zM12 6v12l8-6z" fill="currentColor"/>',
  lock: '<rect x="5" y="10.5" width="14" height="10" rx="3"/><path d="M8 10.5V7.5a4 4 0 0 1 8 0v3"/>',
  moon: '<path d="M20 14.5A8.5 8.5 0 0 1 9.5 4a8.5 8.5 0 1 0 10.5 10.5z"/>',
  shortcut: '<path d="m12 3 8.5 4.8L12 12.6 3.5 7.8zM3.5 12 12 16.8 20.5 12M3.5 16.2 12 21l8.5-4.8"/>',
  capture: '<path d="M4 8V6a2 2 0 0 1 2-2h2M16 4h2a2 2 0 0 1 2 2v2M20 16v2a2 2 0 0 1-2 2h-2M8 20H6a2 2 0 0 1-2-2v-2"/><circle cx="12" cy="12" r="3"/>',
  speaker: '<path d="M4 9.5v5h3.5L12 18.5v-13L7.5 9.5zM15.5 9a4 4 0 0 1 0 6M18 6.5a8 8 0 0 1 0 11"/>',
  sun: '<circle cx="12" cy="12" r="4"/><path d="M12 2.5v2M12 19.5v2M2.5 12h2M19.5 12h2M5.3 5.3l1.4 1.4M17.3 17.3l1.4 1.4M5.3 18.7l1.4-1.4M17.3 6.7l1.4-1.4"/>',
  plug: '<path d="M8.5 3v5M15.5 3v5M6 8h12v3a6 6 0 0 1-12 0zM12 17v4"/>',
  headphones: '<path d="M4 15v-3a8 8 0 0 1 16 0v3"/><rect x="3.5" y="14" width="4.5" height="6.5" rx="2"/><rect x="16" y="14" width="4.5" height="6.5" rx="2"/>',
  battery: '<rect x="2.5" y="7.5" width="17" height="9" rx="3"/><path d="M22 11v2"/><path d="M6 11v2" stroke-width="3"/>',
  up: '<path d="m6 14.5 6-6 6 6"/>',
  down: '<path d="m6 9.5 6 6 6-6"/>',
};

export const icon = (name) =>
  `<svg class="icon" viewBox="0 0 24 24" aria-hidden="true">${paths[name]}</svg>`;
