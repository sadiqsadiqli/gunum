// Tətbiqin məntiqi: tapşırıqlar, vərdişlər, gündəlik qeydlər, faiz və seriyalar.
// Hər dəyişiklik əvvəlcə IndexedDB-yə yazılır və "_dirty" kimi işarələnir; sinxronizasiya sonra onu buluda göndərir.

import * as db from './db.js';
import * as D from './dates.js';

const deviceTz = () => {
  try { return Intl.DateTimeFormat().resolvedOptions().timeZone || 'Asia/Baku'; } catch { return 'Asia/Baku'; }
};

const defaultSettings = () => ({
  day_start_hour: 0,      // günün bitmə saatı (0 = gecə yarısı)
  morning_time: null,     // səhər plan xatırlatması, məs. '09:00'
  timezone: deviceTz(),
  updated_at: null,
});

export const state = {
  tasks: new Map(),
  habits: new Map(),
  habit_logs: new Map(),
  settings: defaultSettings(),
};

// ---------- hadisələr ----------
const listeners = new Set();
let changeHook = null;
let emitQueued = false;

export function onChange(fn) { listeners.add(fn); return () => listeners.delete(fn); }
export function setChangeHook(fn) { changeHook = fn; }
export function emit() {
  if (emitQueued) return;
  emitQueued = true;
  queueMicrotask(() => { emitQueued = false; listeners.forEach((f) => f()); });
}

const nowIso = () => new Date().toISOString();

export function uid() {
  if (crypto.randomUUID) return crypto.randomUUID();
  return 'xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx'.replace(/[xy]/g, (c) => {
    const r = crypto.getRandomValues(new Uint8Array(1))[0] & 15;
    return (c === 'x' ? r : (r & 3) | 8).toString(16);
  });
}

// ---------- yükləmə / yazma ----------
export async function load() {
  for (const t of db.TABLES) {
    state[t].clear();
    for (const r of await db.getAll(t)) state[t].set(r.id, r);
  }
  state.settings = defaultSettings();
  const s = await db.metaGet('settings');
  if (s) Object.assign(state.settings, s);
  emit();
}

async function write(table, row) {
  row.updated_at = nowIso();
  row._dirty = 1;
  state[table].set(row.id, row);
  await db.put(table, row);
  emit();
  changeHook?.();
  return row;
}

/** Buluddan gələn sətirləri yerli bazaya yazır (sinxronizasiya üçün). */
export async function applyRemote(table, rows) {
  if (!rows.length) return;
  for (const r of rows) state[table].set(r.id, r);
  await db.putMany(table, rows);
}

/** Buluda uğurla göndərilmiş sətirlərin "_dirty" işarəsini götürür (arada yenidən dəyişməyibsə). */
export async function markClean(table, sent) {
  const changed = [];
  for (const { id, updated_at } of sent) {
    const cur = state[table].get(id);
    if (cur && cur._dirty && cur.updated_at === updated_at) {
      delete cur._dirty;
      changed.push(cur);
    }
  }
  await db.putMany(table, changed);
}

export function dirtyCount() {
  let n = state.settings._dirty ? 1 : 0;
  for (const t of db.TABLES) for (const r of state[t].values()) if (r._dirty) n++;
  return n;
}

// ---------- ayarlar ----------
export async function saveSettings(patch) {
  Object.assign(state.settings, patch, { updated_at: nowIso(), _dirty: 1 });
  await db.metaSet('settings', { ...state.settings });
  emit();
  changeHook?.();
}

export async function applyRemoteSettings(r) {
  Object.assign(state.settings, {
    day_start_hour: r.day_start_hour ?? 0,
    morning_time: r.morning_time ?? null,
    timezone: r.timezone || state.settings.timezone,
    updated_at: new Date(r.updated_at).toISOString(),
  });
  delete state.settings._dirty;
  await db.metaSet('settings', { ...state.settings });
}

export async function markSettingsClean(sentUpdatedAt) {
  if (state.settings.updated_at === sentUpdatedAt) {
    delete state.settings._dirty;
    await db.metaSet('settings', { ...state.settings });
  }
}

export const todayKey = () => D.today(state.settings.day_start_hour || 0);

// ---------- tapşırıqlar ----------
const alive = (r) => !r.deleted_at;

