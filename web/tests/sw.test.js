// The offline copy (sw.js), run with stand-ins for the browser's cache and network.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import vm from 'node:vm';

const source = readFileSync(new URL('../sw.js', import.meta.url), 'utf8');
const base = 'https://reader.example/VeriMac/';

/** Starts sw.js; `request(url)` sends it a page request and returns the response and every cached address. */
function start({ online = true, oldCaches = [] } = {}) {
  const listeners = {};
  const stores = new Map(oldCaches.map((name) => [name, new Map()]));
  const address = (key) => new URL(typeof key === 'string' ? key : key.url, base).href;
  const plain = (url) => url.split(/[?#]/)[0];
  const open = async (name) => {
    if (!stores.has(name)) stores.set(name, new Map());
    const store = stores.get(name);
    return {
      addAll: async (files) => files.forEach((file) => store.set(address(file), { ok: true, from: 'cache' })),
      put: async (key, response) => { store.set(address(key), response); },
    };
  };
  const caches = {
    open,
    keys: async () => [...stores.keys()],
    delete: async (name) => stores.delete(name),
    match: async (key) => [...stores.values()].flatMap((store) => [...store])
      .find(([url]) => plain(url) === plain(address(key)))?.[1],
  };
  const network = { ok: true, from: 'network', clone() { return { ...this }; } };
  vm.runInNewContext(source, {
    caches, URL, Promise, Response: { error: () => ({ ok: false, from: 'error' }) },
    fetch: async () => { if (!online) throw new TypeError('offline'); return network; },
    self: {
      location: new URL(`${base}sw.js`), skipWaiting: async () => {}, clients: { claim: async () => {} },
      addEventListener: (type, listener) => { listeners[type] = listener; },
    },
  });
  const dispatch = async (type, event = {}) => {
    const pending = [];
    listeners[type]({ ...event, waitUntil: (p) => pending.push(p), respondWith: (p) => pending.push(p) });
    const [result] = await Promise.all(pending);
    await new Promise((resolve) => { setTimeout(resolve, 0); });
    return result;
  };
  return {
    stores,
    install: async () => { await dispatch('install'); await dispatch('activate'); },
    request: (url, mode = 'navigate') => dispatch('fetch', { request: { url, mode, method: 'GET' } }),
    addresses: () => [...stores.values()].flatMap((store) => [...store.keys()]),
  };
}

test('a scanned result never reaches the offline copy', async () => {
  const worker = start();
  await worker.install();
  const before = worker.addresses().length;
  assert.equal((await worker.request(`${base}#r=c2VjcmV0`)).from, 'network');
  await worker.request(`${base}?from=camera#r=c2VjcmV0`);
  assert.deepEqual(worker.addresses().filter((url) => /[?#]/.test(url)), []);
  assert.equal(worker.addresses().length, before);
});

test('opens from the offline copy without a connection, also from a QR link', async () => {
  const worker = start({ online: false });
  await worker.install();
  assert.equal((await worker.request(`${base}#r=c2VjcmV0`)).from, 'cache');
  assert.equal((await worker.request(`${base}js/app.js`, 'no-cors')).from, 'cache');
});

test('an update removes the copies kept by earlier versions', async () => {
  const worker = start({ oldCaches: ['verimac-v1', 'verimac-v0'] });
  await worker.install();
  assert.equal(worker.stores.size, 1);
  assert.ok(!worker.stores.has('verimac-v1'));
});
