// dps_hud page: errors and notes go to the troubleshooting log.
//
// An error in this page used to be written nowhere. Now it is caught here and sent to the game
// side, which writes it to the F8 console and the server log with this script's name.
//
// Loaded before the other scripts, so it also catches an error while they load.
(() => {
  const RES = (typeof GetParentResourceName === 'function') ? GetParentResourceName() : 'dps_hud';
  const MAX_LINES = 40;   // per page load, so a fault that repeats cannot flood the log
  let sent = 0;

  function log(message, level) {
    if (sent >= MAX_LINES) return;
    sent++;
    const body = JSON.stringify({ message: String(message).slice(0, 280), level: level || 'info' });
    fetch(`https://${RES}/screen_log`, { method: 'POST', body }).catch(() => {});
  }

  window.addEventListener('error', (e) => {
    const file = String(e.filename || '').split('/').pop() || 'page';
    log(`${e.message} (${file} line ${e.lineno || '?'})`, 'error');
  });

  window.addEventListener('unhandledrejection', (e) => {
    log(`unhandled promise: ${e.reason && e.reason.message ? e.reason.message : e.reason}`, 'error');
  });

  // Other scripts on this page write to the log through this.
  window.dpsLog = log;

  log(`page loaded, ${innerWidth}x${innerHeight}`);
})();
