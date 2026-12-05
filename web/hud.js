// dps_hud page. It draws what the client tells it to and decides nothing.
//
// One message carries the whole of what should be on screen. This file keeps the elements that
// are still wanted, adds the new ones on the tide and lets the old ones ebb away. Every word
// from a script is put on the page as plain text, never as markup.
(() => {
  // The glyphs a script can name. A name that is not here shows no glyph. It is not an error.
  const fill = (d) => `<svg viewBox="0 0 24 24" fill="currentColor"><path d="${d}"/></svg>`;
  const line = (d) => `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"><path d="${d}"/></svg>`;
  const GLYPH = {
    health: fill('M12 21s-7.5-4.6-9.6-9.3C.9 8.2 3 4.5 6.6 4.5c2 0 3.7 1.1 5.4 3 1.7-1.9 3.4-3 5.4-3 3.6 0 5.700 3.700 4.200 7.200C19.500 16.400 12 21 12 21z'),
    armour: fill('M12 2.5l8 3v6.2c0 5-3.4 8.6-8 9.8-4.6-1.2-8-4.8-8-9.800V5.500l8-3z'),
    thirst: fill('M12 2.5s6.5 7.3 6.5 12a6.5 6.5 0 01-13 0c0-4.700 6.500-12 6.500-12z'),
    hunger: line('M7 3v8M4.5 3v5a2.5 2.5 0 005 0V3M7 11v10M17 3c-2 1-3 3.5-3 6.5 0 1.7 1 2.5 3 2.500V3zm0 9v9'),
    stress: line('M3 12h3.5l2-5 3.5 10 2.5-7 1.5 2H21'),
    air: line('M3 9h10a3 3 0 10-3-3M3 14h14a3 3 0 11-3 3M3 19h6'),
    stamina: line('M13 3L5 14h6l-1 7 8-11h-6l1-7z'),
    fuel: line('M5 21V5a2 2 0 012-2h6a2 2 0 012 2v16M4 21h12M15 9h2a2 2 0 012 2v6a1.500 1.500 0 003 0V8l-3-3M8 7h4'),
    engine: line('M4 10h3l2-3h6v3h3l2 3v5h-4l-2 2H9l-2-3H4z'),
    belt: line('M6 3l12 18M18 3v6M6 21v-6'),
    // The three tools on the emergency dial's bar: the light bar, the plate reader, the radar.
    lightbar: line('M4 15h16M6 15v-3a6 6 0 0112 0v3M3 19h18M12 3v1.5M5 6l1 1M19 6l-1 1'),
    plate: line('M3 7h18v10H3zM7 11v2M11 11v2M15 11h2'),
    radar: line('M12 20a8 8 0 01-8-8M12 16a4 4 0 01-4-4M12 12l7-7M12 12h.01'),
    // The echo of a badge, one for each kind of department. Outlines only.
    badge_police: line('M12 2.500l7.500 2.500v6.500c0 4.800-3.200 8.300-7.500 10-4.300-1.700-7.500-5.200-7.500-10V5l7.500-2.500z'),
    badge_sheriff: line('M12 2l2.300 5.100 5.500-.600-3.200 4.500 3.200 4.500-5.500-.600L12 20l-2.300-5.100-5.500.600 3.200-4.500L4.200 6.500l5.500.600L12 2z'),
    badge_highway: line('M12 3l8 3-2 12-6 3-6-3L4 6l8-3zM8 11h8M9 14.500h6'),
    // City services: a traffic cone. They are not a force, so they have no shield.
    badge_city: line('M9.500 4h5l4 14H5.500zM4 21h16M8 10.500h8M6.800 14.500h10.400'),
    // Parks: a plain shield with a tree line.
    badge_parks: line('M12 3l7 2.500v6c0 4.500-3 7.800-7 9.500-4-1.700-7-5-7-9.500v-6L12 3zM12 8l-3 5h6l-3-5zM12 13v3'),
    badge_ems: line('M10.500 3h3v5.400l4.700-2.700 1.500 2.600L15 11l4.700 2.700-1.500 2.600-4.700-2.700V19h-3v-5.400l-4.700 2.700-1.500-2.600L9 11 4.300 8.300l1.500-2.600 4.700 2.700V3z'),
    badge_fire: line('M12 2.500c1 3.500 5.500 5.500 5.500 10.500a5.500 5.500 0 01-11 0c0-2.200 1-3.600 2.200-4.800.300 1.800 1.200 2.800 2.300 3.300C10.500 8.500 11 5 12 2.500z'),
    // Handcuffs: two rings and the chain between them.
    cuffs: line('M7 15a4 4 0 100-8 4 4 0 000 8zM17 21a4 4 0 100-8 4 4 0 000 8zM10 13.500l4 2'),
    anchor: line('M12 7.2V21M5 13c0 4 3 8 7 8s7-4 7-8M8.500 11h7M12 7.200a2.200 2.200 0 100-4.400 2.200 2.200 0 000 4.400z'),
    depth: line('M3 8c2-2 4-2 6 0s4 2 6 0 4-2 6 0M6 14h12M9 19h6'),
    gear: line('M12 3v10M7 8h10M12 20.500a3.500 3.500 0 100-7 3.500 3.500 0 000 7z'),
    low: line('M12 4v11M7 11l5 5 5-5M4 20h16'),
    hook: line('M12 3v9a4 4 0 11-4 4'),
    clock: line('M12 7v5l3 2M12 21a9 9 0 100-18 9 9 0 000 18z'),
    pin: line('M12 21s7-6.200 7-11a7 7 0 10-14 0c0 4.800 7 11 7 11zM12 12.500a2.500 2.500 0 100-5 2.500 2.500 0 000 5z'),
    // A microphone, for the voice segment. A round of ammunition, for the weapon in hand.
    mic: fill('M12 14.5a3.2 3.2 0 0 0 3.2-3.2V5.7a3.2 3.2 0 0 0-6.4 0v5.6a3.2 3.2 0 0 0 3.2 3.2zm5.4-3.2a5.4 5.4 0 0 1-10.8 0H4.800a7.2 7.2 0 0 0 6.2 7.100V21h2v-2.600a7.2 7.2 0 0 0 6.2-7.100h-1.800z'),
    // The law bar's keys: a tablet for the MDT, a list for the calls on the board, a warning for panic.
    mdt: line('M6 3h12a1.500 1.500 0 011.500 1.500v15A1.500 1.500 0 0118 21H6a1.500 1.500 0 01-1.500-1.500v-15A1.500 1.500 0 016 3zM10.500 17.500h3'),
    calls: line('M8 7h12M8 12h12M8 17h12M4 7h.010M4 12h.010M4 17h.010'),
    panic: line('M12 4L2.500 20h19zM12 10v4.500M12 17.500h.010'),
    // Voice, by how it is carried: a head with its mouth open for talking to those nearby, and
    // a handheld radio for the radio. Two drawings, so the two are never mistaken for each other.
    talker: fill('M9 8L13.600 6A5 5 0 1 0 13.600 10zM2 21v-1.500c0-3 3-5 7-5s7 2 7 5V21zM16.500 7.200h5v1.600h-5zM16.200 4.900l3.900-2 .700 1.400-3.900 2zM16.900 9.700l3.900 2-.700 1.400-3.900-2z'),
    radio: line('M8 9h8v12H8zM10.500 9V3M11 13h2M11 17h2'),
    ammo: fill('M12 2c2.1 2.300 3.2 4.800 3.2 7.300V12H8.800V9.300C8.800 6.800 9.900 4.300 12 2zM8.800 13.800h6.400V22H8.800v-8.200z'),
    // The weapon in hand, by its type. Plain outlines, so they read at a small size.
    pistol: fill('M2.500 6.500h17.500v1.500h1.500v3h-8l-1.200 2.500H9.500l-1 6h-4.500l1.500-8.500H2.500z'),
    smg: fill('M2 8h16V6.500h2V8h2v3h-7.500l-.500 1.500h-2l-.500 6h-3l.500-6H7l-1 3H3l1-4.500H2z'),
    rifle: fill('M1.500 9.500h13V8h2v1.500h6V12h-8.500l-.800 1.800h-2.200l-1 4.200H7.200l1-4.200H6.500l-1.200 2.700H2.200l1.300-4.500h-2z'),
    shotgun: fill('M1.500 9.500h21v2h-10v1.500H9l-1.200 3.500H4.500l1.200-5H1.500z'),
    melee: fill('M20.500 3.500c-5 .500-9.500 3.500-13 8.500l2.500 2.500c5-3.500 8.500-7 10.500-11zM6.500 13.500l-3 3 1.500 1.500-1.500 1.500 1 1 1.500-1.500 1.500 1.500 3-3z'),
    thrown: fill('M10 2.500h4v2.500h-1v1.100a7 7 0 11-2 0V5h-1zM16 3h3.500v1.500H16z'),
  };

  const el = (tag, cls, text) => { const n = document.createElement(tag); if (cls) n.className = cls; if (text !== undefined) n.textContent = text; return n; };
  const $ = (id) => document.getElementById(id);

  // Keeps a container in step with a list of items, by key. New ones drift in, gone ones ebb out.
  function sync(container, items, make, update) {
    const have = new Map();
    for (const node of container.children) if (!node.classList.contains('out')) have.set(node.dataset.key, node);

    let before = null;
    for (const item of items) {
      let node = have.get(item.key);
      if (node) have.delete(item.key);
      else { node = make(item); node.dataset.key = item.key; node.classList.add('in'); }
      update(node, item);
      if (node.previousElementSibling !== before || node.parentNode !== container) container.insertBefore(node, before ? before.nextSibling : container.firstChild);
      before = node;
    }

    for (const node of have.values()) {
      node.classList.remove('in');
      node.classList.add('out');
      setTimeout(() => node.remove(), 320);
    }
  }

  // The status strip. Each status is a segment of one joined bar: an icon and a word. The
  // segment's own fill is the level, so a full segment is fine and the colour drains away as it
  // gets worse. These are tools, so a change is made to catch the eye:
  //   it drops by a real amount   the segment flashes twice
  //   it crosses its low mark     the fill deepens toward red        (.look)
  //   far past the mark           it pulses, and keeps pulsing       (.now)
  // A status that is fine and not one of the two always shown is simply not on the strip.
  // 'state' is a fact about the player and not a level, such as being cuffed: a word with no fill.
  const SMALL = new Set(['health', 'armour', 'hunger', 'thirst', 'stress', 'air', 'stamina', 'state']);
  // Readings that belong to the vehicle. They sit in the vehicle's bar, bottom right.
  const BAR = new Set(['altitude', 'heading', 'climb', 'depth']);
  const WORD = { health: 'Health', armour: 'Armour', hunger: 'Food', thirst: 'Water', stress: 'Stress', air: 'Air', stamina: 'Stamina', depth: 'Depth' };
  // A drop of at least this share of the whole counts as a hit. Smaller changes, like slow
  // hunger, do not flash.
  const HIT = 0.03;

  function makeRing() {
    const node = el('div', 'seg');
    // n is a count beside the word. Only the weapon segment uses it: rounds in the clip, then
    // rounds left to load.
    node.append(el('div', 'fill'), el('span', 'g'), el('span', 'w'), el('span', 'n'));
    return node;
  }

  function updateRing(node, d) {
    const max = d.max && d.max > 0 ? d.max : 100;
    const part = Math.max(0, Math.min(1, d.value / max));

    const was = Number(node.dataset.part);
    // Voice is not a level, so a shorter talking distance is not a hit.
    // Nor is a round fired: a weapon would flash the strip with every shot.
    if (d.kind !== 'voice' && d.kind !== 'weapon' && d.glyph !== 'ammo' && !Number.isNaN(was) && was - part >= HIT) {
      // Restart the flash even if one is still running.
      node.classList.remove('hit');
      void node.offsetWidth;
      node.classList.add('hit');
    }
    node.dataset.part = String(part);

    node.style.setProperty('--lvl', (part * 100) + '%');
    node.classList.toggle('look', d.level === 'look');
    node.classList.toggle('now', d.level === 'now');
    // The voice segment: lit while the player talks, and marked while it is the radio.
    node.classList.toggle('voice', d.kind === 'voice');
    node.classList.toggle('talk', d.kind === 'voice' && !!d.talking);
    node.classList.toggle('radio', d.kind === 'voice' && !!d.radio);
    // With no word to show it is only the drawing, and takes only the room of one.
    node.classList.toggle('bare', d.kind === 'voice' && !d.label);
    // A fact and not a level: no fill.
    node.classList.toggle('state', d.kind === 'state');

    const g = node.querySelector('.g'), name = d.glyph || d.kind;
    if (g.dataset.g !== (name || '#')) {
      g.dataset.g = name || '#';
      if (GLYPH[name]) g.innerHTML = GLYPH[name]; else g.textContent = '';
    }

    // A word a script sent wins. Otherwise the HUD's own word for this kind of status.
    const word = (typeof d.label === 'string' && d.label) || WORD[d.kind] || '';
    const w = node.querySelector('.w');
    if (w.textContent !== word) w.textContent = word;

    // The weapon segment: a count beside the name, a sweep while it reloads, and no fill at
    // all for a weapon that takes no ammunition.
    node.classList.toggle('weapon', d.kind === 'weapon');
    node.classList.toggle('reload', d.kind === 'weapon' && !!d.reloading);
    node.classList.toggle('plain', d.kind === 'weapon' && !!d.plain);
    // The duty block, first on the strip while on duty: the department, with the callsign
    // beside it, on an echo of the badge.
    node.classList.toggle('duty', d.kind === 'duty');
    const n = node.querySelector('.n');
    const count = (d.kind === 'weapon' || d.kind === 'duty') && typeof d.count === 'string' ? d.count : '';
    if (n.textContent !== count) n.textContent = count;
  }

  // A number that glides to its new value, so a few updates a second look smooth.
  function glide(node, to) {
    const from = Number(node.dataset.n || to);
    node.dataset.n = String(to);
    if (from === to || node.dataset.busy) { if (!node.dataset.busy) node.textContent = String(to); return; }

    node.dataset.busy = '1';
    const started = performance.now();
    const step = (now) => {
      const target = Number(node.dataset.n);
      const t = Math.min(1, (now - started) / 160);
      node.textContent = String(Math.round(from + (target - from) * t));
      if (t < 1) requestAnimationFrame(step); else delete node.dataset.busy;
    };
    requestAnimationFrame(step);
  }

  // The small speedometer: an arc that fills, with the number inside it. The arc is three
  // quarters of a circle, open at the bottom. Its top speed depends on the unit.
  const ARC = 2 * Math.PI * 42 * 0.75;
  const TOP_SPEED = { 'mph': 160, 'km/h': 260, 'knots': 140 };
  const GAUGE = `<svg class="arc" viewBox="0 0 100 100" aria-hidden="true">
    <circle class="track" cx="50" cy="50" r="42" stroke-dasharray="${ARC} 999" transform="rotate(135 50 50)"/>
    <circle class="fill" cx="50" cy="50" r="42" stroke-dasharray="0 999" transform="rotate(135 50 50)"/></svg>`;

  // The vehicle's speed as last drawn, and whether the emergency dial was sent a speed of its
  // own. The law dial shows one or the other as its big number.
  let ownSpeed = { value: 0, unit: 'mph' }, callOwn = false;

  function makeBig(d) {
    const node = el('div', 'big ' + (d.kind === 'speed' ? 'speed' : 'other'));
    if (d.kind === 'speed') node.insertAdjacentHTML('beforeend', GAUGE);
    node.append(el('div', 'n'), el('div', 'u'));
    return node;
  }

  function updateBig(node, d) {
    glide(node.querySelector('.n'), Math.round(d.value));
    const unit = (d.kind === 'speed' ? d.label : d.unit) || '';
    node.querySelector('.u').textContent = unit;

    const fill = node.querySelector('.fill');
    if (fill) {
      const share = Math.max(0, Math.min(1, d.value / (TOP_SPEED[unit] || 160)));
      fill.setAttribute('stroke-dasharray', `${ARC * share} 999`);
      // The block style draws the same share as a line under the number.
      node.style.setProperty('--lvl', (share * 100) + '%');
      // The law dial shows this speed as its big number, unless the call sent its own.
      ownSpeed = { value: d.value, unit };
      const dial = document.body.classList.contains('law') && document.body.classList.contains('call') && !callOwn && $('call').querySelector('.big');
      if (dial) { dial.textContent = String(Math.round(d.value)); callSpeed(d.value); }
      // In race mode the race dial shows it too.
      if (document.body.classList.contains('race')) raceSpeed();
    }
  }

  function makeFuel() {
    const node = el('div', 'fuel'), label = el('div', 'label'), bar = el('div', 'line');
    label.append(el('span', '', 'Fuel'), el('span'));
    bar.append(el('div', 'have'));
    node.append(label, bar);
    return node;
  }

  function updateFuel(node, d) {
    const max = d.max && d.max > 0 ? d.max : 100, pct = Math.max(0, Math.min(100, (d.value / max) * 100));
    node.querySelector('.have').style.width = pct + '%';
    node.querySelector('.label span:last-child').textContent = Math.round(pct) + '%';
    node.classList.toggle('look', d.level === 'look');
    node.classList.toggle('now', d.level === 'now');
  }

  const clocks = new Map();
  const two = (n) => String(n).padStart(2, '0');
  const asClock = (s) => { s = Math.max(0, Math.floor(s)); const h = Math.floor(s / 3600), m = Math.floor((s % 3600) / 60); return h ? `${h}:${two(m)}:${two(s % 60)}` : `${m}:${two(s % 60)}`; };

  function makeReadout() {
    const node = el('div', 'readout');
    node.append(el('div', 'l'), el('div', 'v'));
    return node;
  }

  function updateReadout(node, r) {
    node.querySelector('.l').textContent = r.label || '';
    if (r.clock) clocks.set(r.key, { node, mode: r.clock.mode, seconds: r.clock.seconds, running: r.clock.running, at: performance.now() });
    else { clocks.delete(r.key); node.querySelector('.v').textContent = r.value || ''; node.classList.remove('urgent'); }
  }

  // The clocks tick here, between messages. They only show the time. The script that owns one,
  // on the server, decides what the time means.
  function tick() {
    const now = performance.now();
    for (const [key, c] of clocks) {
      if (!c.node.isConnected) { clocks.delete(key); continue; }
      const ran = c.running ? (now - c.at) / 1000 : 0;
      const seconds = c.mode === 'down' ? Math.max(0, c.seconds - ran) : c.seconds + ran;
      c.node.querySelector('.v').textContent = asClock(seconds);
      c.node.classList.toggle('urgent', c.mode === 'down' && c.running && seconds <= 30);
    }
  }
  setInterval(tick, 250);

  function makeWarn() {
    const node = el('div', 'warn');
    node.append(el('span', 'c'), el('span', 't'));
    return node;
  }

  function updateWarn(node, w) {
    node.className = 'warn ' + (w.level || 'look') + (node.classList.contains('in') ? ' in' : '') + (GLYPH[w.glyph] ? '' : ' noglyph');
    const c = node.querySelector('.c');
    c.hidden = !GLYPH[w.glyph];
    if (GLYPH[w.glyph] && c.dataset.g !== w.glyph) { c.dataset.g = w.glyph; c.innerHTML = GLYPH[w.glyph]; }
    node.querySelector('.t').textContent = w.text;
  }

  const driveNums = el('div', 'nums'), driveFuel = el('div');
  // The race mode button sits at the front of the bar. The mouse steers the camera while a
  // player drives, so it can be clicked only while the command box is open, which is when the
  // pointer is free. It also shows the state at a glance: dim is off, orange is on.
  const raceBtn = el('button', 'racebtn');
  raceBtn.type = 'button';
  raceBtn.title = 'Race mode';
  raceBtn.innerHTML = '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M4 17a8 8 0 0 1 16 0" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round"/><path d="M12 17l4.500-6" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round"/><circle cx="12" cy="17" r="1.800" fill="currentColor"/></svg>';
  raceBtn.addEventListener('click', () => {
    fetch('https://dps_hud/race_toggle', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: '{}' }).catch(() => {});
  });
  $('drive').append(driveNums, driveFuel, raceBtn);

  // Race mode swaps two readings. The speed leaves the bar for the middle of the dial, where
  // a speedometer is, and the revs take its place on the bar as a number.
  const revSeg = el('div', 'big speed revs');
  revSeg.append(el('div', 'n', '0'), el('div', 'u', 'rpm'));
  // The revs are also a strip of lights between the dial and the bar: the shift lights.
  const revLights = el('div', 'revlights');
  for (let i = 0; i < 10; i++) revLights.append(el('i'));
  $('drive').append(revSeg, revLights);

  // The race dial is a speedometer. Its sweep, its big number and the numbers round it are
  // all the car's own speed, so they are set together, from the speed as last drawn.
  function raceSpeed() {
    const race = $('race');
    if (!race.firstChild) return;
    // A race car goes past the everyday top speed, so the race dial reads higher: to 240 mph
    // in steps of 30, which takes in a car doing 220.
    const top = ({ 'mph': 240, 'km/h': 400 })[ownSpeed.unit] || 240, share = Math.max(0, Math.min(1, ownSpeed.value / top));
    race.querySelector('.spd').textContent = String(Math.round(ownSpeed.value));
    race.querySelector('.spd-unit').textContent = ownSpeed.unit;
    race.querySelector('.revs').setAttribute('stroke-dasharray', `${(half(RACE.r) * share).toFixed(1)} ${half(RACE.r).toFixed(1)}`);
    // The numbers round the dial follow the unit: 30 to 210 for mph.
    if (race.dataset.top === String(top)) return;
    race.dataset.top = String(top);
    race.querySelectorAll('.num').forEach((n, i) => { n.textContent = String(Math.round((i + 1) * top / RACE.top)); });
  }

  // The swap is shown, not just made: a copy of the number flies from where it was to where
  // it is going, shrinking or growing to fit, and the real one appears as it lands.
  function zip(from, to, text) {
    if (!from.width || !to.width || window.matchMedia('(prefers-reduced-motion: reduce)').matches) return null;
    const ghost = el('div', 'zip', text);
    ghost.style.left = from.left + 'px'; ghost.style.top = from.top + 'px';
    ghost.style.width = from.width + 'px'; ghost.style.height = from.height + 'px';
    ghost.style.fontSize = (from.height * 0.9) + 'px'; ghost.style.lineHeight = from.height + 'px';
    document.body.append(ghost);
    const dx = (to.left + to.width / 2) - (from.left + from.width / 2), dy = (to.top + to.height / 2) - (from.top + from.height / 2);
    const fly = ghost.animate([{ transform: 'none' }, { transform: `translate(${dx}px, ${dy}px) scale(${to.height / from.height})` }], { duration: 440, easing: 'cubic-bezier(0.16, 0.8, 0.3, 1)' });
    fly.onfinish = () => ghost.remove();
    return fly;
  }

  // Under the emergency dial the corner is three pieces with a gap between each: the dial, a
  // strip of lamps, and the bar. The bar is as wide as the dial, with the speed in the middle
  // and a small mark for each tool at its end: dim is off, lit is on, red needs a look.
  const slot = (glyph) => { const s = el('span', 'slot'); s.innerHTML = GLYPH[glyph]; return s; };
  const SLOT = { mdt: slot('mdt'), calls: slot('calls'), panic: slot('panic'), plate: slot('plate'), radar: slot('radar') };
  for (const name of ['mdt', 'calls', 'panic']) SLOT[name].classList.add('key', name);
  const slots = el('div', 'slots');
  // Keys first, because the left is read first. Then the tools.
  slots.append(SLOT.mdt, SLOT.calls, SLOT.panic, SLOT.plate, SLOT.radar);
  const lamps = el('div', 'lamps');
  for (let i = 0; i < 6; i++) lamps.append(el('i'));
  // The keys ask the game side to act. The page decides nothing about who may: the game and
  // the server do. They take a click, so they are for a moment when the pointer is free.
  const lawKey = (name) => fetch('https://dps_hud/law_key', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ key: name }) }).catch(() => {});
  SLOT.mdt.addEventListener('click', () => lawKey('mdt'));
  // The calls key brings the latest call back out onto the bar. Its number is the calls on the board.
  const callCount = el('b', 'count');
  SLOT.calls.append(callCount);
  SLOT.calls.addEventListener('click', () => window.postMessage({ action: 'incoming', again: true }, '*'));
  function useBoard(d) {
    const n = Math.max(0, Math.min(99, Math.floor(Number(d.calls) || 0)));
    callCount.textContent = n ? String(n) : '';
    SLOT.calls.classList.toggle('on', n > 0);
  }
  // Panic calls every unit, so it takes two clicks. The first arms it for three seconds and a
  // slip of the pointer sends nothing.
  const PANIC_ARMED_MS = 3000;
  let panicTimer = 0;
  SLOT.panic.addEventListener('click', () => {
    clearTimeout(panicTimer);
    if (SLOT.panic.classList.toggle('armed')) panicTimer = setTimeout(() => SLOT.panic.classList.remove('armed'), PANIC_ARMED_MS);
    else lawKey('panic');
  });

  $('drive').append(slots, lamps);
  const setSlot = (key, on, hit) => { SLOT[key].classList.toggle('on', !!on); SLOT[key].classList.toggle('hit', !!hit); };

  // A plate hit slides out of the end of the law bar, as one more segment. The bar's width
  // changes with what is on it, so the hit is placed from where the bar ends now. Anything
  // else that sits on the bar's end, such as the radar, is told, so it can move over.
  function placeHit() {
    const tools = $('tools'), docked = document.body.classList.contains('law') && document.body.classList.contains('call');
    const hit = docked && tools.querySelector('.row.hit');
    document.body.classList.toggle('hit-docked', !!hit);
    if (hit) {
      const bar = $('drive'), seam = parseFloat(getComputedStyle(bar).columnGap) || 0;
      tools.style.right = (window.innerWidth - bar.getBoundingClientRect().left + seam) + 'px';
    } else {
      tools.style.right = '';
    }
    window.dispatchEvent(new Event('dps:bar'));
  }
  // The radar's mark opens the radar panel, and follows it: lit while the panel is open, red
  // while a car is over the alert speed. The panel is its own file, radar.js.
  SLOT.radar.addEventListener('click', () => window.dispatchEvent(new Event('dps:radar')));
  window.addEventListener('dps:radar-state', (e) => setSlot('radar', e.detail.open, e.detail.over));

  // Voice is the first segment of the strip. It is not a level, so it does not come through
  // the dial slot. The game side sends how far the voice carries and whether the player is
  // talking, and the strip is drawn again with it at the front.
  //
  // While the player talks it is only a drawing: a head for those nearby, a radio with its
  // channel for the radio. The name of the talking distance shows only just after it changes.
  //
  // It is on the strip only while it has something to say: for a few seconds after the talking
  // distance changes, and while the player talks. The rest of the time the strip keeps that room.
  const VOICE_STAY_MS = 4000;
  let lastState = { dials: [] }, voice = null, voiceMode = null, voiceUntil = 0, voiceTimer = 0;

  function useVoice(d) {
    const has = typeof d.mode === 'string' && !!d.mode, heard = !!d.talking || !!d.radio;
    // On the radio the name is the channel, not a distance, so it is not a change of distance.
    if (!d.radio) {
      if (has && voiceMode !== null && d.mode !== voiceMode) voiceUntil = Date.now() + VOICE_STAY_MS;
      voiceMode = has ? d.mode : null;
    }
    const left = voiceUntil - Date.now();
    clearTimeout(voiceTimer);
    if (has && !heard && left > 0) voiceTimer = setTimeout(() => { voice = null; render(lastState); }, left + 20);
    voice = has && (heard || left > 0)
      ? { key: '#voice', kind: 'voice', glyph: d.radio ? 'radio' : 'talker', label: d.radio ? (/\d+/.exec(d.mode) || [''])[0] : (left > 0 ? d.mode.slice(0, 14) : ''), value: Math.max(0, Math.min(1, Number(d.share) || 0)), max: 1, talking: !!d.talking, radio: !!d.radio }
      : null;
    render(lastState);
  }

  // The weapon in hand is the last segment of the strip. Like voice, it is not a plain level:
  // it has a name, a type, a clip and what is left to load. So the game side sends it by
  // itself. With nothing in hand the segment is not on the strip at all.
  const WEAPON_TYPES = new Set(['pistol', 'smg', 'rifle', 'shotgun', 'melee', 'thrown']);
  // Below this share of a full clip the fill deepens.
  const CLIP_LOW = 0.25;
  let weapon = null;

  function useWeapon(d) {
    if (typeof d.name !== 'string' || !d.name) { weapon = null; render(lastState); return; }

    const plain = !(Number(d.max) > 0);
    const clip = Math.max(0, Number(d.clip) || 0), max = plain ? 1 : Number(d.max);
    const left = Math.max(0, Number(d.left) || 0);
    const share = plain ? 1 : clip / max;

    weapon = {
      key: '#weapon', kind: 'weapon', glyph: WEAPON_TYPES.has(d.type) ? d.type : 'pistol',
      label: d.reloading ? 'Reloading' : d.name.slice(0, 18),
      value: plain ? 1 : clip, max, plain, reloading: !!d.reloading,
      // In the clip, then left to load. With neither, one plain word.
      count: plain || d.reloading ? '' : (clip === 0 && left === 0 ? 'Empty' : clip + ' / ' + left),
      // An empty clip with nothing left to load is the one that needs you now.
      level: plain || d.reloading ? undefined : (clip === 0 ? 'now' : (share < CLIP_LOW ? 'look' : undefined)),
    };
    render(lastState);
  }

  // On duty. The game side says which department the player is on duty for, and the HUD shifts
  // until they go off duty: the department's colour, an echo of its badge, and its tools.
  // With no department the HUD is the civilian one.
  const SERVICES = new Set(['police', 'sheriff', 'highway', 'parks', 'ems', 'fire', 'city']);
  let duty = null;

  // One row of the tools panel, from what the game side sent. Every word goes in as text.
  function toolRow(t) {
    const row = el('div', 'row' + (t.hit ? ' hit' : ''));

    if (t.tool === 'lights') {
      // Off, lights only, or lights and siren. The siren's tone is the word at the end.
      row.classList.add('lights');
      row.classList.toggle('on', t.state === 'lights' || t.state === 'siren');
      const bar = el('div', 'bar6');
      for (let i = 0; i < 6; i++) bar.append(el('i'));
      row.append(el('span', 'l', 'Lights'), bar, el('span', 'v push', t.state === 'siren' ? String(t.tone || 'Siren').slice(0, 10) : (t.state === 'lights' ? 'Silent' : 'Off')));
    } else if (t.tool === 'radar') {
      // The speed of the car ahead and the car behind, and a speed that has been locked.
      row.classList.add('radar');
      row.append(el('span', 'l', 'Front'), el('span', 'v', String(t.front ?? '--')), el('span', 'l', 'Rear'), el('span', 'v', String(t.rear ?? '--')));
      if (t.lock != null) row.append(el('span', 'l push', 'Lock'), el('span', 'v', String(t.lock)), el('span', 'u', 'mph'));
    } else if (t.tool === 'plate') {
      // The plate reader: a plate, and what came back for it.
      row.classList.add('plate');
      row.append(el('span', 'l', String(t.side || 'Plate').slice(0, 6)), el('span', 'plate', String(t.plate || '').slice(0, 9)), el('span', 'v push', String(t.note || 'Clear').slice(0, 14)));
    } else if (t.tool === 'rec') {
      row.append(el('span', 'rec'), el('span', 'l', 'Body cam'), el('span', 'v push', String(t.time || '').slice(0, 9)));
    } else {
      row.append(el('span', 'l', String(t.label || '').slice(0, 14)), el('span', 'v push', String(t.value || '').slice(0, 14)));
      if (t.unit) row.append(el('span', 'u', String(t.unit).slice(0, 6)));
    }

    return row;
  }

  function useService(d) {
    const svc = SERVICES.has(d.dept) ? d.dept : null;
    if (svc) document.body.dataset.svc = svc; else delete document.body.dataset.svc;
    // The law departments get the compact bar under the dial, with the tool marks.
    document.body.classList.toggle('law', svc === 'police' || svc === 'sheriff' || svc === 'highway');

    duty = svc ? { key: '#duty', kind: 'duty', glyph: 'badge_' + svc, label: String(d.name || svc).slice(0, 10), count: String(d.callsign || '').slice(0, 10), value: 1, max: 1 } : null;
    $('tools').replaceChildren(...(svc && Array.isArray(d.tools) ? d.tools.slice(0, 6).map(toolRow) : []));
    // The plate reader's mark on the dial's bar: lit while the reader runs, red on a hit.
    const reader = svc && Array.isArray(d.tools) ? d.tools.find((t) => t && t.tool === 'plate') : null;
    setSlot('plate', reader, reader && reader.hit);
    placeHit();
    // A radar script sends its speeds as a tool, as it always has. They go on to the radar
    // panel, which shows them when it is open.
    const radar = svc && Array.isArray(d.tools) ? d.tools.find((t) => t && t.tool === 'radar') : null;
    if (radar) window.postMessage({ action: 'radar', front: radar.front, rear: radar.rear, lock: radar.lock, unit: radar.unit }, '*');
    render(lastState);
  }

  // The crosshair: our own small mark, shown only while the player aims. `spread` runs from 0,
  // still and steady, to 1, moving or firing, and opens the mark a little.
  function useAim(d) {
    const aim = $('aim');
    if (!aim) return;
    aim.classList.toggle('on', !!d.on);
    aim.style.setProperty('--spread', String(Math.max(0, Math.min(1, Number(d.spread) || 0))));
  }

  // Race mode: a half dial over the vehicle's bar, for a car that has it switched on. The
  // game side sends revs as a share of the top, the gear, and boost if the car has any.
  // The sweep runs close to the dial's own edge, so the room is on the inside, where the
  // readings are, and not wasted round the outside.
  const RACE = { cx: 118, cy: 118, r: 108, redFrom: 0.82, top: 8 };
  // The two pedal bars: short, with a letter under each so they are not read as a number.
  // They stand on a line just above their letters and fill upward from it.
  const PEDAL = { tall: 12, foot: 107 };
  // The length of a half circle of radius r.
  const half = (r) => Math.PI * r;
  const arcPath = (r) => `M ${RACE.cx - r} ${RACE.cy} A ${r} ${r} 0 0 1 ${RACE.cx + r} ${RACE.cy}`;

  // Boost is a thin line tucked under the speed sweep, between the sweep and the numbers. It
  // was an arc of its own in the middle of the dial, where it ran through the gear, the pedals
  // and the tyres. Out here it leaves the whole middle free. Angles are measured from the
  // right, as the dial's own ticks are.
  const BOOST = (() => {
    const r = RACE.r - 8, from = 180, to = 0;
    const at = (deg) => `${(RACE.cx + Math.cos(deg * Math.PI / 180) * r).toFixed(1)} ${(RACE.cy - Math.sin(deg * Math.PI / 180) * r).toFixed(1)}`;
    return { path: `M ${at(from)} A ${r} ${r} 0 0 1 ${at(to)}`, len: r * (from - to) * Math.PI / 180 };
  })();

  function buildRace() {
    const len = half(RACE.r), red = len * RACE.redFrom;
    let marks = '';
    // A tick and a number at each thousand revs, from 0 on the left to the top on the right.
    for (let i = 0; i <= RACE.top; i++) {
      const a = Math.PI * (1 - i / RACE.top), cos = Math.cos(a), sin = Math.sin(a);
      const at = (r) => `${(RACE.cx + cos * r).toFixed(1)} ${(RACE.cy - sin * r).toFixed(1)}`;
      marks += `<path class="tick" d="M ${at(RACE.r - 12)} L ${at(RACE.r - 17)}"/>`;
      // The first and the last number would sit on the dial's bottom edge and be cut in half
      // by the bar under it. Their ticks are enough.
      if (i === 0 || i === RACE.top) continue;
      const [x, y] = at(RACE.r - 24).split(' ');
      marks += `<text class="num" x="${x}" y="${(Number(y) + 3).toFixed(1)}"></text>`;
    }

    $('race').innerHTML = `<svg viewBox="0 0 236 118">
      <defs><linearGradient id="race-fill" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#ffc24a"/><stop offset="0.8" stop-color="#ff8a3d"/><stop offset="1" stop-color="#ff5c8a"/></linearGradient></defs>
      <path class="track" d="${arcPath(RACE.r)}"/>
      <path class="redline" d="${arcPath(RACE.r)}" stroke-dasharray="0 ${red.toFixed(1)} ${(len - red).toFixed(1)}"/>
      <path class="revs" d="${arcPath(RACE.r)}" stroke-dasharray="0 ${len.toFixed(1)}"/>
      ${marks}
      <path class="boost-track" d="${BOOST.path}"/>
      <path class="boost" d="${BOOST.path}" stroke-dasharray="0 ${BOOST.len.toFixed(1)}"/>
      <text class="gear" x="118" y="72"><tspan class="g-n">N</tspan><tspan class="g-s" dx="1" dy="-5"></tspan></text>
      <text class="spd" x="118" y="106"></text>
      <text class="spd-unit" x="118" y="116"></text>
      <g class="tyres">
        <rect class="tyre" x="157" y="95" width="6" height="9" rx="1.5"/><rect class="tyre" x="166" y="95" width="6" height="9" rx="1.5"/>
        <rect class="tyre" x="157" y="107" width="6" height="9" rx="1.5"/><rect class="tyre" x="166" y="107" width="6" height="9" rx="1.5"/>
      </g>
      <g class="pedals">
        <text class="pedal-word" x="67" y="116">B</text><text class="pedal-word" x="76" y="116">T</text>
        <rect class="pedal-back" x="64" y="${PEDAL.foot - PEDAL.tall}" width="6" height="${PEDAL.tall}" rx="1.5"/><rect class="pedal brake" x="64" y="${PEDAL.foot}" width="6" height="0" rx="1.5"/>
        <rect class="pedal-back" x="73" y="${PEDAL.foot - PEDAL.tall}" width="6" height="${PEDAL.tall}" rx="1.5"/><rect class="pedal throttle" x="73" y="${PEDAL.foot}" width="6" height="0" rx="1.5"/>
      </g>
    </svg>`;
  }

  // The emergency dial. On duty in an emergency vehicle it takes the race dial's place: the
  // light bar along the arc, one big number in the middle, a small one to the right, and the
  // vehicle's own state to the left. Built once. After that only words and widths change.
  const LEVELS = ['engine', 'tyres', 'water'];
  const LEVEL_WORD = { engine: 'Eng', tyres: 'Tyr', water: 'H2O' };
  // Where the levels sit. The dial is a half circle, so the room on the left is not a box:
  // the light bar curves in as it rises, and the big number is in the way on the right. The
  // room is widest low down. So each word is set by its right end, against its bar, and the
  // rows shown are kept together around one height, where every one of them clears the arc.
  //   bar      from 55 to 74, short of the big number
  //   word     ends at 52; three letters reach back to about 37
  //   arc      at the highest row used (three rows, the top one) its inner edge is near 35
  const LEVEL = { barX: 55, barW: 19, wordEnd: 52, step: 12, middle: 96 };
  // The right is the mirror of the left. Its number and its word sit on the same two lines as
  // a patrol car's two levels, and as far from the middle as the levels are, so the two sides
  // read as one row each.
  const SIDE = { x: 180, top: LEVEL.middle - 3, bottom: LEVEL.middle + 9 };

  // For the law departments the dial is a speedometer, as the race dial is: a sweep round the
  // edge with numbers inside it, and the driver's own speed in the middle. The lights have
  // their own strip under the dial, so the arc is free for it. Fire and EMS keep the light
  // bar round the arc.
  //   top       the highest speed on the face, by unit: 200 mph in steps of 25
  //   middle    the levels sit a little lower than on the light bar face, under the numbers
  const LAW_FACE = { top: { 'mph': 200, 'km/h': 320 }, middle: 103, sideTop: 100, sideBottom: 112 };
  const lawTop = () => LAW_FACE.top[ownSpeed.unit] || 200;

  function speedFace() {
    let face = `<path class="track" d="${arcPath(RACE.r)}"/><path class="sweep" d="${arcPath(RACE.r)}" stroke-dasharray="0 ${half(RACE.r).toFixed(1)}"/>`;
    for (let i = 0; i <= RACE.top; i++) {
      const a = Math.PI * (1 - i / RACE.top), at = (r) => `${(RACE.cx + Math.cos(a) * r).toFixed(1)} ${(RACE.cy - Math.sin(a) * r).toFixed(1)}`;
      face += `<path class="tick" d="M ${at(RACE.r - 12)} L ${at(RACE.r - 17)}"/>`;
      // The first and the last number would be cut in half by the dial's bottom edge.
      if (i === 0 || i === RACE.top) continue;
      const [x, y] = at(RACE.r - 24).split(' ');
      face += `<text class="num" x="${x}" y="${(Number(y) + 3).toFixed(1)}">${Math.round(i * lawTop() / RACE.top)}</text>`;
    }
    // Boost, where the race dial has it: a thin line under the sweep. Only on a car with it.
    return face + `<path class="boost-track" d="${BOOST.path}"/><path class="boost" d="${BOOST.path}" stroke-dasharray="0 ${BOOST.len.toFixed(1)}"/>`;
  }

  // The sweep on the law dial, as a share of the top of its face.
  function callSpeed(value) {
    const sweep = $('call').querySelector('.sweep');
    if (!sweep) return;
    const share = Math.max(0, Math.min(1, (Number(value) || 0) / lawTop()));
    sweep.setAttribute('stroke-dasharray', `${(half(RACE.r) * share).toFixed(1)} ${half(RACE.r).toFixed(1)}`);
  }

  function buildCall() {
    const law = document.body.classList.contains('law');
    $('call').dataset.kind = law ? 'law' : 'svc';
    // Six blocks along the top of the arc, with a small gap between each. Angles run from 180
    // degrees on the left to 0 on the right.
    let lamps = '';
    for (let i = 0; i < 6; i++) {
      const from = Math.PI * (1 - (i * 30 + 2) / 180), to = Math.PI * (1 - (i * 30 + 28) / 180);
      const at = (a) => `${(RACE.cx + Math.cos(a) * RACE.r).toFixed(1)} ${(RACE.cy - Math.sin(a) * RACE.r).toFixed(1)}`;
      lamps += `<path class="lamp ${i < 3 ? 'red' : 'blue'}" d="M ${at(from)} A ${RACE.r} ${RACE.r} 0 0 1 ${at(to)}"/>`;
    }

    let levels = '';
    // Each level is drawn at its own zero. Which rows show, and so where each one goes, is
    // decided when the numbers arrive (useCall), by moving the group.
    LEVELS.forEach((key) => {
      levels += `<g class="level" data-key="${key}"><text class="lvl-word" x="${LEVEL.wordEnd}" y="6">${LEVEL_WORD[key]}</text>
        <rect class="lvl-back" x="${LEVEL.barX}" y="0" width="${LEVEL.barW}" height="6" rx="1.5"/><rect class="lvl" x="${LEVEL.barX}" y="0" width="${LEVEL.barW}" height="6" rx="1.5"/></g>`;
    });

    $('call').innerHTML = `<svg viewBox="0 0 236 118">${law ? speedFace() : lamps}
      <text class="tone" x="118" y="36"></text>
      <text class="what" x="118" y="58"></text>
      <text class="big" x="118" y="98"></text>
      <text class="unit" x="118" y="112"></text>
      <text class="side" x="${SIDE.x}" y="${law ? LAW_FACE.sideTop : SIDE.top}"></text>
      <text class="sideword" x="${SIDE.x}" y="${law ? LAW_FACE.sideBottom : SIDE.bottom}"></text>
      ${levels}
    </svg>`;
  }

  // A short word from the game side, as text. Never as markup.
  const word = (value, most) => (typeof value === 'string' ? value : (typeof value === 'number' && Number.isFinite(value) ? String(value) : '')).slice(0, most);

  function useCall(d) {
    const call = $('call');
    if (!call) return;

    const on = !!d.on;
    document.body.classList.toggle('call', on);
    if (!on) return;
    // Built once for the kind of department on duty, and again only if that kind changes.
    if (!call.firstChild || call.dataset.kind !== (document.body.classList.contains('law') ? 'law' : 'svc')) buildCall();

    // The light bar: off, lights only, or lights and siren.
    call.classList.toggle('lit', d.lights === 'lights' || d.lights === 'siren');
    call.classList.toggle('loud', d.lights === 'siren');
    call.querySelector('.tone').textContent = d.lights === 'siren' ? word(d.tone || 'Siren', 10) : (d.lights === 'lights' ? 'Silent' : 'Lights off');

    // The middle and the right. A chase shows the other car's speed and the gap. A call shows
    // how far and how long. With neither, the middle says so and the right is empty.
    const target = Number(d.target), own = Number(d.own);
    let what = '', big = '--', unit = '', side = '', sideWord = '', losing = false;

    if (Number.isFinite(target) && target >= 0 && d.target != null) {
      what = 'Target'; big = String(Math.round(target)); unit = word(d.unit || 'mph', 5);
      if (Number.isFinite(own)) {
        const gap = Math.round(target - own);
        side = (gap > 0 ? '+' : '') + gap;
        losing = gap > 2;
        sideWord = gap > 2 ? 'Losing' : (gap < -2 ? 'Gaining' : 'Holding');
      }
    } else if (d.call && typeof d.call === 'object') {
      what = 'To call'; big = word(d.call.dist, 5) || '--'; unit = word(d.call.unit || 'mi', 5);
      side = word(d.call.eta, 6); sideWord = side ? 'ETA' : '';
    } else {
      what = 'No target';
    }

    // For the law departments the dial is the driver's own speedometer, so nobody reads the
    // other car's speed as their own.
    if (document.body.classList.contains('law')) {




      callOwn = d.own != null && Number.isFinite(own);
      // The word over the number is the siren's tone. That it is a speed needs no word.
      what = call.querySelector('.tone').textContent === 'Lights off' ? '' : call.querySelector('.tone').textContent;
      call.querySelector('.tone').textContent = '';
      big = String(Math.round(callOwn ? own : ownSpeed.value)); unit = word(d.unit || ownSpeed.unit || 'mph', 5);
      callSpeed(big);
      const hasBoost = typeof d.boost === 'number', boost = Math.max(0, Math.min(1, Number(d.boost) || 0));
      call.classList.toggle('no-boost', !hasBoost);
      call.querySelector('.boost').setAttribute('stroke-dasharray', `${(BOOST.len * boost).toFixed(1)} ${BOOST.len.toFixed(1)}`);
    }

    lamps.classList.toggle('on', d.lights === 'lights' || d.lights === 'siren');
    placeHit();
    call.classList.toggle('losing', losing);
    call.querySelector('.what').textContent = what;
    call.querySelector('.big').textContent = big;
    call.querySelector('.unit').textContent = unit;
    call.querySelector('.side').textContent = side;
    call.querySelector('.sideword').textContent = sideWord;

    // The vehicle's own state. Each is a share from 0 to 1, and is left out when not sent.
    const shown = [];
    call.querySelectorAll('.level').forEach((group) => {
      const share = Number(d[group.dataset.key]);
      const has = d[group.dataset.key] != null && Number.isFinite(share);
      group.style.display = has ? '' : 'none';
      if (!has) return;
      shown.push(group);
      const s = Math.max(0, Math.min(1, share)), bar = group.querySelector('.lvl');
      bar.setAttribute('width', (LEVEL.barW * s).toFixed(1));
      bar.classList.toggle('look', s < 0.5 && s >= 0.2);
      bar.classList.toggle('now', s < 0.2);
    });
    // The rows that are shown, kept together around one height. Two rows for a patrol car,
    // three for a fire engine, and each set sits where it clears the light bar.
    const top = (call.dataset.kind === 'law' ? LAW_FACE.middle : LEVEL.middle) - ((shown.length - 1) * LEVEL.step + 6) / 2;
    shown.forEach((group, i) => group.setAttribute('transform', `translate(0 ${(top + i * LEVEL.step).toFixed(1)})`));
  }

  // A pedal bar is 21 tall and fills from the bottom up.
  function setPedal(node, share) {
    const h = PEDAL.tall * Math.max(0, Math.min(1, Number(share) || 0));
    node.setAttribute('height', h.toFixed(1));
    node.setAttribute('y', (PEDAL.foot - h).toFixed(1));
  }

  function useRace(d) {
    const race = $('race');
    if (!race) return;

    const on = !!d.on, was = document.body.classList.contains('race');
    // Where the speed is now, before anything moves, so it can be seen to fly to its new place.
    const barSpeed = () => driveNums.querySelector('.big.speed .n');
    const leaving = on === was ? null : (on ? barSpeed() : race.querySelector('.spd'));
    const from = leaving ? leaving.getBoundingClientRect() : null;

    document.body.classList.toggle('race', on);
    raceBtn.classList.toggle('on', on);
    if (on && !race.firstChild) buildRace();
    if (from) {
      if (on) raceSpeed();
      const landing = on ? race.querySelector('.spd') : barSpeed();
      const fly = landing && zip(from, landing.getBoundingClientRect(), String(Math.round(ownSpeed.value)));
      if (fly) { landing.style.visibility = 'hidden'; fly.addEventListener('finish', () => { landing.style.visibility = ''; }); }
    }
    if (!on) { $('racechips').replaceChildren(); delete $('racechips').dataset.which; $('raceg').classList.remove('on'); return; }
    if (!race.firstChild) buildRace();

    // The four tyres, front pair then rear pair, each from 1, sound, down to 0. Below 0 is burst.
    const tyres = race.querySelectorAll('.tyre');
    const wear = Array.isArray(d.tyres) ? d.tyres : [];
    tyres.forEach((t, i) => {
      const w = typeof wear[i] === 'number' ? wear[i] : 1;
      t.classList.toggle('worn', w >= 0 && w < 0.5);
      t.classList.toggle('burst', w < 0);
    });
    race.classList.toggle('no-tyres', !Array.isArray(d.tyres));

    // The pedals: how far down each one is.
    setPedal(race.querySelector('.throttle'), d.throttle);
    setPedal(race.querySelector('.brake'), d.brake);

    // G force: a dot that moves the way the driver is pushed. Right in a left-hand corner,
    // forward under braking, back under power. One whole G reaches the ring.
    const g = $('raceg');
    const hasG = d.g && typeof d.g.x === 'number' && typeof d.g.y === 'number';
    g.classList.toggle('on', !!hasG);
    if (hasG) {
      const limit = (n) => Math.max(-1.3, Math.min(1.3, n));
      g.style.setProperty('--gx', String(limit(d.g.x)));
      g.style.setProperty('--gy', String(limit(d.g.y)));
      g.querySelector('.gv').textContent = Math.hypot(d.g.x, d.g.y).toFixed(1);
    }

    // Small readings above the dial, such as a 0 to 60 time or a drift angle. Each is a short
    // label and a value, and is there only while the game side sends it.
    // Two lamps come first in the same row: the driven wheels are spinning, and the handbrake
    // is on. Each is one word, there only while it is true.
    const lamps = [];
    if (d.spin) lamps.push({ label: 'Wheelspin', value: '', lamp: 'spin' });
    if (d.handbrake) lamps.push({ label: 'Handbrake', value: '', lamp: 'hand' });
    // Cleaned once, here, and everything below works from the cleaned copy: the row's
    // identity, what is drawn, and what is updated. So the three can never disagree.
    const chips = lamps.concat(Array.isArray(d.chips) ? d.chips : []).slice(0, 4).map((c) => ({
      lamp: c && (c.lamp === 'spin' || c.lamp === 'hand') ? c.lamp : '',
      label: String((c && c.label) || '').slice(0, 12),
      value: String((c && c.value) || '').slice(0, 10),
      hot: !!(c && c.hot),
    }));

    // The row is only built again when the SET of readings changes: one arrives or one leaves.
    // While the same readings are up, only their numbers are changed in place. Seen in game:
    // building the row afresh on every message, twenty times a second, replayed each reading's
    // fade-in every time, so they blinked and could not be read.
    const box = $('racechips');
    const which = JSON.stringify(chips.map((c) => [c.lamp, c.label]));
    // Also built again if the row on the page ever holds a different number of readings than
    // it should, so the two cannot drift apart.
    if (box.dataset.which !== which || box.children.length !== chips.length) {
      box.dataset.which = which;
      box.replaceChildren(...chips.map((c) => {
        const chip = el('div', 'chip' + (c.lamp ? ' lamp ' + c.lamp : ''));
        chip.append(el('span', 'l', c.label), el('span', 'v'));
        return chip;
      }));
    }
    chips.forEach((c, i) => {
      const chip = box.children[i];
      const v = chip && chip.querySelector('.v');
      if (!v) return;
      chip.classList.toggle('hot', c.hot);
      if (v.textContent !== c.value) v.textContent = c.value;
    });

    const revs = Math.max(0, Math.min(1, Number(d.revs) || 0));
    // The revs are the strip of lights between the dial and the bar. They fill as the revs
    // climb and all flash past the red line: change up.
    const lit = Math.round(revs * revLights.children.length);
    for (let i = 0; i < revLights.children.length; i++) revLights.children[i].classList.toggle('on', i < lit);
    revLights.classList.toggle('shift', revs >= RACE.redFrom + 0.1);
    race.classList.toggle('shift', revs >= RACE.redFrom + 0.1);

    // 0 is neutral and anything below is reverse, as the game counts gears.
    const gear = Number(d.gear);
    // A forward gear reads as 1st, 2nd, 3rd: the number, with its ending small and raised
    // beside it, so it is not taken for a speed. Neutral and reverse are a letter alone.
    race.querySelector('.g-n').textContent = gear > 0 ? String(gear) : (gear < 0 ? 'R' : 'N');
    race.querySelector('.g-s').textContent = gear > 0 ? (['st', 'nd', 'rd'][gear - 1] || 'th') : '';
    // The revs as a number are the bar's end block now, with the line under it as the share.
    revSeg.querySelector('.n').textContent = String(Math.round(revs * RACE.top * 10) * 100);
    revSeg.style.setProperty('--lvl', (revs * 100) + '%');
    raceSpeed();

    // Boost is not drawn at all on a car without it.
    const hasBoost = typeof d.boost === 'number';
    race.classList.toggle('no-boost', !hasBoost);
    if (hasBoost) {
      const share = Math.max(0, Math.min(1, d.boost));
      race.querySelector('.boost').setAttribute('stroke-dasharray', `${(BOOST.len * share).toFixed(1)} ${BOOST.len.toFixed(1)}`);
    }
  }

  function render(state) {
    lastState = state;
    document.body.classList.toggle('down', !!state.down);
    // The race mode button shows only for the driver of a road vehicle: while there is a speed
    // on the bar, and not in a boat or an aircraft, which have their own dial.
    document.body.classList.toggle('driving', (state.dials || []).some((d) => d.kind === 'speed'));

    const dials = state.dials || [];
    const strip = dials.filter((d) => SMALL.has(d.kind) || !d.kind);
    if (voice) strip.unshift(voice);
    // On duty, the duty block is the very first thing on the strip.
    if (duty) strip.unshift(duty);
    if (weapon) strip.push(weapon);
    sync($('rings'), strip, makeRing, updateRing);
    // Height first, then speed, so speed always sits in the same corner.
    // The readings that belong to the vehicle sit in the bar as blocks: height and climb in
    // an aircraft, depth in a boat. Speed is always the end block.
    sync(driveNums, dials.filter((d) => BAR.has(d.kind)).concat(dials.filter((d) => d.kind === 'speed')), makeBig, updateBig);
    sync(driveFuel, dials.filter((d) => d.kind === 'fuel'), makeFuel, updateFuel);

    sync($('tracker'), state.tracker ? [state.tracker] : [], () => el('div', 'tracker'), (node, t) => { node.textContent = t.text; });
    sync($('readouts'), state.readouts || [], makeReadout, updateReadout);
    sync($('warnings'), state.warnings || [], makeWarn, updateWarn);
    tick();
  }

  // Short sounds, such as the click of handcuffs. They play from this page so the city needs no
  // second hidden page for them. Only a plain file name from this page's own sounds folder.
  const playing = new Map();

  function playSound(name, volume) {
    if (typeof name !== 'string' || !/^[A-Za-z0-9_]{1,40}$/.test(name)) return;

    volume = Math.max(0, Math.min(0.6, Number(volume) || 0));
    if (volume === 0) return;

    // The same sound asked for again restarts, so two cuff clicks do not pile up.
    const old = playing.get(name);
    if (old) old.pause();

    const audio = new Audio('sounds/' + name + '.ogg');
    audio.volume = volume;
    audio.addEventListener('ended', () => playing.delete(name));
    playing.set(name, audio);
    audio.play().catch(() => playing.delete(name));
  }

  // The game side says where the minimap is, as parts of the screen from 0 to 1. It sits in the
  // top left corner. The job line and the readouts are placed from that box, so they start
  // just right of the map on any screen and never on it. The rings keep the bottom left
  // corner, in line with the map's left edge. While the HUD is away nothing is drawn.
  function placeByMap(d) {
    const part = (n, fallback) => (typeof n === 'number' && n >= 0 && n <= 1 ? n : fallback);
    const left = part(d.left, 0.025), top = part(d.top, 0.025), width = part(d.width, 0.14);
    const root = document.documentElement.style;

    root.setProperty('--map-left', (left * 100) + 'vw');
    root.setProperty('--map-right', ((left + width) * 100) + 'vw');
    root.setProperty('--map-top', (top * 100) + 'vh');
    root.setProperty('--map-size', (part(d.height, 0.182) * 100) + 'vh');
    // The safe area: how far the game keeps its own HUD from the sides and from top and bottom.
    // The strip and the vehicle's bar sit in from the corners by the game's safe area. A player
    // whose safe zone is set to its widest has a safe area of nothing, and the HUD then sat
    // flush against the screen edge and on top of the game's own text in the corner. So there
    // is always at least this much relief, in units of one 1080th of the screen's height: about
    // the gap the map keeps from the left edge.
    const RELIEF = 24;
    const sideAtLeast = (RELIEF / 1080) * (innerHeight / innerWidth), edgeAtLeast = RELIEF / 1080;
    root.setProperty('--safe-side', (Math.max(part(d.safeSide, 0.025), sideAtLeast) * 100) + 'vw');
    root.setProperty('--safe-edge', (Math.max(part(d.safeTop, 0.025), edgeAtLeast) * 100) + 'vh');

    document.body.classList.toggle('map', !!d.on);
    // 'block' is the car bar: a joined strip like the status strip, with speed as its end
    // block. 'ring' is the small round speedometer. 'number' is the large plain number.
    const style = ['block', 'ring', 'number'].includes(d.speedStyle) ? d.speedStyle : 'block';
    document.body.classList.toggle('speed-block', style === 'block');
    document.body.classList.toggle('speed-ring', style === 'ring');
    document.body.classList.toggle('away', !!d.away);
  }

  // The compass on the ring: N, E, S and W, and a small tick every 15 degrees between them.
  // Built once. The whole thing turns with the camera. Each letter turns back the other way,
  // so it always reads upright.
  // The map's ring is the same compass in everything. Direction for flying and boating is the
  // heading arc, bottom right with the speed and fuel. See below.
  (() => {
    const holder = $('north');
    holder.textContent = '';
    for (let degrees = 0; degrees < 360; degrees += 15) {
      const spoke = el('div', 'spoke');
      spoke.style.transform = `rotate(${degrees}deg)`;
      const letter = { 0: 'N', 90: 'E', 180: 'S', 270: 'W' }[degrees];
      if (letter) {
        const mark = el('span', letter === 'N' ? 'letter n' : 'letter', letter);
        mark.style.setProperty('--at', degrees + 'deg');
        spoke.append(mark);
      } else {
        spoke.append(el('i', degrees % 45 === 0 ? 'tick long' : 'tick'));
      }
      holder.append(spoke);
    }
  })();

  // The heading arc: a half moon over the speed and fuel, only in a boat or an aircraft. It
  // is the front half of a compass. The card turns under a fixed marker at the top, so the
  // slice of horizon ahead slides sideways as the player turns. Plain letters for the eight
  // points, a tick every 10 degrees, and no numbers on the card. The heading is one number
  // in the middle. A small mark rides the card to show where the waypoint is.
  (() => {
    const card = $('card');
    const POINT = { 0: 'N', 45: 'NE', 90: 'E', 135: 'SE', 180: 'S', 225: 'SW', 270: 'W', 315: 'NW' };

    for (let degrees = 0; degrees < 360; degrees += 5) {
      const spoke = el('div', 'ray');
      spoke.style.transform = `rotate(${degrees}deg)`;
      if (POINT[degrees]) {
        const mark = el('span', 'pt' + (degrees % 90 === 0 ? ' main' : '') + (degrees === 0 ? ' n' : ''), POINT[degrees]);
        mark.style.setProperty('--at', degrees + 'deg');
        spoke.append(mark);
      } else if (degrees % 10 === 0) {
        spoke.append(el('i', 'tk'));
      } else {
        spoke.append(el('i', 'tk small'));
      }
      card.append(spoke);
    }

    const bug = el('div', 'ray bug');
    bug.append(el('i', 'mark'));
    bug.hidden = true;
    card.append(bug);
  })();

  // The game side says whether the player is in a boat or an aircraft, which way its nose
  // points, and the bearing to the waypoint if one is set. Only then does the arc show.
  // The angle is kept running past 360, like the compass, so it turns the short way.
  let arcTurn = 0;
  function useNav(d) {
    const on = (d.mode === 'air' || d.mode === 'sea') && typeof d.heading === 'number';
    document.body.classList.toggle('arc', on);
    if (!on) return;

    const heading = ((Math.round(d.heading) % 360) + 360) % 360;
    $('arcnum').textContent = String(heading).padStart(3, '0') + '°';

    // The card turns the other way to the heading, so the heading sits under the marker.
    arcTurn += (((-heading - arcTurn) % 360) + 540) % 360 - 180;
    $('card').style.setProperty('--turn', arcTurn + 'deg');

    const bug = $('card').querySelector('.bug');
    bug.hidden = typeof d.bearing !== 'number';
    if (!bug.hidden) bug.style.transform = `rotate(${d.bearing}deg)`;

    // The horizon, for an aircraft: bank in degrees, and climb or dive in degrees. Each is
    // limited, so a spin cannot throw the line out of its window.
    const flying = d.mode === 'air' && typeof d.roll === 'number' && typeof d.pitch === 'number';
    document.body.classList.toggle('flying', flying);
    if (flying) {
      const horizon = $('horizon').firstElementChild.style;
      const limit = (n, most) => Math.max(-most, Math.min(most, n));
      horizon.setProperty('--roll', (-limit(d.roll, 60)) + 'deg');
      // Nose up moves the line down. A degree of pitch is a fraction of the window's height.
      horizon.setProperty('--pitch', `calc(var(--u) * ${(limit(d.pitch, 25) * 0.9).toFixed(2)})`);
    }

    // Hover, for a helicopter that has slowed right down. The game side sends how fast it is
    // sliding, in metres a second: right, and forward. The dot sits that far from the cross.
    // Under half a metre a second each way counts as holding still.
    const hover = d.mode === 'air' && d.hover && typeof d.hover.right === 'number' && typeof d.hover.forward === 'number';
    document.body.classList.toggle('hovering', !!hover);
    if (hover) {
      const MOST = 6, REACH = 26, STILL = 0.5;
      const along = (n) => (Math.max(-MOST, Math.min(MOST, n)) / MOST) * REACH;
      const dot = $('hover').style;
      dot.setProperty('--dx', `calc(var(--u) * ${along(d.hover.right).toFixed(2)})`);
      dot.setProperty('--dy', `calc(var(--u) * ${(-along(d.hover.forward)).toFixed(2)})`);
      $('hover').classList.toggle('still', Math.abs(d.hover.right) < STILL && Math.abs(d.hover.forward) < STILL);
    }
  }

  // The street, the area and the postal code, under the map.
  function showPlace(d) {
    const clean = (s) => (typeof s === 'string' ? s.slice(0, 48) : '');
    $('street').textContent = clean(d.street);
    $('area').textContent = [clean(d.area), clean(d.postal)].filter(Boolean).join('  ·  ');
  }

  // The layout: how far an admin moved each part from its own place, as a share of the
  // screen's height. The map and its ring are moved by the game side, through the map's box,
  // so they are not moved again here. The part being moved now gets an outline.
  const MOVED_HERE = ['top', 'rings', 'drive', 'warnings'];
  function useLayout(d) {
    const root = document.documentElement.style, layout = d.layout || {};
    for (const part of MOVED_HERE) {
      const move = layout[part] || {};
      const share = (n) => (typeof n === 'number' && n >= -1 && n <= 1 ? n : 0);
      root.setProperty(`--${part}-x`, (share(move.x) * 100) + 'vh');
      root.setProperty(`--${part}-y`, (share(move.y) * 100) + 'vh');
    }
    if (typeof d.editing === 'string') document.body.dataset.edit = d.editing;
    else delete document.body.dataset.edit;
  }

  // North. The angle is kept running past 360, so going from 359 to 1 turns two degrees the
  // short way and does not spin all the way back round.
  let north = 0;
  function turnNorth(degrees) {
    let step = ((degrees - north) % 360 + 540) % 360 - 180;
    north += step;
    document.documentElement.style.setProperty('--north', north + 'deg');
  }

  window.addEventListener('message', (e) => {
    const d = e.data || {};
    if (d.action === 'state' && d.state) render(d.state);
    else if (d.action === 'sound') playSound(d.name, d.volume);
    else if (d.action === 'map') placeByMap(d);
    // A photo tool, cutscene or faded screen has the game's HUD hidden: the whole page steps back.
    else if (d.action === 'stepback') document.body.classList.toggle('stepback', !!d.on);
    else if (d.action === 'north' && typeof d.degrees === 'number') turnNorth(d.degrees);
    else if (d.action === 'place') showPlace(d);
    else if (d.action === 'layout') useLayout(d);
    else if (d.action === 'nav') useNav(d);
    else if (d.action === 'voice') useVoice(d);
    else if (d.action === 'weapon') useWeapon(d);
    else if (d.action === 'aim') useAim(d);
    else if (d.action === 'race') useRace(d);
    else if (d.action === 'service') useService(d);
    else if (d.action === 'call') useCall(d);
    else if (d.action === 'board') useBoard(d);
  });

  // For looking at the page in a browser. It does nothing in game.
  window.dpsHudPreview = render;
})();
