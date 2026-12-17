// VeriMac web reader: the screens. Logic lives in core.js.
// Text from a QR code is only ever inserted as text (createElement, append), so a crafted code can't add
// anything to the page.
import { catalog } from './catalog.js';
import { checklist, createStore, progress, readFragment, results, verdictOf } from './core.js';

const main = document.getElementById('main');
const SYMBOLS = { p: '✕', a: '!', u: '?', g: '✓' };
const HEADINGS = Object.fromEntries(catalog.statuses.map((status) => [status.code, status.heading]));

// Saving: some browsers (private modes, blocked storage) refuse. Then results are shown but not kept.
let canSave = true;
const store = createStore(openStorage());

function openStorage() {
  try {
    const storage = window.localStorage;
    const probe = 'verimac.probe';
    storage.setItem(probe, '1');
    storage.removeItem(probe);
    return storage;
  } catch {
    canSave = false;
    const memory = new Map();
    return {
      getItem: (key) => (memory.has(key) ? memory.get(key) : null),
      setItem: (key, value) => { memory.set(key, String(value)); },
      removeItem: (key) => { memory.delete(key); },
    };
  }
}

// Building the page

function h(tag, props = {}, ...children) {
  const node = document.createElement(tag);
  for (const [key, value] of Object.entries(props)) {
    if (value === undefined || value === null || value === false) continue;
    if (key.startsWith('on')) node.addEventListener(key.slice(2).toLowerCase(), value);
    else if (key === 'class') node.className = value;
    else node.setAttribute(key, value === true ? '' : String(value));
  }
  for (const child of children.flat(Infinity)) {
    if (child !== null && child !== undefined && child !== false) node.append(child);
  }
  return node;
}

function show(title, ...content) {
  document.title = title ? `${title} · VeriMac` : 'VeriMac';
  main.replaceChildren(...content.flat(Infinity).filter((part) => part !== null && part !== undefined && part !== false));
  window.scrollTo(0, 0);
  main.focus({ preventScroll: true });
}

const badge = (status) => h('span', { class: `badge s-${status}`, 'aria-hidden': 'true' }, SYMBOLS[status]);

function formatDate(text) {
  const date = new Date(text);
  if (Number.isNaN(date.getTime())) return text;
  return new Intl.DateTimeFormat(undefined, { dateStyle: 'medium', timeStyle: 'short' }).format(date);
}

const isInstalled = () => window.matchMedia('(display-mode: standalone)').matches || navigator.standalone === true;

function portsText(count) {
  if (count === null) return 'Not tested';
  return count === 0 ? 'None found' : `${count} working`;
}

// Screens

function showHome() {
  const macs = store.all();
  if (macs.length === 0) {
    show('', h('section', { class: 'intro' },
      h('h1', {}, 'Check a used Mac before you pay'),
      h('p', {}, 'VeriMac shows whether a second-hand Mac is locked to someone else, managed by a company, '
        + 'remotely controlled or not genuine.'),
      h('ol', { class: 'steps' },
        h('li', {}, 'In the browser of the Mac you\'re looking at, open ',
          h('b', {}, 'github.com/erkipranno-pixel/VeriMac'), ' and follow "Install with Terminal".'),
        h('li', {}, 'In VeriMac, click ', h('b', {}, 'Run check'), ', then ', h('b', {}, 'QR code'), '.'),
        h('li', {}, 'Point your phone\'s camera at the code and tap the link that appears.')),
      h('p', { class: 'muted' }, 'The result opens here and is kept on this phone. It\'s never sent anywhere.')),
    storageWarning());
    return;
  }
  show('',
    h('h1', {}, 'Macs you\'ve checked'),
    h('ul', { class: 'mac-list' }, macs.map((mac) => {
      const verdict = verdictOf(mac.summary);
      const status = verdict?.status ?? 'u';
      const { done, total } = progress(mac);
      return h('li', {}, h('a', { class: 'card mac-row', href: `#mac=${encodeURIComponent(mac.id)}` },
        badge(status),
        h('span', { class: 'mac-row-text' },
          h('span', { class: 'mac-row-title' }, mac.summary.m ?? 'Mac'),
          h('span', { class: 'muted' }, `${formatDate(mac.summary.d)} · ${done} of ${total} checked by hand`)),
        h('span', { class: 'chevron', 'aria-hidden': 'true' }, '›')));
    })),
    installTip(),
    storageWarning(),
    h('p', { class: 'center' }, h('button', {
      class: 'link danger',
      onClick: () => {
        if (window.confirm('Delete every Mac from this phone?')) {
          store.removeAll();
          showHome();
        }
      },
    }, 'Delete all')));
}

function installTip() {
  if (isInstalled() || !canSave) return null;
  return h('p', { class: 'tip' }, 'Tip: add VeriMac to your Home Screen to keep this list. Browsers may clear '
    + 'websites\' data that isn\'t used for a while. In Safari, tap Share, then Add to Home Screen.');
}

function storageWarning() {
  return canSave ? null : h('p', { class: 'notice' },
    'This browser doesn\'t let VeriMac save, so results aren\'t kept after you close the page.');
}