export function addTask({ title, due_date = null, due_time = null, priority = 'normal', remind = false }) {
  return write('tasks', {
    id: uid(),
    title: title.trim(),
    due_date,
    due_time: due_time || null,
    priority,
    remind: !!(remind && due_time),
    done_at: null,
    carry_count: 0,
    origin_date: due_date,
    created_at: nowIso(),
    deleted_at: null,
  });
}

export function updateTask(id, patch) {
  const t = { ...state.tasks.get(id), ...patch };
  if (!t.due_time) t.remind = false;
  return write('tasks', t);
}

export function toggleTask(id) {
  const t = state.tasks.get(id);
  return updateTask(id, { done_at: t.done_at ? null : nowIso() });
}

export const deleteTask = (id) => updateTask(id, { deleted_at: nowIso() });

const cmpTime = (a, b) => (a && b ? a.localeCompare(b) : a ? -1 : b ? 1 : 0);

function taskSort(a, b) {
  return (
    (!!a.done_at - !!b.done_at) ||
    ((b.priority === 'high') - (a.priority === 'high')) ||
    cmpTime(a.due_time, b.due_time) ||
    a.created_at.localeCompare(b.created_at)
  );
}

export function tasksOn(key) {
  return [...state.tasks.values()].filter((t) => alive(t) && t.due_date === key).sort(taskSort);
}

/** Tarixsiz siyahı */
export function inbox() {
  return [...state.tasks.values()].filter((t) => alive(t) && !t.due_date && !t.done_at).sort(taskSort);
}

/**
 * Keçmiş günlərdən qalmış tamamlanmamış tapşırıqları avtomatik bu günə keçirir.
 * Keçirilənlərin id-lərini qaytarır ki, istifadəçiyə icmal göstərilsin.
 */
export async function autoCarry() {
  const today = todayKey();
  const overdue = [...state.tasks.values()].filter((t) => alive(t) && !t.done_at && t.due_date && t.due_date < today);
  for (const t of overdue) {
    await write('tasks', {
      ...t,
      due_date: today,
      carry_count: (t.carry_count || 0) + 1,
      origin_date: t.origin_date || t.due_date,
    });
  }
  return overdue.map((t) => t.id);
}

// ---------- vərdişlər ----------
export function addHabit({ title, weekdays = [1, 2, 3, 4, 5, 6, 7], remind_time = null }) {
  return write('habits', {
    id: uid(),
    title: title.trim(),
    weekdays: [...weekdays].sort((a, b) => a - b),
    remind_time: remind_time || null,
    start_date: todayKey(),
    archived_at: null,
    created_at: nowIso(),
    deleted_at: null,
  });
}

export function updateHabit(id, patch) {
  const h = { ...state.habits.get(id), ...patch };
  if (patch.weekdays) h.weekdays = [...patch.weekdays].sort((a, b) => a - b);
  return write('habits', h);
}

/** Vərdişi dayandırır: bu gündən görünmür, keçmiş qeydləri statistikada qalır. */
export const archiveHabit = (id) => updateHabit(id, { archived_at: todayKey() });

export function scheduledOn(h, key) {
  return (
    alive(h) &&
    h.start_date <= key &&
    (!h.archived_at || key < h.archived_at) &&
    h.weekdays.includes(D.isoWeekday(key))
  );
}

export function habitsOn(key) {
  return [...state.habits.values()]
    .filter((h) => scheduledOn(h, key))
    .sort((a, b) => cmpTime(a.remind_time, b.remind_time) || a.created_at.localeCompare(b.created_at));
}

export function activeHabits() {
  return [...state.habits.values()]
    .filter((h) => alive(h) && !h.archived_at)
    .sort((a, b) => a.created_at.localeCompare(b.created_at));
}

const logId = (habitId, key) => `${habitId}_${key}`;

export function isHabitDone(habitId, key) {
  const l = state.habit_logs.get(logId(habitId, key));
  return !!(l && l.done && !l.deleted_at);
}

export function toggleHabit(habitId, key) {
  const id = logId(habitId, key);
  const prev = state.habit_logs.get(id) || { id, habit_id: habitId, day: key, deleted_at: null };
  return write('habit_logs', { ...prev, done: !isHabitDone(habitId, key) });
}

/**
 * Seriya qaydası: yalnız vərdişin planlandığı günlər hesaba düşür.
 * Plana düşməyən günlər seriyanı qırmır. Bu gün hələ bitmədiyi üçün edilməmiş olsa da seriya qırılmır.
 */
