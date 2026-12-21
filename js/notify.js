// Bildirişlər.
//  1) Web Push: server (Supabase Edge Function) vaxtı çatan tapşırıqlar üçün push göndərir — tətbiq bağlı olsa belə.
//  2) Lokal: tətbiq açıq olduqca bu günün xatırlatmaları cihazda da planlanır (server qurulmasa da işləyir).
// Hər iki yol eyni "tag" istifadə edir, ona görə eyni bildiriş iki dəfə görünmür, sadəcə əvəzlənir.

import { CONFIG } from './config.js';
import * as S from './store.js';
import * as Sync from './sync.js';
import * as D from './dates.js';

export const supported = 'Notification' in window && 'serviceWorker' in navigator;
export const pushSupported = supported && 'PushManager' in window;
export const isIOS = /iphone|ipad|ipod/i.test(navigator.userAgent) ||
  (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);
export const isStandalone = () =>
  window.matchMedia('(display-mode: standalone)').matches || navigator.standalone === true;

export const pushReady = () => pushSupported && Sync.enabled && !!Sync.getSession() && !!CONFIG.VAPID_PUBLIC_KEY;

export function permission() {
  return supported ? Notification.permission : 'unsupported';
}

function b64ToU8(b64) {
  const pad = '='.repeat((4 - (b64.length % 4)) % 4);
  const raw = atob((b64 + pad).replace(/-/g, '+').replace(/_/g, '/'));
  return Uint8Array.from(raw, (c) => c.charCodeAt(0));
}

/** Service Worker qeydiyyatı; yoxdursa ən çox 4 saniyə gözləyir (heç vaxt ilişib qalmır). */
async function swReg() {
  if (!('serviceWorker' in navigator)) return null;
  const reg = await navigator.serviceWorker.getRegistration();
  if (reg?.active) return reg;
  return Promise.race([navigator.serviceWorker.ready, new Promise((r) => setTimeout(() => r(null), 4000))]);
}

async function subscribePush() {
  const reg = await swReg();
  if (!reg) throw new Error('Service Worker hazır deyil');
  let sub = await reg.pushManager.getSubscription();
  if (!sub) {
    sub = await reg.pushManager.subscribe({
      userVisibleOnly: true,
      applicationServerKey: b64ToU8(CONFIG.VAPID_PUBLIC_KEY),
    });
  }
  await Sync.savePushSubscription(sub.toJSON());
}

export async function enable() {
  if (!supported) {
    return {
      ok: false,
      msg: isIOS && !isStandalone()
        ? 'iPhone-da bildirişlər üçün əvvəlcə tətbiqi ana ekrana əlavə edin: Safari → Paylaş → "Ana ekrana əlavə et". iOS 16.4 və ya daha yeni versiya lazımdır.'
        : 'Bu brauzer bildirişləri dəstəkləmir.',
    };
  }
  const p = await Notification.requestPermission();
  if (p !== 'granted') {
    return { ok: false, msg: 'Bildiriş icazəsi verilmədi. Brauzerin sayt ayarlarından icazə verə bilərsiniz.' };
  }
  scheduleLocal();
  if (!pushReady()) {
    return { ok: true, msg: 'Bildirişlər aktivdir. Server qurulmadığı üçün yalnız tətbiq açıq olanda gələcək.' };
  }
  try {
    await subscribePush();
    return { ok: true, msg: 'Bildirişlər aktivdir. Tətbiq bağlı olanda da gələcək.' };
  } catch (e) {
    console.warn('[push]', e);
    return { ok: true, msg: 'Bildirişlər yalnız tətbiq açıq olanda gələcək (push qeydiyyatı alınmadı, internetə qoşulanda yenidən cəhd edin).' };
  }
}

/** Girişdən sonra və ya açılışda push abunəliyini səssizcə yeniləyir. */
export async function refreshPush() {
  if (permission() !== 'granted' || !pushReady() || !navigator.onLine) return;
  try { await subscribePush(); } catch (e) { console.warn('[push]', e); }
}

export async function disablePush() {
  if (!pushSupported) return;
  try {
    const reg = await navigator.serviceWorker.getRegistration();
    const sub = await reg?.pushManager.getSubscription();
    if (sub) {
      if (Sync.getSession() && navigator.onLine) await Sync.removePushSubscription(sub.endpoint).catch(() => {});
      await sub.unsubscribe();
    }
  } catch { /* vacib deyil */ }
}

// ---------- lokal planlama ----------
let timers = [];

function todaysReminders() {
  const k = D.keyOf(new Date()); // vaxtlı xatırlatmalar təqvim tarixinə görə işləyir (server də belə edir)
  const items = [];
  for (const t of S.tasksOn(k)) {
    if (t.remind && t.due_time && !t.done_at) {
      items.push({ tag: `task-${t.id}-${k}`, time: t.due_time, title: t.title, body: t.priority === 'high' ? 'Vacib tapşırıq vaxtıdır' : 'Tapşırıq vaxtıdır' });
    }
  }
  for (const h of S.habitsOn(k)) {
    if (h.remind_time && !S.isHabitDone(h.id, k)) {
      items.push({ tag: `habit-${h.id}-${k}`, time: h.remind_time, title: h.title, body: 'Vərdiş vaxtıdır' });
    }
  }
  const mt = S.state.settings.morning_time;
  if (mt) items.push({ tag: `morning-${k}`, time: mt, title: 'Günün planı', morning: true });
  return items;
}

export function scheduleLocal() {
  timers.forEach(clearTimeout);
  timers = [];
  if (!supported || Notification.permission !== 'granted') return;
  const now = new Date();
  for (const it of todaysReminders()) {
    const [hh, mm] = it.time.split(':').map(Number);
    const at = new Date(now);
    at.setHours(hh, mm, 0, 0);
    const wait = at - now;
    if (wait > 0 && wait < 864e5) timers.push(setTimeout(() => show(it), wait));
  }
}

async function show(it) {
  let body = it.body;
  if (it.morning) {
    const st = S.dayStats(S.todayKey());
    body = st.total ? `Bu gün ${st.total} iş planlanıb. Uğurlar!` : 'Bu gün üçün hələ plan yoxdur. Günü planlamağa nə deyirsiniz?';
  }
  const reg = await swReg();
  const opts = { body, tag: it.tag, icon: 'icons/icon-192.png', badge: 'icons/badge-72.png', data: { url: './#/today' } };
  if (reg) reg.showNotification(it.title, opts);
  else new Notification(it.title, opts);
}
