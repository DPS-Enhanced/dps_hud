// dps_hud: the radar panel.
//
// It opens from the radar mark on the law bar and slides out of the bar's end, as more
// segments of the same bar: the speed of the car ahead, the car behind and a locked speed.
// From there the player can take hold of it and put it anywhere, and it stays where they
// left it. It carries no name and no row of buttons: one small mark on its end turns it over.
// Once moved, a second mark sends it flying back onto the bar. Turned over, it sets one flat alert
// speed: anything faster turns red.
//
// The game side sends the speeds. Everything else is decided here, so nothing extra runs in
// the game: the page compares each speed with the alert speed as it arrives.
(() => {
  const panel = document.getElementById('radar'), bar = document.getElementById('drive');
  if (!panel || !bar) return;

  const el = (tag, cls, text) => { const n = document.createElement(tag); if (cls) n.className = cls; if (text != null) n.textContent = text; return n; };
  const btn = (cls, title, text) => { const b = el('button', cls, text); b.type = 'button'; b.title = title; return b; };

  // What the player chose is kept on their own machine: where the panel sits, as a share of
  // the screen so it fits any size, and the alert speed.
  const KEY = 'dps_hud.radar';
  let saved = {};
  try { saved = JSON.parse(localStorage.getItem(KEY) || '{}') || {}; } catch (e) { saved = {}; }
  const keep = () => { try { localStorage.setItem(KEY, JSON.stringify(saved)); } catch (e) { /* It still works for this session. */ } };

  const STEP = 5, LOWEST = 10, HIGHEST = 250;
  // A press that moves less than this is a click, not the start of a move.
  const SLACK = 4;
  let alertAt = Number.isFinite(saved.alert) ? saved.alert : 70;
  let speeds = {};

  // The head is the panel's end, with its marks. The card beside it has two faces and turns over.
  const head = el('div', 'head');
  const icon = (d) => `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="${d}"/></svg>`;
  const flip = btn('b flip', 'Alert speed'), home = btn('b home', 'Back onto the bar');
  // Two sliders, for the setting. An arrow up to a wall, for going back onto the bar.
  flip.innerHTML = icon('M4 7h9M17 7h3M4 17h3M11 17h9M15 4v6M9 14v6');
  home.innerHTML = icon('M4 12h11M11 7l5 5-5 5M20 5v14');
  head.append(flip, home);

  // The panel has no name on it and no close button: the mark on the bar opens and closes it,
  // and an officer setting up a speed trap is parked, with a free pointer to move it by hand.

  const cell = (word) => { const c = el('div', 'cell'); c.append(el('span', 'l', word), el('span', 'v', '--')); return c; };
  const CELL = { front: cell('Front'), rear: cell('Rear'), lock: cell('Lock') };
  const front = el('div', 'face front');
  front.append(CELL.front, CELL.rear, CELL.lock);

  const less = btn('b step', 'Lower', '-'), more = btn('b step', 'Higher', '+'), at = el('span', 'v at'), unit = el('span', 'u');
  const back = el('div', 'face back');
  back.append(el('span', 'l', 'Alert over'), less, at, more, unit);

  const card = el('div', 'card');
  card.append(front, back);
  panel.append(head, card);

  const isOpen = () => panel.classList.contains('open');
  const isMoved = () => Number.isFinite(saved.x) && Number.isFinite(saved.y);

  function draw() {
    let over = false;
    for (const key of Object.keys(CELL)) {
      const n = Number(speeds[key]), has = speeds[key] != null && Number.isFinite(n);
      CELL[key].querySelector('.v').textContent = has ? String(Math.round(n)) : '--';
      CELL[key].classList.toggle('over', has && n > alertAt);
      over = over || (has && n > alertAt);
    }
    at.textContent = String(alertAt);
    unit.textContent = String(speeds.unit || 'mph').slice(0, 5);
    panel.classList.toggle('alert', over);
    // The mark on the bar follows the panel: lit while it is open, red while a car is over.
    window.dispatchEvent(new CustomEvent('dps:radar-state', { detail: { open: isOpen(), over } }));
  }

  // Where the panel sits. Moved, it is where the player left it. Not moved, it is on the end
  // of the bar, one seam away, so it reads as the bar grown longer.
  function place() {
    const moved = isMoved();
    panel.classList.toggle('moved', moved);
    document.body.classList.toggle('radar-docked', isOpen() && !moved);
    if (!isOpen()) return;

    const box = panel.getBoundingClientRect();
    let left, top;
    if (moved) {
      left = saved.x * window.innerWidth; top = saved.y * window.innerHeight;
    } else {
      // A plate hit may already be out on the bar's end. Then the radar sits beyond it.
      const hit = document.querySelector('body.hit-docked #tools');
      const at = (hit || bar).getBoundingClientRect(), seam = parseFloat(getComputedStyle(panel).columnGap) || 0;
      left = at.left - seam - box.width; top = at.top;
    }
    panel.style.left = Math.max(0, Math.min(window.innerWidth - box.width, left)) + 'px';
    panel.style.top = Math.max(0, Math.min(window.innerHeight - box.height, top)) + 'px';
  }

  // Taking hold of it, anywhere on it. A button is a button, not a handle.
  let grab = null;
  panel.addEventListener('pointerdown', (e) => {
    if (e.target.closest('button')) return;
    const box = panel.getBoundingClientRect();
    grab = { dx: e.clientX - box.left, dy: e.clientY - box.top, x: e.clientX, y: e.clientY, moving: false };
    panel.setPointerCapture(e.pointerId);
  });
  panel.addEventListener('pointermove', (e) => {
    if (!grab) return;
    if (!grab.moving && Math.hypot(e.clientX - grab.x, e.clientY - grab.y) < SLACK) return;
    grab.moving = true;
    panel.classList.add('held');
    saved.x = (e.clientX - grab.dx) / window.innerWidth;
    saved.y = (e.clientY - grab.dy) / window.innerHeight;
    place();
  });
  const drop = () => { if (!grab) return; const moving = grab.moving; grab = null; panel.classList.remove('held'); if (moving) keep(); };
  panel.addEventListener('pointerup', drop);
  panel.addEventListener('pointercancel', drop);

  // Back onto the bar, flying there. It starts from where it was and lets go.
  home.addEventListener('click', () => {
    const was = panel.getBoundingClientRect();
    delete saved.x; delete saved.y;
    keep(); place();
    const now = panel.getBoundingClientRect();
    panel.animate([{ transform: `translate(${was.left - now.left}px, ${was.top - now.top}px)` }, { transform: 'none' }], { duration: 520, easing: 'cubic-bezier(0.2, 0.8, 0.2, 1)' });
  });

  flip.addEventListener('click', () => panel.classList.toggle('set'));
  const setAlert = (to) => { alertAt = Math.max(LOWEST, Math.min(HIGHEST, to)); saved.alert = alertAt; keep(); draw(); };
  less.addEventListener('click', () => setAlert(alertAt - STEP));
  more.addEventListener('click', () => setAlert(alertAt + STEP));

  const open = (on) => { panel.classList.toggle('open', on); if (!on) panel.classList.remove('set'); place(); draw(); };
  window.addEventListener('dps:radar', () => open(!isOpen()));
  window.addEventListener('resize', place);
  // The bar's end moved: something slid out of it or back in.
  window.addEventListener('dps:bar', place);
  // The bar slides up as it arrives. A panel opened during the slide measured it too low.
  if (bar) bar.addEventListener('animationend', (e) => { if (e.target === bar) place(); });

  window.addEventListener('message', (e) => {
    const d = e.data || {};
    if (d.action !== 'radar') return;
    // A message may carry speeds, or only ask for the panel to open or close. One that only
    // asks leaves the speeds as they were.
    if ('front' in d || 'rear' in d || 'lock' in d) speeds = { front: d.front, rear: d.rear, lock: d.lock, unit: d.unit };
    if (d.toggle) open(!isOpen()); else if (typeof d.open === 'boolean') open(d.open); else draw();
  });

  draw();
})();
