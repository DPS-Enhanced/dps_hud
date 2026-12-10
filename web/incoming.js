// dps_hud: a dispatch call, as it comes in.
//
// A new call slides out of the bar's end as two more segments: its code, and what and where.
// A routine call slides back in by itself. The most urgent kind flashes and stays until the
// player answers it, so it cannot be missed while driving.
//
// The game side passes on what the dispatch board announced. Nothing is asked for and
// nothing runs between calls.
(() => {
  const piece = document.getElementById('incoming'), bar = document.getElementById('drive');
  if (!piece) return;

  const el = (tag, cls) => { const n = document.createElement(tag); n.className = cls; return n; };
  const code = el('div', 'code'), what = el('div', 'what'), kind = el('span', 'kind'), where = el('span', 'where');
  what.append(kind, where);
  piece.append(code, what);

  // How long a routine call stays out, and how long the slide back in takes.
  const STAY_MS = 9000, LEAVE_MS = 300;
  // The board ranks calls 1 to 4. Only 1 has to be answered.
  const URGENT = 1;
  // The latest call is kept, so the calls key on the bar can bring it back out.
  let timer = 0, showing = null, last = null;

  const text = (value, most) => String(value == null ? '' : value).slice(0, most);
  const seen = (node) => { const box = node.getBoundingClientRect(); return box.width > 0 && box.height > 0; };

  // Where the piece sits: on the end of whatever is already out on the bar, one seam away. With
  // no bar on screen it sits alone in the corner, where the bar would be.
  function place() {
    const out = piece.classList.contains('open');
    const docked = out && !!bar && seen(bar);
    document.body.classList.toggle('incoming-docked', docked);
    piece.classList.toggle('alone', out && !docked);
    if (!out) return;

    const box = piece.getBoundingClientRect(), seam = parseFloat(getComputedStyle(piece).columnGap) || 0;
    if (!docked) { piece.style.left = ''; piece.style.top = ''; return; }
    let end = bar.getBoundingClientRect();
    for (const other of [document.querySelector('body.hit-docked #tools'), document.querySelector('body.radar-docked #radar')]) {
      if (!other || !seen(other)) continue;
      const at = other.getBoundingClientRect();
      if (at.left < end.left) end = at;
    }
    piece.style.left = Math.max(0, end.left - seam - box.width) + 'px';
    // Level with the bottom of the bar: on a bar with a tall speed block, the segments sit along the bottom.
    piece.style.top = (bar.getBoundingClientRect().bottom - box.height) + 'px';
  }

  function leave() {
    clearTimeout(timer);
    if (!showing) return;
    showing = null;
    piece.classList.add('leaving');
    timer = setTimeout(() => { piece.classList.remove('open', 'leaving', 'urgent'); place(); window.dispatchEvent(new Event('dps:incoming')); }, LEAVE_MS);
  }

  function show(call) {
    clearTimeout(timer);
    last = call;
    showing = { id: text(call.id, 40), urgent: Number(call.priority) === URGENT };
    code.textContent = text(call.code, 12) || 'Call';
    kind.textContent = text(call.type, 40);
    where.textContent = text(call.location, 48);
    piece.classList.remove('leaving');
    piece.classList.toggle('urgent', showing.urgent);
    piece.classList.add('open');
    // Run the slide again when one call replaces another.
    piece.style.animation = 'none'; void piece.offsetWidth; piece.style.animation = '';
    place();
    window.dispatchEvent(new Event('dps:incoming'));
    if (!showing.urgent) timer = setTimeout(leave, STAY_MS);
  }

  piece.addEventListener('click', leave);
  window.addEventListener('resize', place);
  window.addEventListener('dps:bar', place);
  window.addEventListener('dps:radar-state', place);
  // The bar slides up as it arrives. A call that came in during the slide measured it too low.
  if (bar) bar.addEventListener('animationend', (e) => { if (e.target === bar) place(); });

  window.addEventListener('message', (e) => {
    const d = e.data || {};
    if (d.action !== 'incoming') return;
    if (d.call && typeof d.call === 'object') show(d.call);
    else if (d.answer) leave();
    else if (d.again && last && !showing) show(last);
  });
})();
