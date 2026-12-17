// Tests for the web reader's logic. Run with: cd web && node --test
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { catalog } from '../js/catalog.js';
import {
  readFragment, results, checklist, checkInfo, verdictOf, createStore, progress, STORAGE_KEY,
} from '../js/core.js';

const cases = JSON.parse(readFileSync(new URL('./cases.json', import.meta.url), 'utf8'));
const fragmentOf = (link) => link.slice(link.indexOf('#'));

// Every case below was made by the Swift code, so these prove the web page reads what the Mac writes and shows
// it the way the iPhone app does.
for (const c of cases.reports) {
  test(`reads the Mac's link: ${c.name}`, async () => {
    assert.deepEqual(await readFragment(fragmentOf(c.link)), { kind: 'report', summary: c.summary });
  });

  test(`sorts results like the iPhone app: ${c.name}`, () => {
    assert.deepEqual(results(c.summary).map(({ id, status }) => ({ id, status })), c.results);
  });

  test(`builds the iPhone app's checklist: ${c.name}`, () => {
    assert.deepEqual(checklist(c.summary), c.checklist);
  });
}

test('reads the fragment with or without the #', async () => {
  const fragment = fragmentOf(cases.reports[0].link);
  assert.deepEqual(await readFragment(fragment.slice(1)), await readFragment(fragment));
});

test('a code from a newer Mac app is recognized as such', async () => {
  assert.deepEqual(await readFragment(fragmentOf(cases.newerFormatLink)), { kind: 'newerFormat' });
});

test('refuses a small link that unpacks to too much data', async () => {
  assert.deepEqual(await readFragment(fragmentOf(cases.tooLargeLink)), { kind: 'notAReport' });
});

test('damaged or foreign fragments are not reports', async () => {
  const good = fragmentOf(cases.reports[0].link);
  for (const fragment of [
    good.slice(0, -12), '', '#', '#r=', '#r=A', '#r=!!!!', '#r=SGVsbG8gd29ybGQ', good.replace('#r=', '#x='),
    `#r=${'A'.repeat(5000)}`, undefined, null,
  ]) {
    assert.deepEqual(await readFragment(fragment), { kind: 'notAReport' }, String(fragment));
  }
});

test('unknown checks show their id and a general explanation', () => {
  const info = checkInfo('future.check');
  assert.equal(info.title, 'future.check');
  assert.equal(info.about, catalog.unknownCheck.about);
  assert.equal(checkInfo('ownership.mdm').title, 'Company management (MDM)');
});

test('verdict wording comes from the shared catalog', () => {
  assert.deepEqual(verdictOf({ r: 'redFlags' }), catalog.verdicts.redFlags);
  assert.equal(verdictOf({ r: 'somethingNew' }), null);
  assert.equal(verdictOf({ r: 'constructor' }), null);
});

// Saving on the phone

function memoryStorage(initial = {}) {
  const map = new Map(Object.entries(initial));
  return {
    map,
    getItem: (key) => (map.has(key) ? map.get(key) : null),
    setItem: (key, value) => { map.set(key, String(value)); },
    removeItem: (key) => { map.delete(key); },
  };
}

function makeStore(storage = memoryStorage()) {
  let tick = 0;
  let id = 0;
  return createStore(storage, {
    now: () => new Date(Date.UTC(2027, 0, 1, 0, 0, tick++)),
    newID: () => `mac-${++id}`,
  });
}

const [first, second] = cases.reports.map((c) => c.summary);

test('keeps Macs newest first and does not save the same scan twice', () => {
  const store = makeStore();
  const a = store.add(first);
  const b = store.add(second);
  const reordered = { ...first, c: Object.fromEntries(Object.entries(first.c).reverse()) };
  assert.equal(store.add(reordered), a);
  assert.deepEqual(store.all().map((mac) => mac.id), [b, a]);
  assert.equal(store.get(a).savedAt, '2027-01-01T00:00:00.000Z');
});

test('ticks off checks, keeps notes and survives a reload', () => {
  const storage = memoryStorage();
  const store = makeStore(storage);
  const id = store.add(first);
  store.toggle(id, 'keyboard');
  store.toggle(id, 'display');
  store.toggle(id, 'display');
  store.setNote(id, 'Asking 900, seller Anna');
  const reloaded = makeStore(storage);
  assert.deepEqual(reloaded.get(id).done, ['keyboard']);
  assert.equal(reloaded.get(id).note, 'Asking 900, seller Anna');
  assert.deepEqual(progress(reloaded.get(id)), { done: 1, total: catalog.checklist.length });
});

test('removes one Mac, or all of them', () => {
  const store = makeStore();
  const a = store.add(first);
  store.add(second);
  store.remove(a);
  assert.equal(store.get(a), undefined);
  assert.equal(store.all().length, 1);
  store.removeAll();
  assert.deepEqual(store.all(), []);
});

test('keeps an unreadable list aside instead of losing it', () => {
  const storage = memoryStorage({ [STORAGE_KEY]: '{broken' });
  const store = makeStore(storage);
  assert.deepEqual(store.all(), []);
  assert.equal(storage.map.get(`${STORAGE_KEY}.unreadable`), '{broken');
});

test('skips damaged entries in a readable list', () => {
  const good = { id: 'x', summary: first, savedAt: '2027-01-01T00:00:00.000Z', done: [], note: '' };
  const storage = memoryStorage({ [STORAGE_KEY]: JSON.stringify([good, { id: 'y' }, 42, null]) });
  assert.deepEqual(makeStore(storage).all().map((mac) => mac.id), ['x']);
});

test('the page never builds HTML from text, so a crafted QR code cannot inject anything', () => {
  const app = readFileSync(new URL('../js/app.js', import.meta.url), 'utf8');
  for (const risky of [/innerHTML/, /outerHTML/, /insertAdjacentHTML/, /document\.write/, /\beval\(/, /new Function/]) {
    assert.doesNotMatch(app, risky);
  }
});