export function streaks(h, today = todayKey()) {
  let current = 0;
  let k = today;
  if (scheduledOn(h, k) && !isHabitDone(h.id, k)) k = D.addDays(k, -1);
  for (let i = 0; i < 3700 && k >= h.start_date; i++, k = D.addDays(k, -1)) {
    if (!scheduledOn(h, k)) continue;
    if (isHabitDone(h.id, k)) current++;
    else break;
  }

  let best = 0;
  let run = 0;
  for (k = h.start_date; k <= today; k = D.addDays(k, 1)) {
    if (!scheduledOn(h, k)) continue;
    if (isHabitDone(h.id, k)) { run++; best = Math.max(best, run); }
    else if (k !== today) run = 0;
  }
  return { current, best: Math.max(best, current) };
}

// ---------- gün göstəriciləri ----------
/** Faiz: həmin günün tapşırıqları + həmin günə planlanmış vərdişlər, hamısı bərabər çəkidə. */
export function dayStats(key) {
  const ts = tasksOn(key);
  const hs = habitsOn(key);
  const total = ts.length + hs.length;
  const done = ts.filter((t) => t.done_at).length + hs.filter((h) => isHabitDone(h.id, key)).length;
  return { total, done, pct: total ? Math.round((done * 100) / total) : 0 };
}

export function isEmpty() {
  for (const t of state.tasks.values()) if (alive(t)) return false;
  return activeHabits().length === 0;
}

/** İlk planlanmış gün (statistika üçün) */
export function firstDay() {
  let first = null;
  for (const t of state.tasks.values()) if (alive(t) && t.due_date && (!first || t.due_date < first)) first = t.due_date;
  for (const h of state.habits.values()) if (alive(h) && (!first || h.start_date < first)) first = h.start_date;
  return first;
}

/** Ən məhsuldar həftə günü. Ən azı 7 günlük data yoxdursa null. */
export function bestWeekday() {
  const today = todayKey();
  const first = firstDay();
  if (!first || D.diffDays(first, today) + 1 < 7) return { ready: false };
  const sum = Array(8).fill(0);
  const cnt = Array(8).fill(0);
  for (let k = first; k <= today; k = D.addDays(k, 1)) {
    const wd = D.isoWeekday(k);
    sum[wd] += dayStats(k).done;
    cnt[wd]++;
  }
  let best = 0;
  let bestAvg = 0;
  for (let wd = 1; wd <= 7; wd++) {
    const avg = cnt[wd] ? sum[wd] / cnt[wd] : 0;
    if (avg > bestAvg) { bestAvg = avg; best = wd; }
  }
  return { ready: true, weekday: best || null, avg: bestAvg };
}

// ---------- ixrac ----------
const strip = (r) => { const { _dirty, ...rest } = r; return rest; };

export function exportJSON() {
  return JSON.stringify({
    app: 'Günüm',
    exported_at: nowIso(),
    settings: strip(state.settings),
    tasks: [...state.tasks.values()].filter(alive).map(strip),
    habits: [...state.habits.values()].filter(alive).map(strip),
    habit_logs: [...state.habit_logs.values()].filter((l) => l.done && !l.deleted_at).map(strip),
  }, null, 2);
}

export function exportCSV() {
  const q = (v) => `"${String(v ?? '').replace(/"/g, '""')}"`;
  const rows = [['Növ', 'Ad', 'Tarix', 'Saat', 'Prioritet', 'Status', 'Həftə günləri']];
  for (const t of [...state.tasks.values()].filter(alive)) {
    rows.push(['Tapşırıq', t.title, t.due_date || 'Tarixsiz', t.due_time || '', t.priority === 'high' ? 'Vacib' : 'Adi', t.done_at ? 'Tamamlanıb' : 'Gözləyir', '']);
  }
  for (const h of [...state.habits.values()].filter(alive)) {
    rows.push(['Vərdiş', h.title, h.start_date, h.remind_time || '', '', h.archived_at ? 'Dayandırılıb' : 'Aktiv', h.weekdays.map((w) => D.WEEKDAYS_SHORT[w - 1]).join(' ')]);
  }
  for (const l of state.habit_logs.values()) {
    if (!l.done || l.deleted_at) continue;
    const h = state.habits.get(l.habit_id);
    rows.push(['Vərdiş icrası', h?.title || '', l.day, '', '', 'Edildi', '']);
  }
  return '\uFEFF' + rows.map((r) => r.map(q).join(',')).join('\r\n');
}
