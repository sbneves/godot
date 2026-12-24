// Flight recorder for the preview builds: CRASH_LOG=1 tools/export_web.sh puts it in index.html.
// It turns on the event log (autoload/debug_log.gd) and keeps the last lines on the device, so
// that after a crash, also one that closes the page, the player can copy them and send them.
(() => {
  const KEY = 'crash-log', MAX = 220, start = Date.now();
  window.crashLog = true;
  const store = { get: () => { try { return JSON.parse(localStorage.getItem(KEY)); } catch { return null; } },
    set: (v) => { try { localStorage.setItem(KEY, JSON.stringify(v)); } catch { /* not allowed here */ } } };
  const before = store.get();
  const now = { when: new Date().toISOString(), agent: navigator.userAgent, screen: `${innerWidth}x${innerHeight} @${devicePixelRatio}`, closed: false, lines: [] };
  let memory = null, frames = 0, last = performance.now(), shown = false;
  const add = (text) => {
    now.lines.push(`${((Date.now() - start) / 1000).toFixed(1)} ${String(text).slice(0, 500)}`);
    if (now.lines.length > MAX) now.lines.splice(0, now.lines.length - MAX);
    store.set(now);
  };
  for (const kind of ['log', 'warn', 'error']) {
    const real = console[kind].bind(console);
    console[kind] = (...args) => { real(...args); add((kind === 'log' ? '' : kind.toUpperCase() + ' ') + args.join(' ')); };
  }
  for (const name of ['instantiate', 'instantiateStreaming']) {      // to know how much memory the game uses
    const real = WebAssembly[name];
    WebAssembly[name] = async (...args) => {
      const made = await real.apply(WebAssembly, args);
      memory = Object.values((made.instance || made).exports).find((e) => e instanceof WebAssembly.Memory) || memory;
      return made;
    };
  }
  const show = (title, log) => {
    if (shown) return;
    shown = true;
    const text = [title, log.when, log.agent, log.screen, ...log.lines].join('\n');
    const box = document.createElement('div');
    box.style.cssText = 'position:fixed;inset:8% 6%;z-index:9999;background:#111a23;color:#e8edd2;border:2px solid #688283;border-radius:12px;padding:14px;font:15px system-ui;display:flex;flex-direction:column;gap:10px';
    const head = document.createElement('b'); head.textContent = title;
    const area = document.createElement('textarea'); area.value = text; area.readOnly = true;
    area.style.cssText = 'flex:1;min-height:0;background:#0a0f16;color:#90a89d;font:11px monospace;border:0;-webkit-user-select:text;user-select:text';
    const row = document.createElement('div'); row.style.cssText = 'display:flex;gap:10px';
    const button = (label, action) => { const b = document.createElement('button'); b.textContent = label; b.style.cssText = 'flex:1;padding:12px;font:600 16px system-ui;border:0;border-radius:8px;background:#4a626a;color:#fff'; b.onclick = action; row.append(b); return b; };
    const copy = button('Copiar log', async () => {
      area.focus(); area.setSelectionRange(0, text.length);
      let done = false;
      try { done = document.execCommand('copy'); } catch { /* try the other way */ }
      if (!done) try { await navigator.clipboard.writeText(text); done = true; } catch { /* he can copy by hand */ }
      copy.textContent = done ? 'Copiado!' : 'Selecione o texto e copie';
    });
    button('Fechar', () => { box.remove(); shown = false; });
    for (const kind of ['touchstart', 'touchmove', 'touchend', 'mousedown', 'mouseup', 'keydown', 'pointerdown']) box.addEventListener(kind, (e) => e.stopPropagation());
    box.append(head, area, row); document.body.append(box);
  };
  addEventListener('error', (e) => { add(`CRASH ${e.message} ${e.error && e.error.stack || ''}`); show('O jogo parou com um erro', now); });
  addEventListener('unhandledrejection', (e) => { add(`CRASH ${e.reason && (e.reason.stack || e.reason)}`); show('O jogo parou com um erro', now); });
  document.addEventListener('webglcontextlost', () => { add('CRASH the graphics context was lost'); show('O jogo perdeu o acesso à tela', now); }, true);
  addEventListener('pagehide', () => { now.closed = true; add('page closed'); });
  addEventListener('pageshow', () => { now.closed = false; });
  document.addEventListener('visibilitychange', () => { now.closed = document.hidden; add(document.hidden ? 'hidden' : 'visible'); });
  const tick = () => { frames++; requestAnimationFrame(tick); };
  requestAnimationFrame(tick);
  setInterval(() => {
    const t = performance.now();
    add(`fps ${(frames * 1000 / (t - last)).toFixed(0)} memory ${memory ? (memory.buffer.byteLength / 1048576).toFixed(0) : '?'} MB`);
    frames = 0; last = t;
  }, 2000);
  addEventListener('load', () => {                                   // for when it freezes without an error
    const b = document.createElement('button'); b.textContent = 'log';
    b.style.cssText = 'position:fixed;left:50%;bottom:4px;transform:translateX(-50%);z-index:9998;padding:6px 14px;font:12px system-ui;border:0;border-radius:8px;background:#26374399;color:#90a89d';
    b.onclick = () => show('Log do jogo', now);
    document.body.append(b);
  });
  addEventListener('load', () => { if (before && !before.closed && before.lines.length > 20) show('O jogo fechou sozinho da última vez', before); });
})();
