// Drives the running app through WebView2's DevTools port (test only): node drive.mjs <step> [argument]
import assert from 'node:assert/strict';
const [step, argument] = process.argv.slice(2);
const sleep = ms => new Promise(done => setTimeout(done, ms));

async function connect(pathPart) {
  for (let i = 0; i < 60; i++) {
    try {
      const pages = await (await fetch('http://127.0.0.1:9222/json')).json();
      for (const page of pages.filter(p => p.type === 'page')) {
        const isQuick = page.url.includes('/quick-view'), isPrint = page.url.includes('/print-view');
        if (pathPart === 'main' ? !isQuick && !isPrint : isQuick) return await open(page);
      }
    } catch {}
    await sleep(500);
  }
  throw new Error(`no ${pathPart} window`);
}

async function open(page) {
  const socket = new WebSocket(page.webSocketDebuggerUrl);
  await new Promise((done, fail) => { socket.onopen = done; socket.onerror = fail; });
  let id = 0; const waiting = new Map();
  socket.onmessage = ({ data }) => { const m = JSON.parse(data); waiting.get(m.id)?.(m); };
  const send = (method, params = {}) => new Promise(done => {
    waiting.set(++id, done); socket.send(JSON.stringify({ id, method, params }));
  });
  const run = async (expression) => {
    const { result, error } = await send('Runtime.evaluate', { expression: `(async () => { ${expression} })()`, awaitPromise: true, returnByValue: true });
    if (error || result.exceptionDetails) throw new Error(JSON.stringify(error ?? result.exceptionDetails));
    return result.result.value;
  };
  return { send, run, close: () => socket.close() };
}

async function until(page, expression, what) {
  for (let i = 0; i < 80; i++) {
    if (await page.run(`return Boolean(${expression})`).catch(() => false)) return;
    await sleep(250);
  }
  throw new Error(`timed out: ${what}; page shows: ${(await page.run('return document.body.innerText')).slice(0, 600)}`);
}

const APP = `document.querySelector('#app').__vue_app__.config.globalProperties`;
const main = await connect('main');
await until(main, `document.querySelector('[data-e2e-root="nav-sidebar"]')`, 'main window ready');

if (step === 'about') {
  await main.run(`await ${APP}.$router.push('/settings'); ${APP}.$pinia._s.get('settings').setCurrentTab('about')`);
  await until(main, `document.body.innerText.includes('updates are off')`, 'the updates-are-off line');
  const text = await main.run('return document.body.innerText');
  assert.ok(!/check for updates|check now/i.test(text), 'a check button is still there');
} else if (step === 'dirs') {
  console.log(JSON.stringify(await main.run(`return await window.__TAURI_INTERNALS__.invoke('get_app_dirs')`)));
} else if (step === 'quickview') {
  const row = `[...document.querySelectorAll('[data-entry-path]')].find(e => e.dataset.entryPath.endsWith(${JSON.stringify(argument)}))`;
  await until(main, row, `the file ${argument} in the list`);
  for (const type of ['keyDown', 'keyUp']) { // closes upstream's "What's new" window, if it is open
    await main.send('Input.dispatchKeyEvent', { type, key: 'Escape', code: 'Escape', windowsVirtualKeyCode: 27 });
  }
  await sleep(1500);
  const { x, y } = await main.run(`const r = ${row}.getBoundingClientRect(); return { x: r.x + 60, y: r.y + r.height / 2 }`);
  for (const type of ['mouseMoved', 'mousePressed', 'mouseReleased']) {
    await main.send('Input.dispatchMouseEvent', { type, x, y, button: type === 'mouseMoved' ? 'none' : 'left', clickCount: type === 'mouseMoved' ? 0 : 1 });
  }
  await sleep(700);
  for (const type of ['keyDown', 'keyUp']) {
    await main.send('Input.dispatchKeyEvent', { type, key: ' ', code: 'Space', windowsVirtualKeyCode: 32, ...(type === 'keyDown' ? { text: ' ' } : {}) });
  }
  const quick = await connect('quick');
  await until(quick, `[document.body.innerText, ...[...document.querySelectorAll('textarea')].map(t => t.value)].join().includes('okabe quick view text')`, 'the file text in Quick View');
  quick.close();
} else if (step === 'terminal') {
  const result = await main.run(`return await window.__TAURI_INTERNALS__.invoke('open_terminal', { directoryPath: ${JSON.stringify(argument)}, terminalId: 'cmd', asAdmin: false })`);
  console.log(JSON.stringify(result));
} else if (step === 'extensions-before') {
  assert.equal(await main.run(`return ${APP}.$pinia._s.get('extensions').registry`), null, 'the extension list was fetched without opening the page');
} else if (step === 'extensions') {
  await main.run(`await ${APP}.$router.push('/extensions')`);
  await until(main, `${APP}.$pinia._s.get('extensions').registry`, 'the extension list');
  console.log('extensions listed:', await main.run(`return ${APP}.$pinia._s.get('extensions').registry.extensions.length`));
} else throw new Error(`unknown step ${step}`);
main.close();
console.log(`ok: ${step}`);
