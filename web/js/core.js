// VeriMac web reader: reading a Mac's result from the QR code link, and keeping checked Macs on this phone.
// Nothing here uses the network. The result arrives after "#" in the link, which browsers never send to a
// server, and the saved list stays in this browser's storage. app.js only shows what these functions return.
import { catalog } from './catalog.js';

export const STORAGE_KEY = 'verimac.macs.v1';
const LINK_KEY = 'r=';
// The same limits as the Swift code: a real link is a few hundred characters and unpacks to under 1 KB.
const MAX_FRAGMENT_LENGTH = 4096;
const MAX_UNPACKED_SIZE = 64 * 1024;

const STATUS_CODES = catalog.statuses.map((status) => status.code);
const CHECKS = new Map(catalog.checks.map((check) => [check.id, check]));
const CHECK_ORDER = new Map(catalog.checks.map((check, index) => [check.id, index]));

const notAReport = () => ({ kind: 'notAReport' });
const isPlainObject = (value) => typeof value === 'object' && value !== null && !Array.isArray(value);

// Reading a link

/** Reads the part of the link after "#": `r=` + base64url(raw DEFLATE(JSON)). */
export async function readFragment(fragment) {
  if (typeof fragment !== 'string') return notAReport();
  const text = fragment.startsWith('#') ? fragment.slice(1) : fragment;
  if (text.length > MAX_FRAGMENT_LENGTH || !text.startsWith(LINK_KEY)) return notAReport();
  const packed = fromBase64URL(text.slice(LINK_KEY.length));
  const json = packed && (await unpack(packed));
  return json ? readJSON(json) : notAReport();
}

function fromBase64URL(text) {
  if (!/^[A-Za-z0-9_-]+$/.test(text) || text.length % 4 === 1) return null;
  const base64 = text.replaceAll('-', '+').replaceAll('_', '/').padEnd(Math.ceil(text.length / 4) * 4, '=');
  try {
    return Uint8Array.from(atob(base64), (char) => char.charCodeAt(0));
  } catch {
    return null;
  }
}

/** Unpacks raw DEFLATE, giving up past MAX_UNPACKED_SIZE so a tiny crafted link can't unpack to gigabytes. */
async function unpack(bytes) {
  if (typeof DecompressionStream !== 'function') return null;
  try {
    const reader = new Blob([bytes]).stream().pipeThrough(new DecompressionStream('deflate-raw')).getReader();
    const chunks = [];
    let size = 0;
    for (;;) {
      const { done, value } = await reader.read();
      if (done) break;
      size += value.length;
      if (size > MAX_UNPACKED_SIZE) {
        await reader.cancel();
        return null;
      }
      chunks.push(value);
    }
    const output = new Uint8Array(size);
    let offset = 0;
    for (const chunk of chunks) {
      output.set(chunk, offset);
      offset += chunk.length;
    }
    return output.length > 0 ? output : null;
  } catch {
    return null;
  }
}

function readJSON(bytes) {
  let value;
  try {
    value = JSON.parse(new TextDecoder('utf-8', { fatal: true }).decode(bytes));
  } catch {
    return notAReport();
  }
  if (!isPlainObject(value) || !Number.isSafeInteger(value.v)) return notAReport();
  if (value.v > catalog.formatVersion) return { kind: 'newerFormat' };
  const summary = value.v === catalog.formatVersion ? normalize(value) : null;
  return summary ? { kind: 'report', summary } : notAReport();
}

/** The summary with every field checked for its type, as the Swift decoder does. Missing fields become null. */
function normalize(value) {
  const INVALID = Symbol('invalid');
  const optionalString = (x) => (x === undefined || x === null ? null : typeof x === 'string' ? x : INVALID);
  const summary = {
    v: value.v,
    m: optionalString(value.m),
    os: optionalString(value.os),
    d: typeof value.d === 'string' ? value.d : INVALID,
    sn: optionalString(value.sn),
    r: typeof value.r === 'string' ? value.r : INVALID,
    c: isPlainObject(value.c) && Object.values(value.c).every((code) => typeof code === 'string')
      ? Object.fromEntries(Object.entries(value.c))
      : INVALID,
    p: value.p === undefined || value.p === null ? null : Number.isSafeInteger(value.p) ? value.p : INVALID,
  };
  return Object.values(summary).includes(INVALID) ? null : summary;
}

// What the result means

/** The title and explanation of a check, or a general one for a check this page doesn't know yet. */
export function checkInfo(id) {
  return CHECKS.get(id) ?? { id, title: id, about: catalog.unknownCheck.about, action: catalog.unknownCheck.action };
}

/** An unknown status code is never shown as Good. */
export const statusOf = (code) => (STATUS_CODES.includes(code) ? code : 'u');

