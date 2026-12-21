// Supabase ilə hesab və sinxronizasiya. Kitabxana istifadə olunmur: Supabase-in REST (PostgREST) və Auth (GoTrue)
// endpoint-lərinə birbaşa fetch ilə müraciət edilir. Bu, tətbiqi asılılıqsız və oflayn keşləməyə uyğun saxlayır.
//
// Qaydalar:
//  - Hər yerli dəyişiklik "_dirty" işarəsi alır və növbəti sinxronizasiyada buluda göndərilir (upsert).
//  - Serverdəki trigger köhnə updated_at ilə gələn yazını rədd edir ("son yazan qalib gəlir").
//  - Buluddan yalnız son çəkilişdən sonra dəyişən sətirlər çəkilir (synced_at kursoru).

import { CONFIG } from './config.js';
import * as S from './store.js';
import * as db from './db.js';

export const enabled = !!(CONFIG.SUPABASE_URL && CONFIG.SUPABASE_ANON_KEY);
const BASE = (CONFIG.SUPABASE_URL || '').replace(/\/+$/, '');
const SESSION_KEY = 'gunum.session';

const COLUMNS = {
  habits: ['id', 'title', 'weekdays', 'remind_time', 'start_date', 'archived_at', 'created_at', 'updated_at', 'deleted_at'],
  tasks: ['id', 'title', 'due_date', 'due_time', 'priority', 'remind', 'done_at', 'carry_count', 'origin_date', 'created_at', 'updated_at', 'deleted_at'],
  habit_logs: ['id', 'habit_id', 'day', 'done', 'updated_at', 'deleted_at'],
};
const ORDER = ['habits', 'tasks', 'habit_logs']; // vərdişlər qeydlərdən əvvəl göndərilməlidir (foreign key)

// ---------- sessiya ----------
let session = readSession();

function readSession() {
  try { return JSON.parse(localStorage.getItem(SESSION_KEY)); } catch { return null; }
}
function writeSession(s) {
  session = s;
  try {
    if (s) localStorage.setItem(SESSION_KEY, JSON.stringify(s));
    else localStorage.removeItem(SESSION_KEY);
  } catch { /* yaddaş bloklanıb */ }
}
export const getSession = () => session;

function decodeJwt(token) {
  try {
    let p = token.split('.')[1].replace(/-/g, '+').replace(/_/g, '/');
    p += '='.repeat((4 - (p.length % 4)) % 4);
    const bin = atob(p);
    return JSON.parse(new TextDecoder().decode(Uint8Array.from(bin, (c) => c.charCodeAt(0))));
  } catch { return {}; }
}

function sessionFrom(j, fallbackUser) {
  const claims = decodeJwt(j.access_token);
  return {
    access_token: j.access_token,
    refresh_token: j.refresh_token,
    expires_at: Number(j.expires_at) || Math.floor(Date.now() / 1000) + (Number(j.expires_in) || 3600),
    user: {
      id: j.user?.id || claims.sub || fallbackUser?.id,
      email: j.user?.email || claims.email || fallbackUser?.email || '',
    },
  };
}

export const appUrl = () => location.origin + location.pathname;

// ---------- Auth ----------
const AUTH_ERRORS = [
  [/invalid login credentials/i, 'E-poçt və ya şifrə yanlışdır.'],
  [/already registered|already been registered/i, 'Bu e-poçtla hesab artıq var. "Daxil ol" seçin.'],
  [/email not confirmed/i, 'E-poçt hələ təsdiqlənməyib. Gələn qutunuzdakı linkə keçin.'],
  [/password should be at least|weak password/i, 'Şifrə ən azı 6 simvol olmalıdır.'],
  [/unable to validate email|invalid format|email address .* is invalid/i, 'E-poçt ünvanı düzgün deyil.'],
  [/rate limit|too many/i, 'Çox sayda cəhd edildi. Bir az sonra yenidən yoxlayın.'],
  [/provider is not enabled|unsupported provider/i, 'Bu giriş üsulu Supabase-də aktiv edilməyib.'],
];

function authErrorText(j) {
  const raw = j.error_description || j.msg || j.message || j.error || 'Naməlum xəta';
  const hit = AUTH_ERRORS.find(([re]) => re.test(raw));
  return hit ? hit[1] : raw;
}

async function authPost(path, body, token) {
  let r;
  try {
    r = await fetch(BASE + '/auth/v1' + path, {
      method: 'POST',
      headers: {
        apikey: CONFIG.SUPABASE_ANON_KEY,
        'Content-Type': 'application/json',
        ...(token ? { Authorization: `Bearer ${token}` } : {}),
      },
      body: JSON.stringify(body || {}),
    });
  } catch {
    const e = new Error('İnternet bağlantısı yoxdur.');
    e.network = true;
    throw e;
  }
  const j = await r.json().catch(() => ({}));
  if (!r.ok) {
    const e = new Error(authErrorText(j));
    e.status = r.status;
    throw e;
  }
  return j;
}