function showMac(mac, { saved = true } = {}) {
  const { summary } = mac;
  const verdict = verdictOf(summary);
  const status = verdict?.status ?? 'u';
  const items = checklist(summary);
  const progressText = h('span', { class: 'muted' });
  const updateProgress = () => {
    const current = saved ? store.get(mac.id) ?? mac : mac;
    const { done, total } = progress(current);
    progressText.textContent = `${done} of ${total} done`;
  };
  updateProgress();

  let noteTimer;
  const groups = catalog.statuses
    .map(({ code }) => [code, results(summary).filter((result) => result.status === code)])
    .filter(([, list]) => list.length > 0);

  show(summary.m ?? 'Mac',
    h('a', { class: 'back', href: '#' }, '‹ All Macs'),
    h('section', { class: `verdict v-${status}` },
      badge(status),
      h('p', {}, verdict?.headline ?? 'This result comes from a newer VeriMac. See each check below.')),
    h('dl', { class: 'card facts' },
      h('dt', {}, 'Model'), h('dd', {}, summary.m ?? 'Unknown'),
      h('dt', {}, 'macOS'), h('dd', {}, summary.os ?? 'Unknown'),
      h('dt', {}, 'Serial number'), h('dd', { class: 'mono' }, summary.sn ?? 'Not shown'),
      h('dt', {}, 'Checked'), h('dd', {}, formatDate(summary.d)),
      h('dt', {}, 'USB ports'), h('dd', {}, portsText(summary.p))),
    h('p', { class: 'muted small' }, 'Only trust a result you scanned yourself from this Mac\'s screen.'),
    saved ? null : storageWarning(),

    h('section', {},
      h('div', { class: 'section-head' }, h('h2', {}, 'Your checks'), progressText),
      h('p', { class: 'muted small' }, 'Things software can\'t check. Tick them off as you go.'),
      h('ul', { class: 'card checklist' }, items.map((item) => h('li', {},
        h('label', {},
          h('input', {
            type: 'checkbox',
            checked: mac.done.includes(item.id),
            onChange: () => {
              if (saved) store.toggle(mac.id, item.id);
              else mac.done = mac.done.includes(item.id) ? mac.done.filter((id) => id !== item.id) : [...mac.done, item.id];
              updateProgress();
            },
          }),
          h('span', {},
            h('span', { class: 'item-title' }, item.title),
            h('span', { class: 'muted small' }, item.detail))),
        item.id === 'coverage'
          ? h('a', { class: 'item-link', href: catalog.checkCoverageURL, target: '_blank', rel: 'noopener noreferrer' },
            'Open Apple\'s coverage page')
          : null)))),

    h('section', {},
      h('h2', {}, h('label', { for: 'note' }, 'Notes')),
      h('textarea', {
        id: 'note',
        class: 'card',
        rows: '3',
        placeholder: 'Price, seller, anything else',
        onInput: (event) => {
          if (!saved) return;
          clearTimeout(noteTimer);
          const text = event.target.value;
          noteTimer = setTimeout(() => store.setNote(mac.id, text), 300);
        },
      }, mac.note)),

    h('section', {},
      h('h2', {}, 'What the Mac found'),
      groups.map(([code, list]) => h('div', { class: 'group' },
        h('h3', {}, badge(code), ' ', HEADINGS[code]),
        h('ul', { class: 'card results' }, list.map((result) => h('li', {},
          h('span', { class: 'item-title' }, result.title),
          h('span', { class: 'muted small' }, result.about),
          code === 'g' ? null : h('span', { class: 'action' }, result.action))))))),

    saved ? h('p', { class: 'center' }, h('button', {
      class: 'link danger',
      onClick: () => {
        if (window.confirm('Delete this Mac from this phone?')) {
          store.remove(mac.id);
          window.location.hash = '';
        }
      },
    }, 'Delete this Mac')) : null);
}

function showMessage(title, text) {
  show(title,
    h('section', { class: 'card message' }, h('h1', {}, title), h('p', {}, text)),
    h('p', {}, h('a', { class: 'button', href: '#' }, 'Show my checked Macs')));
}

// Routing: "#r=…" is a new result from a QR code, "#mac=<id>" a saved Mac, anything else the list.

async function route() {
  const { hash } = window.location;
  if (hash.startsWith('#r=')) {
    await openLink(hash);
  } else if (hash.startsWith('#mac=')) {
    const mac = store.get(decodeURIComponent(hash.slice('#mac='.length)));
    if (mac) showMac(mac);
    else showHome();
  } else {
    showHome();
  }
}

async function openLink(hash) {
  const reading = await readFragment(hash);
  // The link's data is never kept in the browser's history: it's replaced by the saved entry's id.
  const clean = window.location.pathname + window.location.search;
  if (reading.kind !== 'report') {
    window.history.replaceState(null, '', clean);
    if (reading.kind === 'newerFormat') {
      showMessage('Update needed', 'This code comes from a newer version of VeriMac. Reload this page to update it, '
        + 'then scan the code again.');
    } else {
      showMessage('That link isn\'t complete', 'It doesn\'t contain a whole VeriMac result. On the Mac, click QR '
        + 'code and scan it again.');
    }
    return;
  }
  let id;
  try {
    id = store.add(reading.summary);
  } catch {
    id = null;
  }
  if (id === null) {
    window.history.replaceState(null, '', clean);
    showMac({ id: null, summary: reading.summary, done: [], note: '' }, { saved: false });
    return;
  }
  window.history.replaceState(null, '', `#mac=${encodeURIComponent(id)}`);
  showMac(store.get(id));
}

window.addEventListener('hashchange', route);
route();

if ('serviceWorker' in navigator) {
  navigator.serviceWorker.register('sw.js').catch(() => {});
}