/** Every check, worst first, then in the order the Mac runs them, then unknown ones by id. */
export function results(summary) {
  const severity = (status) => STATUS_CODES.indexOf(status);
  const order = (id) => CHECK_ORDER.get(id) ?? Infinity;
  return Object.entries(summary.c)
    .map(([id, code]) => ({ ...checkInfo(id), id, status: statusOf(code) }))
    .sort((a, b) => severity(a.status) - severity(b.status)
      || (order(a.id) === order(b.id) ? 0 : order(a.id) - order(b.id))
      || (a.id < b.id ? -1 : a.id > b.id ? 1 : 0));
}

/** The headline and look of the verdict, or null for a verdict this page doesn't know. */
export function verdictOf(summary) {
  return Object.hasOwn(catalog.verdicts, summary.r) ? catalog.verdicts[summary.r] : null;
}

/** The checks only a person can do, with the serial and port count filled in. */
export function checklist(summary) {
  const wording = catalog.checklistWording;
  const fill = (text, key, value) => text.split(`{${key}}`).join(value);
  const ports = summary.p === null ? wording.portsNotTested
    : summary.p === 0 ? wording.portsNone
      : summary.p === 1 ? wording.portsOne
        : fill(wording.portsSome, 'count', String(summary.p));
  return catalog.checklist.map((item) => {
    if (item.id === 'serial') {
      return { ...item, detail: summary.sn === null ? wording.serialUnknown : fill(wording.serialKnown, 'serial', summary.sn) };
    }
    return item.id === 'ports' ? { ...item, detail: ports } : { ...item };
  });
}

export function progress(mac) {
  const ids = checklist(mac.summary).map((item) => item.id);
  return { done: ids.filter((id) => mac.done.includes(id)).length, total: ids.length };
}

// Saving on this phone

/** A random id. crypto.randomUUID only exists on https pages; getRandomValues works everywhere. */
function randomID() {
  if (typeof crypto.randomUUID === 'function') return crypto.randomUUID();
  return Array.from(crypto.getRandomValues(new Uint8Array(16)), (byte) => byte.toString(16).padStart(2, '0')).join('');
}

/** Same content, same text, whatever the order of keys. */
function canonical(value) {
  if (Array.isArray(value)) return `[${value.map(canonical).join(',')}]`;
  if (isPlainObject(value)) {
    return `{${Object.keys(value).sort().map((key) => `${JSON.stringify(key)}:${canonical(value[key])}`).join(',')}}`;
  }
  return JSON.stringify(value);
}

function readEntry(entry) {
  if (!isPlainObject(entry) || !isPlainObject(entry.summary)) return null;
  const summary = entry.summary.v === catalog.formatVersion ? normalize(entry.summary) : null;
  const valid = summary && typeof entry.id === 'string' && typeof entry.savedAt === 'string'
    && Array.isArray(entry.done) && entry.done.every((id) => typeof id === 'string') && typeof entry.note === 'string';
  return valid ? { id: entry.id, summary, savedAt: entry.savedAt, done: [...entry.done], note: entry.note } : null;
}

/**
 * The Macs scanned on this phone, newest first, in `storage` (the browser's localStorage).
 * A list that can't be read is kept aside under `<key>.unreadable` rather than overwritten.
 */
export function createStore(storage, { now = () => new Date(), newID = randomID } = {}) {
  function load() {
    const raw = storage.getItem(STORAGE_KEY);
    if (raw === null) return [];
    let list;
    try {
      list = JSON.parse(raw);
    } catch {
      list = undefined;
    }
    if (!Array.isArray(list)) {
      storage.setItem(`${STORAGE_KEY}.unreadable`, raw);
      storage.removeItem(STORAGE_KEY);
      return [];
    }
    return list.map(readEntry).filter(Boolean);
  }

  const save = (list) => storage.setItem(STORAGE_KEY, JSON.stringify(list));

  function update(id, change) {
    const list = load();
    const mac = list.find((entry) => entry.id === id);
    if (!mac) return;
    change(mac);
    save(list);
  }

  return {
    all: () => load(),
    get: (id) => load().find((mac) => mac.id === id),
    /** Scanning the same code twice opens the earlier entry instead of adding a copy. */
    add(summary) {
      const list = load();
      const key = canonical(summary);
      const existing = list.find((mac) => canonical(mac.summary) === key);
      if (existing) return existing.id;
      const mac = { id: newID(), summary, savedAt: now().toISOString(), done: [], note: '' };
      save([mac, ...list]);
      return mac.id;
    },
    toggle(id, checkID) {
      update(id, (mac) => {
        mac.done = mac.done.includes(checkID) ? mac.done.filter((done) => done !== checkID) : [...mac.done, checkID];
      });
    },
    setNote(id, note) {
      update(id, (mac) => { mac.note = String(note); });
    },
    remove(id) {
      save(load().filter((mac) => mac.id !== id));
    },
    removeAll() {
      storage.removeItem(STORAGE_KEY);
    },
  };
}