export async function signIn(email, password) {
  const j = await authPost('/token?grant_type=password', { email, password });
  writeSession(sessionFrom(j));
}

/** 'ok' — dərhal daxil olundu; 'confirm' — e-poçt təsdiqi gözlənilir */
export async function signUp(email, password) {
  const j = await authPost(`/signup?redirect_to=${encodeURIComponent(appUrl())}`, { email, password });
  if (j.access_token) { writeSession(sessionFrom(j)); return 'ok'; }
  return 'confirm';
}

export function signInWithGoogle() {
  location.href = `${BASE}/auth/v1/authorize?provider=google&redirect_to=${encodeURIComponent(appUrl())}`;
}

/** Google və ya e-poçt təsdiqi linkindən qayıdanda URL-dəki tokenləri götürür. */
export function handleAuthRedirect() {
  if (!enabled || !location.hash) return null;
  const h = new URLSearchParams(location.hash.slice(1));
  if (h.get('access_token')) {
    writeSession(sessionFrom(Object.fromEntries(h)));
    history.replaceState(null, '', location.pathname + '#/today');
    return { ok: true };
  }
  if (h.get('error_description') || h.get('error')) {
    history.replaceState(null, '', location.pathname);
    return { error: authErrorText(Object.fromEntries(h)) };
  }
  return null;
}

/** Girişdən sonra: başqa istifadəçinin datası cihazda qalıbsa təmizlənir. */
export async function afterLogin() {
  const owner = await db.metaGet('owner');
  if (owner && owner !== session.user.id) {
    await db.clearAll();
    await S.load();
  }
  await db.metaSet('owner', session.user.id);
}

async function validToken() {
  if (!session) throw Object.assign(new Error('Sessiya yoxdur'), { auth: true });
  if (session.expires_at - 60 > Date.now() / 1000) return session.access_token;
  try {
    const j = await authPost('/token?grant_type=refresh_token', { refresh_token: session.refresh_token });
    writeSession(sessionFrom(j, session.user));
  } catch (e) {
    if (e.status === 400 || e.status === 401) e.auth = true;
    throw e;
  }
  return session.access_token;
}

export async function signOut() {
  if (session && navigator.onLine) {
    try { await authPost('/logout', {}, session.access_token); } catch { /* vacib deyil */ }
  }
  writeSession(null);
  await db.clearAll();
  await S.load();
  setStatus({ state: 'idle', last: null, error: null });
}

export async function deleteAccount() {
  await rest('rpc/delete_my_account', { method: 'POST', body: {} });
  writeSession(null);
  await db.clearAll();
  await S.load();
}

// ---------- REST ----------
async function rest(path, { method = 'GET', body, prefer } = {}) {
  const token = await validToken();
  let r;
  try {
    r = await fetch(`${BASE}/rest/v1/${path}`, {
      method,
      headers: {
        apikey: CONFIG.SUPABASE_ANON_KEY,
        Authorization: `Bearer ${token}`,
        'Content-Type': 'application/json',
        ...(prefer ? { Prefer: prefer } : {}),
      },
      body: body === undefined ? undefined : JSON.stringify(body),
    });
  } catch {
    throw Object.assign(new Error('İnternet bağlantısı yoxdur.'), { network: true });
  }
  if (!r.ok) {
    const j = await r.json().catch(() => ({}));
    const e = new Error(j.message || `Server xətası (${r.status})`);
    e.status = r.status;
    if (r.status === 401) e.auth = true;
    throw e;
  }
  if (r.status === 204) return null;
  const text = await r.text();
  return text ? JSON.parse(text) : null;
}

export function savePushSubscription(sub) {
  return rest('push_subscriptions?on_conflict=endpoint', {
    method: 'POST',
    prefer: 'resolution=merge-duplicates,return=minimal',
    body: [{ endpoint: sub.endpoint, p256dh: sub.keys.p256dh, auth: sub.keys.auth, user_id: session.user.id }],
  });
}

export function removePushSubscription(endpoint) {
  return rest(`push_subscriptions?endpoint=eq.${encodeURIComponent(endpoint)}`, { method: 'DELETE' });
}

// ---------- status ----------
export const status = { state: enabled ? 'idle' : 'off', last: null, error: null };
const statusListeners = new Set();
export const onStatus = (fn) => { statusListeners.add(fn); return () => statusListeners.delete(fn); };
function setStatus(patch) {
  Object.assign(status, patch);
  statusListeners.forEach((f) => f(status));
}

