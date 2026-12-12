// =====================================================================
// Kevin Bizimana | 29005 | group tue | PDB tue_29005_kevin_waterpoint_db
// innovation/static/offline.js - offline-first reporting.
// When the browser is offline (or the server cannot be reached), a fault
// report is stored in localStorage instead of being lost. When the
// connection returns, the queue is sent to /api/report, which calls the
// same PL/SQL procedure (register_fault). If the database denies it
// (weekday / holiday rule, ORA-20100) the report stays queued for later;
// any other error (bad code, duplicate) is shown and removed.
// =====================================================================
(function () {
  const KEY = 'wp_offline_queue';
  const load = () => JSON.parse(localStorage.getItem(KEY) || '[]');
  const save = q => { localStorage.setItem(KEY, JSON.stringify(q)); render(); };

  function setNet() {
    const el = document.getElementById('net');
    if (!el) return;
    el.textContent = navigator.onLine ? '● online' : '● offline - reports are queued';
    el.className = 'net ' + (navigator.onLine ? 'up' : 'down');
  }

  function render() {
    const ul = document.getElementById('queue');
    if (!ul) return;
    const q = load();
    document.getElementById('queue-count').textContent = q.length ? '(' + q.length + ' waiting)' : '(empty)';
    ul.innerHTML = '';
    q.forEach(r => {
      const li = document.createElement('li');
      li.textContent = r.code + ' · ' + r.category + ' · queued ' + new Date(r.queuedAt).toLocaleString()
        + (r.lastError ? ' · ' + r.lastError : '');
      ul.appendChild(li);
    });
  }

  async function sync() {
    let q = load();
    if (!q.length || !navigator.onLine) return;
    const keep = [];
    for (const r of q) {
      try {
        const res = await fetch('/api/report', {method: 'POST', headers: {'Content-Type': 'application/json'},
                                                body: JSON.stringify(r)});
        const j = await res.json();
        if (j.ok) { alert('Queued report sent: ticket ' + j.ref); }
        else if (j.retry) { r.lastError = j.message; keep.push(r); }
        else { alert('Queued report for ' + r.code + ' rejected: ' + j.message); }
      } catch (e) { keep.push(r); }     // server unreachable: keep it
    }
    save(keep);
  }

  const form = document.getElementById('report-form');
  if (form) {
    form.addEventListener('submit', async ev => {
      if (navigator.onLine) {
        try { const ping = await fetch('/static/offline.js', {method: 'HEAD', cache: 'no-store'}); if (ping.ok) return; }
        catch (e) { /* fall through to queue */ }
      }
      ev.preventDefault();
      const data = Object.fromEntries(new FormData(form).entries());
      data.queuedAt = Date.now();
      const q = load(); q.push(data); save(q);
      form.reset();
      alert('No connection: the report is saved on this device and will be sent automatically.');
    });
    document.getElementById('sync-now').addEventListener('click', sync);
  }
  window.addEventListener('online', () => { setNet(); sync(); });
  window.addEventListener('offline', setNet);
  setNet(); render(); sync();
})();