// ---------- sinxronizasiya ----------
let running = false;
let again = false;
let timer = null;

export function schedule(ms = 1500) {
  if (!enabled || !session) return;
  clearTimeout(timer);
  timer = setTimeout(sync, ms);
}

const pick = (row, cols, extra) => {
  const o = { ...extra };
  for (const c of cols) o[c] = row[c] ?? null;
  return o;
};

const ms = (iso) => (iso ? new Date(iso).getTime() : 0);

function normalize(table, r) {
  const o = {};
  for (const c of COLUMNS[table]) o[c] = r[c] ?? null;
  for (const c of ['created_at', 'updated_at', 'deleted_at', 'done_at']) {
    if (o[c]) o[c] = new Date(o[c]).toISOString();
  }
  if (table === 'habits' && !Array.isArray(o.weekdays)) o.weekdays = [1, 2, 3, 4, 5, 6, 7];
  return o;
}

async function push(table) {
  const rows = [...S.state[table].values()].filter((r) => r._dirty);
  for (let i = 0; i < rows.length; i += 200) {
    const chunk = rows.slice(i, i + 200);
    await rest(`${table}?on_conflict=id`, {
      method: 'POST',
      prefer: 'resolution=merge-duplicates,return=minimal',
      body: chunk.map((r) => pick(r, COLUMNS[table], { user_id: session.user.id })),
    });
    await S.markClean(table, chunk.map((r) => ({ id: r.id, updated_at: r.updated_at })));
  }
}

async function pull(table) {
  const key = `cursor_${table}`;
  let cursor = (await db.metaGet(key)) || '1970-01-01T00:00:00.000Z';
  // 10 saniyəlik üst-üstə düşmə: eyni anda commit olan yazılar itməsin (təkrar tətbiq zərərsizdir).
  let since = new Date(ms(cursor) - 10000).toISOString();
  for (;;) {
    const rows = await rest(`${table}?select=*&synced_at=gt.${encodeURIComponent(since)}&order=synced_at.asc&limit=500`);
    if (!rows?.length) break;
    const apply = [];
    for (const r of rows) {
      const local = S.state[table].get(r.id);
      if (local && local._dirty && ms(local.updated_at) > ms(r.updated_at)) continue; // yerli versiya daha yenidir
      apply.push(normalize(table, r));
    }
    await S.applyRemote(table, apply);
    cursor = rows[rows.length - 1].synced_at;
    since = cursor;
    await db.metaSet(key, cursor);
    if (rows.length < 500) break;
  }
}

async function syncSettings() {
  const s = S.state.settings;
  if (s._dirty) {
    const sent = s.updated_at;
    await rest('profiles?on_conflict=user_id', {
      method: 'POST',
      prefer: 'resolution=merge-duplicates,return=minimal',
      body: [{
        user_id: session.user.id,
        timezone: s.timezone,
        day_start_hour: s.day_start_hour,
        morning_time: s.morning_time,
        updated_at: s.updated_at || new Date().toISOString(),
      }],
    });
    await S.markSettingsClean(sent);
    return;
  }
  const rows = await rest('profiles?select=*');
  const remote = rows?.[0];
  if (!remote) {
    await S.saveSettings({}); // profil sətri hələ yoxdur — növbəti dövrdə yaradılacaq
    return;
  }
  if (!s.updated_at || ms(remote.updated_at) > ms(s.updated_at)) await S.applyRemoteSettings(remote);
  // Cihazın saat qurşağı dəyişibsə serverə bildir (xatırlatmalar düzgün vaxtda gəlsin).
  const tz = Intl.DateTimeFormat().resolvedOptions().timeZone;
  if (tz && S.state.settings.timezone !== tz) await S.saveSettings({ timezone: tz });
}

export async function sync() {
  if (!enabled || !session) return;
  if (!navigator.onLine) { setStatus({ state: 'offline' }); return; }
  if (running) { again = true; return; }
  running = true;
  setStatus({ state: 'syncing' });
  try {
    await validToken();
    for (const t of ORDER) await push(t);
    await syncSettings();
    for (const t of ORDER) await pull(t);
    S.emit();
    setStatus({ state: 'ok', last: new Date().toISOString(), error: null });
  } catch (e) {
    console.warn('[sync]', e);
    setStatus({ state: e.auth ? 'auth' : e.network ? 'offline' : 'error', error: e.message });
  } finally {
    running = false;
    if (again || S.dirtyCount()) {
      again = false;
      if (status.state === 'ok') schedule(800);
    }
  }
}
