import * as S from './store.js';
import * as Sync from './sync.js';
import * as N from './notify.js';
import * as D from './dates.js';

const VERSION = '1.0.0';
const app = document.getElementById('app');
const $ = (sel, el = document) => el.querySelector(sel);
const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));

const I = {
  check: '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M5 12.5l4.5 4.5L19 7.5"/></svg>',
  plus: '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M12 5v14M5 12h14"/></svg>',
  today: '<svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="12" cy="12" r="8.5"/><path d="M8.5 12.2l2.4 2.4 4.6-4.8"/></svg>',
  cal: '<svg viewBox="0 0 24 24" aria-hidden="true"><rect x="3.5" y="5" width="17" height="15.5" rx="3"/><path d="M3.5 10h17M8 3v4M16 3v4"/></svg>',
  stats: '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M5 20V12M12 20V5M19 20v-9"/></svg>',
  user: '<svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="12" cy="8.5" r="3.8"/><path d="M4.5 20c1.3-3.6 4.2-5.4 7.5-5.4s6.2 1.8 7.5 5.4"/></svg>',
  left: '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M14.5 6l-6 6 6 6"/></svg>',
  right: '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M9.5 6l6 6-6 6"/></svg>',
  clock: '<svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="12" cy="12" r="8"/><path d="M12 8v4.3l2.8 1.7"/></svg>',
  bell: '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M6.5 16.5V11a5.5 5.5 0 0111 0v5.5l1.5 1.5H5z"/><path d="M10 20a2 2 0 004 0"/></svg>',
  flame: '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M12 3s5.5 4.6 5.5 10a5.5 5.5 0 01-11 0c0-2.5 1.4-4.2 2.5-5 .2 1.9 1.1 3 2.2 3.4C11.6 9 11.4 6 12 3z"/></svg>',
  repeat: '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M17 3l3 3-3 3"/><path d="M4 12V9.5A3.5 3.5 0 017.5 6H20M7 21l-3-3 3-3"/><path d="M20 12v2.5a3.5 3.5 0 01-3.5 3.5H4"/></svg>',
};

let view = 'today';
let currentDay = null;
let calMode = 'month';
let calSel = null;
let calMonth = null; // ayın ilk günü (Date)
let statsRange = 'week';
let deferredInstall = null;
const hadController = 'serviceWorker' in navigator && !!navigator.serviceWorker.controller;

// =====================================================================
// Başlanğıc
// =====================================================================
async function boot() {
  registerSW();
  const redirect = Sync.handleAuthRedirect();
  await S.load();
  if (Sync.enabled && !Sync.getSession()) { renderAuth(redirect?.error); return; }
  if (redirect?.ok) await Sync.afterLogin();
  start();
}

let started = false;
function start() {
  renderShell();
  if (!started) {
    started = true;
    S.setChangeHook(() => { Sync.schedule(); N.scheduleLocal(); });
    S.onChange(render);
    Sync.onStatus((st) => {
      if (view === 'profile') render();
      if (st.state === 'auth' && Sync.getSession()) {
        toast('Sessiyanın vaxtı bitib. Yenidən daxil olun.', { action: 'Daxil ol', fn: () => renderAuth() });
      }
    });
    addEventListener('hashchange', route);
    addEventListener('online', () => { updateNet(); Sync.sync(); });
    addEventListener('offline', updateNet);
    document.addEventListener('visibilitychange', () => {
      if (!document.hidden) { checkDayChange(); Sync.sync(); }
    });
    setInterval(checkDayChange, 30000);
    setInterval(() => { if (!document.hidden) Sync.sync(); }, 60000);
    app.addEventListener('click', onClick);
    app.addEventListener('change', onChange);
  }
  currentDay = S.todayKey();
  calSel = currentDay;
  calMonth = firstOfMonth(currentDay);
  updateNet();
  route();
  runCarry();
  N.scheduleLocal();
  Sync.sync().then(() => N.refreshPush());
}

function checkDayChange() {
  const k = S.todayKey();
  if (k !== currentDay) {
    currentDay = k;
    runCarry();
    N.scheduleLocal();
    render();
  }
}

function route() {
  const v = (location.hash.match(/^#\/(\w+)/) || [])[1];
  view = ['today', 'calendar', 'stats', 'profile'].includes(v) ? v : 'today';
  render();
  window.scrollTo(0, 0);
}

// =====================================================================
// Render
// =====================================================================
let renderQueued = false;
function render() {
  if (renderQueued) return;
  renderQueued = true;
  queueMicrotask(() => { renderQueued = false; draw(); });
}

function renderShell() {
  const tabs = [
    ['today', 'Bu gün', I.today],
    ['calendar', 'Təqvim', I.cal],
    ['stats', 'Statistika', I.stats],
    ['profile', 'Profil', I.user],
  ];
  app.innerHTML = `
    <div id="netbar" class="netbar" hidden>Oflayn rejim — dəyişikliklər cihazda saxlanılır</div>
    <main id="view" class="view"></main>
    <button class="fab" data-act="fab" aria-label="Yeni tapşırıq və ya vərdiş əlavə et">${I.plus}</button>
    <nav class="tabbar" aria-label="Əsas menyu">
      ${tabs.map(([v, label, icon]) => `<a href="#/${v}" data-v="${v}">${icon}<span>${label}</span></a>`).join('')}
    </nav>
    <div id="sheet-root"></div>
    <div id="toast" class="toast" role="status" aria-live="polite"></div>`;
}

function draw() {
  const main = $('#view');
  if (!main) return;
  const html = { today: viewToday, calendar: viewCalendar, stats: viewStats, profile: viewProfile }[view]();
  main.innerHTML = html;
  document.querySelectorAll('.tabbar a').forEach((a) => {
    const on = a.dataset.v === view;
    a.classList.toggle('on', on);
    if (on) a.setAttribute('aria-current', 'page'); else a.removeAttribute('aria-current');
  });
  $('.fab').hidden = !(view === 'today' || view === 'calendar');
}

function updateNet() {
  const bar = $('#netbar');
  if (bar) bar.hidden = navigator.onLine;
}

// ---------- komponentlər ----------
function ring(pct, size = 68) {
  const r = (size - 10) / 2;
  const c = 2 * Math.PI * r;
  return `
    <div class="ring" style="--size:${size}px" role="img" aria-label="Gün ${pct}% tamamlanıb">
      <svg viewBox="0 0 ${size} ${size}">
        <circle class="ring-bg" cx="${size / 2}" cy="${size / 2}" r="${r}"/>
        <circle class="ring-fg ${pct === 100 ? 'full' : ''}" cx="${size / 2}" cy="${size / 2}" r="${r}"
          stroke-dasharray="${c}" stroke-dashoffset="${c * (1 - pct / 100)}"/>
      </svg>
      <span>${pct}%</span>
    </div>`;
}

function taskItem(t, { inbox = false } = {}) {
  const meta = [];
  if (t.due_time) meta.push(`<span class="m">${I.clock}${t.due_time}</span>`);
  if (t.remind) meta.push(`<span class="m" title="Xatırlatma">${I.bell}</span>`);
  if (t.priority === 'high') meta.push('<span class="tag tag-high">Vacib</span>');
  if (t.carry_count >= 3 && !t.done_at) meta.push(`<span class="tag tag-warn">${t.carry_count} dəfə daşınıb</span>`);
  return `
    <li class="item ${t.done_at ? 'done' : ''} ${t.priority === 'high' ? 'high' : ''}">
      <button class="check" data-act="toggle-task" data-id="${t.id}" aria-pressed="${!!t.done_at}"
        aria-label="${esc(t.title)}: ${t.done_at ? 'tamamlanmamış et' : 'tamamla'}">${I.check}</button>
      <button class="item-body" data-act="edit-task" data-id="${t.id}">
        <span class="title">${esc(t.title)}</span>
        ${meta.length ? `<span class="meta">${meta.join('')}</span>` : ''}
      </button>
      ${inbox ? `<button class="mini" data-act="to-today" data-id="${t.id}">Bu günə</button>` : ''}
    </li>`;
}

function habitItem(h, key, { future = false } = {}) {
  const done = S.isHabitDone(h.id, key);
  const { current } = S.streaks(h);
  const meta = [];
  if (h.remind_time) meta.push(`<span class="m">${I.clock}${h.remind_time}</span>`);
  meta.push(`<span class="m">${I.repeat}${weekdaysLabel(h.weekdays)}</span>`);
  if (current > 0) meta.push(`<span class="tag tag-streak">${I.flame}${current} gün</span>`);
  return `
    <li class="item habit ${done ? 'done' : ''}">
      <button class="check round" data-act="toggle-habit" data-id="${h.id}" data-day="${key}" aria-pressed="${done}"
        ${future ? 'disabled' : ''} aria-label="${esc(h.title)}: ${done ? 'edilməmiş et' : 'edildi kimi işarələ'}">${I.check}</button>
      <button class="item-body" data-act="edit-habit" data-id="${h.id}">
        <span class="title">${esc(h.title)}</span>
        <span class="meta">${meta.join('')}</span>
      </button>
    </li>`;
}

function weekdaysLabel(wds) {
  if (wds.length === 7) return 'Hər gün';
  if (wds.join() === '1,2,3,4,5') return 'İş günləri';
  if (wds.join() === '6,7') return 'Həftəsonu';
  return wds.map((w) => D.WEEKDAYS_SHORT[w - 1]).join(', ');
}

const SUGGESTIONS = [
  { kind: 'habit', title: '2 litr su iç' },
  { kind: 'habit', title: '10 dəqiqə kitab oxu' },
  { kind: 'habit', title: '20 dəqiqə gəzinti' },
  { kind: 'task', title: 'Günün planını yaz' },
];

function emptyState() {
  return `
    <section class="empty">
      <div class="empty-art" aria-hidden="true">${I.today}</div>
      <h2>Təmiz səhifə</h2>
      <p>Hər şey sıfırdan başlayır. Bu gün edəcəyin ilk işi əlavə et — <b>+</b> düyməsinə bas, ya da aşağıdakılardan birini seç.</p>
      <div class="chips">
        ${SUGGESTIONS.map((s, i) => `<button class="chip" data-act="suggest" data-i="${i}">${I.plus}${esc(s.title)}<small>${s.kind === 'habit' ? 'vərdiş' : 'tapşırıq'}</small></button>`).join('')}
      </div>
    </section>`;
}

// ---------- Bu gün ----------
function viewToday() {
  const k = S.todayKey();
  const st = S.dayStats(k);
  const tasks = S.tasksOn(k);
  const habits = S.habitsOn(k);
  const inbox = S.inbox();
  const tDone = tasks.filter((t) => t.done_at).length;
  const hDone = habits.filter((h) => S.isHabitDone(h.id, k)).length;

  let body;
  if (S.isEmpty()) {
    body = emptyState();
  } else {
    body = `
      <section class="block">
        <div class="block-head"><h2>Tapşırıqlar</h2>${tasks.length ? `<span class="count">${tDone}/${tasks.length}</span>` : ''}</div>
        ${tasks.length ? `<ul class="list">${tasks.map((t) => taskItem(t)).join('')}</ul>` : '<p class="hint pad">Bu gün üçün tapşırıq yoxdur.</p>'}
      </section>
      <section class="block">
        <div class="block-head"><h2>Vərdişlər</h2>${habits.length ? `<span class="count">${hDone}/${habits.length}</span>` : ''}</div>
        ${habits.length ? `<ul class="list">${habits.map((h) => habitItem(h, k)).join('')}</ul>` : '<p class="hint pad">Bu gün üçün planlanmış vərdiş yoxdur.</p>'}
      </section>
      ${inbox.length ? `
        <details class="block inbox">
          <summary><h2>Tarixsiz</h2><span class="count">${inbox.length}</span></summary>
          <ul class="list">${inbox.map((t) => taskItem(t, { inbox: true })).join('')}</ul>
        </details>` : ''}`;
  }

  return `
    <header class="page-head">
      <div>
        <p class="eyebrow">Bu gün</p>
        <h1>${esc(D.longLabel(k))}</h1>
        <p class="sub">${st.total ? (st.pct === 100 ? 'Əla! Günün bütün işləri tamamlandı.' : `${st.done} / ${st.total} iş tamamlandı`) : 'Hələ plan yoxdur'}</p>
      </div>
      ${ring(st.pct)}
    </header>
    <div class="bar" aria-hidden="true"><span style="width:${st.pct}%"></span></div>
    ${body}`;
}

// ---------- Təqvim ----------
function firstOfMonth(key) {
  const d = D.parse(key);
  return new Date(d.getFullYear(), d.getMonth(), 1);
}

function dayStatus(k, today) {
  if (k > today) return '';
  const st = S.dayStats(k);
  if (!st.total) return '';
  if (st.pct === 100) return 'full';
  if (st.done > 0) return 'part';
  return 'none';
}

function viewCalendar() {
  const today = S.todayKey();
  const days = [];
  let title;
  if (calMode === 'month') {
    const y = calMonth.getFullYear();
    const m = calMonth.getMonth();
    title = `${D.MONTHS[m]} ${y}`;
    const first = D.keyOf(calMonth);
    const lead = D.isoWeekday(first) - 1;
    const start = D.addDays(first, -lead);
    const dim = new Date(y, m + 1, 0).getDate();
    const cells = Math.ceil((lead + dim) / 7) * 7;
    for (let i = 0; i < cells; i++) {
      const k = D.addDays(start, i);
      days.push({ k, out: D.parse(k).getMonth() !== m });
    }
  } else {
    const start = D.addDays(calSel, -(D.isoWeekday(calSel) - 1));
    for (let i = 0; i < 7; i++) days.push({ k: D.addDays(start, i), out: false });
    const end = days[6].k;
    title = `${D.shortLabel(start)} – ${D.shortLabel(end)}`;
  }

  const sel = calSel;
  const st = S.dayStats(sel);
  const tasks = S.tasksOn(sel);
  const habits = S.habitsOn(sel);
  const future = sel > today;
  const statusLabel = { full: 'tam yerinə yetirilib', part: 'yarımçıq', none: 'heç nə edilməyib' };

  return `
    <header class="page-head compact"><div><p class="eyebrow">Təqvim</p><h1>${esc(title)}</h1></div>
      <div class="seg small" role="group" aria-label="Görünüş">
        <button data-act="cal-mode" data-mode="week" class="${calMode === 'week' ? 'on' : ''}">Həftə</button>
        <button data-act="cal-mode" data-mode="month" class="${calMode === 'month' ? 'on' : ''}">Ay</button>
      </div>
    </header>
    <section class="card cal">
      <div class="cal-nav">
        <button class="icon-btn" data-act="cal-prev" aria-label="Əvvəlki">${I.left}</button>
        <button class="link" data-act="cal-today">Bu gün</button>
        <button class="icon-btn" data-act="cal-next" aria-label="Növbəti">${I.right}</button>
      </div>
      <div class="cal-grid">
        ${D.WEEKDAYS_SHORT.map((w) => `<span class="wd">${w}</span>`).join('')}
        ${days.map(({ k, out }) => {
          const s = dayStatus(k, today);
          return `<button class="day ${out ? 'out' : ''} ${k === today ? 'today' : ''} ${k === sel ? 'sel' : ''}" data-act="cal-day" data-day="${k}"
            aria-label="${esc(D.longLabel(k))}${s ? ', ' + statusLabel[s] : ''}" ${k === sel ? 'aria-current="date"' : ''}>
            <span>${D.parse(k).getDate()}</span><i class="dot ${s}"></i></button>`;
        }).join('')}
      </div>
      <div class="legend"><span><i class="dot full"></i>Tam</span><span><i class="dot part"></i>Yarımçıq</span><span><i class="dot none"></i>Edilməyib</span></div>
    </section>

    <section class="block">
      <div class="block-head">
        <h2>${esc(D.longLabel(sel))}</h2>
        ${st.total ? `<span class="count">${st.pct}%</span>` : ''}
      </div>
      ${tasks.length || habits.length ? `
        <ul class="list">
          ${tasks.map((t) => taskItem(t)).join('')}
          ${habits.map((h) => habitItem(h, sel, { future })).join('')}
        </ul>` : `<p class="hint pad">${sel < today ? 'Bu gün üçün qeyd yoxdur.' : 'Bu gün üçün hələ plan yoxdur.'}</p>`}
      ${sel >= today ? `<button class="btn ghost wide" data-act="cal-add">${I.plus} Bu günə tapşırıq əlavə et</button>` : ''}
    </section>`;
}

// ---------- Statistika ----------
function viewStats() {
  const today = S.todayKey();
  const n = statsRange === 'week' ? 7 : 30;
  const data = [];
  for (let i = n - 1; i >= 0; i--) {
    const k = D.addDays(today, -i);
    data.push({ k, ...S.dayStats(k) });
  }
  const done = data.reduce((a, d) => a + d.done, 0);
  const total = data.reduce((a, d) => a + d.total, 0);
  const avg = total ? Math.round((done * 100) / total) : 0;
  const best = S.bestWeekday();
  const habits = S.activeHabits();

  // Sütun qrafiki
  const W = 320;
  const H = 150;
  const max = Math.max(1, ...data.map((d) => d.done));
  const gap = n === 7 ? 14 : 3;
  const bw = (W - gap * (n - 1)) / n;
  const bars = data.map((d, i) => {
    const h = d.done ? Math.max(4, (d.done / max) * (H - 28)) : 2;
    const x = i * (bw + gap);
    const label = n === 7
      ? D.WEEKDAYS_SHORT[D.isoWeekday(d.k) - 1]
      : (i % 5 === 4 || i === n - 1 ? String(D.parse(d.k).getDate()) : '');
    return `
      <g>
        <title>${esc(D.shortLabel(d.k))}: ${d.done} tamamlanıb${d.total ? ` (${d.pct}%)` : ''}</title>
        <rect x="${x}" y="${H - 18 - h}" width="${bw}" height="${h}" rx="${Math.min(5, bw / 2)}" class="${d.k === today ? 'today' : ''} ${d.done ? '' : 'zero'}"/>
        ${n === 7 && d.done ? `<text x="${x + bw / 2}" y="${H - 24 - h}" class="val">${d.done}</text>` : ''}
        <text x="${x + bw / 2}" y="${H - 3}" class="lbl">${label}</text>
      </g>`;
  }).join('');

  let bestText;
  if (!best.ready) bestText = '<span class="muted">7 günlük data yığılandan sonra görünəcək</span>';
  else if (!best.weekday) bestText = '<span class="muted">Hələ tamamlanmış iş yoxdur</span>';
  else bestText = esc(D.WEEKDAYS[best.weekday - 1]);

  return `
    <header class="page-head compact"><div><p class="eyebrow">Statistika</p><h1>Məhsuldarlıq</h1></div>
      <div class="seg small" role="group" aria-label="Dövr">
        <button data-act="stats-range" data-r="week" class="${statsRange === 'week' ? 'on' : ''}">Həftə</button>
        <button data-act="stats-range" data-r="month" class="${statsRange === 'month' ? 'on' : ''}">Ay</button>
      </div>
    </header>
    <div class="tiles">
      <div class="tile"><span class="big">${done}</span><span>tamamlanmış iş</span></div>
      <div class="tile"><span class="big">${avg}%</span><span>orta tamamlanma</span></div>
      <div class="tile wide"><span class="lbl">Ən məhsuldar gün</span><span class="best">${bestText}</span></div>
    </div>
    <section class="card chart">
      <h2>${statsRange === 'week' ? 'Son 7 gün' : 'Son 30 gün'}</h2>
      <svg viewBox="0 0 ${W} ${H}" role="img" aria-label="Gündəlik tamamlanmış işlərin qrafiki">${bars}</svg>
    </section>
    <section class="block">
      <div class="block-head"><h2>Vərdiş seriyaları</h2></div>
      ${habits.length ? `<ul class="list streaks">${habits.map((h) => {
        const s = S.streaks(h);
        return `<li class="item static"><div class="item-body"><span class="title">${esc(h.title)}</span>
          <span class="meta"><span class="m">${I.repeat}${weekdaysLabel(h.weekdays)}</span></span></div>
          <div class="streak"><b>${s.current}</b><small>cari</small></div>
          <div class="streak rec"><b>${s.best}</b><small>rekord</small></div></li>`;
      }).join('')}</ul>` : '<p class="hint pad">Vərdiş əlavə edəndə seriyalar burada görünəcək.</p>'}
    </section>`;
}

// ---------- Profil ----------
function syncText() {
  const st = Sync.status;
  const time = st.last ? new Date(st.last).toLocaleTimeString('az', { hour: '2-digit', minute: '2-digit' }) : null;
  const pending = S.dirtyCount();
  switch (st.state) {
    case 'syncing': return 'Sinxronlaşdırılır…';
    case 'ok': return pending ? `${pending} dəyişiklik göndərilir…` : `Sinxronlaşdırılıb${time ? ` · ${time}` : ''}`;
    case 'offline': return `Oflayn${pending ? ` · ${pending} dəyişiklik gözləyir` : ''}`;
    case 'auth': return 'Sessiyanın vaxtı bitib — yenidən daxil olun';
    case 'error': return `Xəta: ${st.error || 'naməlum'}`;
    default: return pending ? `${pending} dəyişiklik gözləyir` : 'Gözləyir';
  }
}

function viewProfile() {
  const s = Sync.getSession();
  const set = S.state.settings;
  const perm = N.permission();
  const permText = {
    granted: N.pushReady() ? 'Aktivdir' : 'Aktivdir (tətbiq açıq olanda)',
    denied: 'Bloklanıb — brauzer ayarlarından icazə verin',
    default: 'Aktiv deyil',
    unsupported: N.isIOS && !N.isStandalone() ? 'Əvvəlcə ana ekrana əlavə edin' : 'Bu brauzer dəstəkləmir',
  }[perm];
  const hours = [0, 1, 2, 3, 4, 5];
  const email = s?.user?.email || '';
  const initial = (email[0] || 'G').toUpperCase();

  return `
    <header class="page-head compact"><div><p class="eyebrow">Profil</p><h1>Ayarlar</h1></div></header>

    <section class="card account">
      <div class="avatar" aria-hidden="true">${esc(initial)}</div>
      <div class="grow">
        <b>${s ? esc(email || 'Hesab') : 'Lokal rejim'}</b>
        <span class="muted">${s ? esc(syncText()) : 'Data yalnız bu cihazda saxlanılır'}</span>
      </div>
      ${s ? '<button class="btn ghost sm" data-act="sync-now">Sinxronlaşdır</button>' : ''}
    </section>

    <section class="card">
      <h2>Gün</h2>
      <label class="row">
        <span>Günün bitmə saatı<small>Bu saata qədər edilən işlər əvvəlki günə yazılır</small></span>
        <select data-setting="day_start_hour">
          ${hours.map((h) => `<option value="${h}" ${set.day_start_hour === h ? 'selected' : ''}>${String(h).padStart(2, '0')}:00</option>`).join('')}
        </select>
      </label>
      <div class="row"><span>Saat qurşağı</span><span class="muted">${esc(set.timezone)}</span></div>
    </section>

    <section class="card">
      <h2>Bildirişlər</h2>
      <div class="row">
        <span>Status<small>${esc(permText)}</small></span>
        ${perm !== 'granted' && perm !== 'denied' ? '<button class="btn primary sm" data-act="notif-enable">Aktiv et</button>' : ''}
      </div>
      <label class="row">
        <span>Səhər plan xatırlatması<small>Hər gün seçdiyiniz saatda</small></span>
        <span class="inline">
          <input type="time" data-setting="morning_time" value="${set.morning_time || '09:00'}" ${set.morning_time ? '' : 'disabled'} aria-label="Xatırlatma saatı">
          <input type="checkbox" class="switch" data-setting="morning_on" ${set.morning_time ? 'checked' : ''} aria-label="Səhər xatırlatmasını aç/bağla">
        </span>
      </label>
      ${N.isIOS && !N.isStandalone() ? '<p class="hint">iPhone-da bildirişlər yalnız tətbiq ana ekrana əlavə olunanda işləyir (iOS 16.4+).</p>' : ''}
    </section>

    ${!N.isStandalone() ? `
    <section class="card">
      <h2>Tətbiq kimi quraşdır</h2>
      ${deferredInstall
        ? '<div class="row"><span>Ana ekrana əlavə et<small>İnternetsiz də açılır</small></span><button class="btn primary sm" data-act="install">Quraşdır</button></div>'
        : N.isIOS
          ? '<p class="hint">Safari-də <b>Paylaş</b> düyməsinə, sonra <b>“Ana ekrana əlavə et”</b> seçiminə basın.</p>'
          : '<p class="hint">Brauzer menyusundan <b>“Tətbiqi quraşdır”</b> və ya <b>“Ana ekrana əlavə et”</b> seçin.</p>'}
    </section>` : ''}

    <section class="card">
      <h2>Məlumatlar</h2>
      <div class="row"><span>İxrac et<small>Bütün tapşırıq və vərdişlər</small></span>
        <span class="inline"><button class="btn ghost sm" data-act="export-json">JSON</button><button class="btn ghost sm" data-act="export-csv">CSV</button></span>
      </div>
    </section>

    <section class="card">
      <h2>Hesab</h2>
      ${s ? `
        <div class="row"><span>Hesabdan çıx</span><button class="btn ghost sm" data-act="logout">Çıxış</button></div>
        <div class="row"><span>Hesabı sil<small>Bütün data birdəfəlik silinir</small></span><button class="btn danger sm" data-act="delete-account">Sil</button></div>`
      : `<div class="row"><span>Bütün datanı sil<small>Bu cihazdakı bütün qeydlər silinir</small></span><button class="btn danger sm" data-act="wipe-local">Sil</button></div>
         ${!Sync.enabled ? '<p class="hint">Hesab və cihazlar arası sinxronizasiya üçün <code>js/config.js</code> faylında Supabase məlumatlarını doldurun.</p>' : ''}`}
    </section>

    <p class="version">Günüm v${VERSION}</p>`;
}

// =====================================================================
// Hadisələr
// =====================================================================
const actions = {
  'toggle-task': ({ id }, el) => { pulse(el); S.toggleTask(id); },
  'toggle-habit': ({ id, day }, el) => { pulse(el); S.toggleHabit(id, day); },
  'edit-task': ({ id }) => openEditor({ kind: 'task', id }),
  'edit-habit': ({ id }) => openEditor({ kind: 'habit', id }),
  'to-today': ({ id }) => { S.updateTask(id, { due_date: S.todayKey() }); toast('Bu günə əlavə edildi'); },
  fab: () => openEditor({ kind: 'task', date: view === 'calendar' && calSel >= S.todayKey() ? calSel : S.todayKey() }),
  suggest: ({ i }) => {
    const s = SUGGESTIONS[+i];
    if (s.kind === 'habit') S.addHabit({ title: s.title });
    else S.addTask({ title: s.title, due_date: S.todayKey() });
    toast(`“${s.title}” əlavə edildi`);
  },
  'cal-mode': ({ mode }) => { calMode = mode; calMonth = firstOfMonth(calSel); render(); },
  'cal-prev': () => calStep(-1),
  'cal-next': () => calStep(1),
  'cal-today': () => { calSel = S.todayKey(); calMonth = firstOfMonth(calSel); render(); },
  'cal-day': ({ day }) => {
    calSel = day;
    if (calMode === 'month' && D.parse(day).getMonth() !== calMonth.getMonth()) calMonth = firstOfMonth(day);
    render();
  },
  'cal-add': () => openEditor({ kind: 'task', date: calSel }),
  'stats-range': ({ r }) => { statsRange = r; render(); },
  'sync-now': () => Sync.sync(),
  'notif-enable': async () => {
    const res = await N.enable();
    toast(res.msg, { ms: 5000 });
    render();
  },
  install: async () => {
    if (!deferredInstall) return;
    deferredInstall.prompt();
    await deferredInstall.userChoice.catch(() => {});
    deferredInstall = null;
    render();
  },
  'export-json': () => download(`gunum-${S.todayKey()}.json`, S.exportJSON(), 'application/json'),
  'export-csv': () => download(`gunum-${S.todayKey()}.csv`, S.exportCSV(), 'text/csv;charset=utf-8'),
  logout: async () => {
    const pending = S.dirtyCount();
    const ok = await ask(
      pending
        ? `${pending} dəyişiklik hələ buluda göndərilməyib və çıxışdan sonra itəcək. Yenə də çıxılsın?`
        : 'Hesabdan çıxılsın? Bu cihazdakı data təmizlənəcək, buludda qalacaq.',
      'Çıx', !!pending,
    );
    if (!ok) return;
    await N.disablePush();
    await Sync.signOut();
    renderAuth();
  },
  'delete-account': async () => {
    if (!navigator.onLine) { toast('Hesabı silmək üçün internet lazımdır'); return; }
    const ok = await ask('Hesab və bütün data (tapşırıqlar, vərdişlər, statistika) birdəfəlik silinəcək. Bunu geri qaytarmaq mümkün deyil.', 'Hesabı sil', true);
    if (!ok) return;
    try {
      await N.disablePush();
      await Sync.deleteAccount();
      renderAuth();
      toast('Hesab silindi');
    } catch (e) {
      toast(`Silinmədi: ${e.message}`, { ms: 5000 });
    }
  },
  'wipe-local': async () => {
    const ok = await ask('Bu cihazdakı bütün tapşırıq, vərdiş və statistika silinəcək. Geri qaytarmaq mümkün deyil.', 'Hamısını sil', true);
    if (!ok) return;
    const { clearAll } = await import('./db.js');
    await clearAll();
    await S.load();
    toast('Data silindi');
  },
};

function onClick(e) {
  const el = e.target.closest('[data-act]');
  if (!el || el.disabled) return;
  actions[el.dataset.act]?.(el.dataset, el);
}

function onChange(e) {
  const el = e.target.closest('[data-setting]');
  if (!el) return;
  const key = el.dataset.setting;
  if (key === 'day_start_hour') {
    S.saveSettings({ day_start_hour: Number(el.value) }).then(checkDayChange);
  } else if (key === 'morning_on') {
    S.saveSettings({ morning_time: el.checked ? ($('[data-setting="morning_time"]')?.value || '09:00') : null });
    if (el.checked && N.permission() === 'default') actions['notif-enable']();
  } else if (key === 'morning_time' && el.value) {
    S.saveSettings({ morning_time: el.value });
  }
}

function calStep(dir) {
  if (calMode === 'month') {
    calMonth = new Date(calMonth.getFullYear(), calMonth.getMonth() + dir, 1);
    const today = S.todayKey();
    calSel = firstOfMonth(today).getTime() === calMonth.getTime() ? today : D.keyOf(calMonth);
  } else {
    calSel = D.addDays(calSel, 7 * dir);
    calMonth = firstOfMonth(calSel);
  }
  render();
}

function pulse(el) {
  el.classList.remove('pop');
  void el.offsetWidth;
  el.classList.add('pop');
  navigator.vibrate?.(8);
}

function download(name, text, type) {
  const url = URL.createObjectURL(new Blob([text], { type }));
  const a = Object.assign(document.createElement('a'), { href: url, download: name });
  document.body.append(a);
  a.click();
  a.remove();
  setTimeout(() => URL.revokeObjectURL(url), 2000);
}

// =====================================================================
// Pəncərələr (sheet, təsdiq, icmal)
// =====================================================================
let lastFocus = null;

function openSheet(html, { label, onClose } = {}) {
  const root = $('#sheet-root') || document.body.appendChild(Object.assign(document.createElement('div'), { id: 'sheet-root' }));
  lastFocus = document.activeElement;
  root.innerHTML = `<div class="backdrop" data-close></div><div class="sheet" role="dialog" aria-modal="true" aria-label="${esc(label || '')}"><div class="grab" aria-hidden="true"></div>${html}</div>`;
  document.body.classList.add('locked');
  const sheet = $('.sheet', root);
  const close = () => {
    root.innerHTML = '';
    document.body.classList.remove('locked');
    document.removeEventListener('keydown', onKey);
    onClose?.();
    lastFocus?.focus?.();
  };
  const onKey = (e) => { if (e.key === 'Escape') close(); };
  document.addEventListener('keydown', onKey);
  $('.backdrop', root).addEventListener('click', close);
  requestAnimationFrame(() => sheet.classList.add('in'));
  return { sheet, close };
}

function ask(message, okLabel = 'Bəli', danger = false) {
  return new Promise((resolve) => {
    let answered = false;
    const { sheet, close } = openSheet(`
      <p class="ask">${esc(message)}</p>
      <div class="sheet-actions">
        <button class="btn ghost" data-no>Ləğv et</button>
        <button class="btn ${danger ? 'danger' : 'primary'}" data-yes>${esc(okLabel)}</button>
      </div>`, { label: 'Təsdiq', onClose: () => { if (!answered) resolve(false); } });
    $('[data-yes]', sheet).addEventListener('click', () => { answered = true; close(); resolve(true); });
    $('[data-no]', sheet).addEventListener('click', () => { answered = true; close(); resolve(false); });
    $('[data-yes]', sheet).focus();
  });
}

function openEditor({ kind = 'task', id = null, date = null } = {}) {
  const isNew = !id;
  const t = kind === 'task' && id ? S.state.tasks.get(id) : null;
  const h = kind === 'habit' && id ? S.state.habits.get(id) : null;
  const today = S.todayKey();
  const tomorrow = D.addDays(today, 1);
  let dueDate = t ? t.due_date : (date || today);
  let wds = h ? [...h.weekdays] : [1, 2, 3, 4, 5, 6, 7];

  const { sheet, close } = openSheet(`
    <form class="editor kind-${kind}" novalidate>
      ${isNew
        ? `<div class="seg" role="group" aria-label="Növ">
            <button type="button" data-kind="task" class="${kind === 'task' ? 'on' : ''}">Tapşırıq</button>
            <button type="button" data-kind="habit" class="${kind === 'habit' ? 'on' : ''}">Vərdiş</button>
          </div>`
        : `<h3>${kind === 'task' ? 'Tapşırığı redaktə et' : 'Vərdişi redaktə et'}</h3>`}
      <input class="title-input" name="title" maxlength="200" autocomplete="off" enterkeyhint="done"
        placeholder="${kind === 'task' ? 'Nə etmək lazımdır?' : 'Hansı vərdişi qurmaq istəyirsən?'}" aria-label="Ad"
        value="${esc(t?.title || h?.title || '')}">
      <p class="err" hidden></p>

      <div class="fields only-task">
        <div class="field">
          <span class="flabel">Tarix</span>
          <div class="chips date-chips">
            <button type="button" class="chip" data-date="${today}">Bu gün</button>
            <button type="button" class="chip" data-date="${tomorrow}">Sabah</button>
            <button type="button" class="chip" data-date="">Tarixsiz</button>
            <input type="date" name="due_date" class="chip-input" aria-label="Tarix seç" value="${dueDate || ''}">
          </div>
        </div>
        <div class="field two">
          <label><span class="flabel">Saat</span><input type="time" name="due_time" value="${t?.due_time || ''}"></label>
          <div><span class="flabel">Prioritet</span>
            <div class="seg small" role="group" aria-label="Prioritet">
              <button type="button" data-prio="normal" class="${t?.priority !== 'high' ? 'on' : ''}">Adi</button>
              <button type="button" data-prio="high" class="${t?.priority === 'high' ? 'on' : ''}">Vacib</button>
            </div>
          </div>
        </div>
        <label class="check-row"><input type="checkbox" name="remind" ${t?.remind ? 'checked' : ''} ${t?.due_time ? '' : 'disabled'}>
          <span>Vaxtı çatanda xatırlat</span></label>
      </div>

      <div class="fields only-habit">
        <div class="field">
          <span class="flabel">Hansı günlər</span>
          <div class="wd-row" role="group" aria-label="Həftə günləri">
            ${D.WEEKDAYS_SHORT.map((w, i) => `<button type="button" class="wd-btn" data-wd="${i + 1}" aria-pressed="false" title="${D.WEEKDAYS[i]}">${w}</button>`).join('')}
          </div>
          <div class="chips quick">
            <button type="button" class="chip" data-wds="1,2,3,4,5,6,7">Hər gün</button>
            <button type="button" class="chip" data-wds="1,2,3,4,5">İş günləri</button>
            <button type="button" class="chip" data-wds="6,7">Həftəsonu</button>
          </div>
        </div>
        <label class="field"><span class="flabel">Xatırlatma saatı (istəyə bağlı)</span><input type="time" name="remind_time" value="${h?.remind_time || ''}"></label>
      </div>

      <div class="sheet-actions">
        ${!isNew ? `<button type="button" class="btn ghost danger-text" data-del>${kind === 'task' ? 'Sil' : 'Vərdişi sil'}</button>` : ''}
        <button type="submit" class="btn primary">${isNew ? 'Əlavə et' : 'Yadda saxla'}</button>
      </div>
    </form>`, { label: isNew ? 'Yeni əlavə et' : 'Redaktə et' });

  const form = $('form', sheet);
  const F = form.elements;
  const title = F.title;
  const err = $('.err', form);
  let curKind = kind;
  let prio = t?.priority || 'normal';

  const syncDate = () => {
    F.due_date.value = dueDate || '';
    sheet.querySelectorAll('[data-date]').forEach((b) => b.classList.toggle('on', b.dataset.date === (dueDate || '')));
  };
  const syncWds = () => {
    sheet.querySelectorAll('[data-wd]').forEach((b) => {
      const on = wds.includes(+b.dataset.wd);
      b.classList.toggle('on', on);
      b.setAttribute('aria-pressed', on);
    });
    sheet.querySelectorAll('[data-wds]').forEach((b) => b.classList.toggle('on', b.dataset.wds === [...wds].sort().join(',')));
  };
  syncDate();
  syncWds();

  form.addEventListener('click', (e) => {
    const b = e.target.closest('button');
    if (!b) return;
    if (b.dataset.kind) {
      curKind = b.dataset.kind;
      form.className = `editor kind-${curKind}`;
      sheet.querySelectorAll('[data-kind]').forEach((x) => x.classList.toggle('on', x === b));
      title.placeholder = curKind === 'task' ? 'Nə etmək lazımdır?' : 'Hansı vərdişi qurmaq istəyirsən?';
      title.focus();
    } else if ('date' in b.dataset) {
      dueDate = b.dataset.date || null;
      syncDate();
    } else if (b.dataset.prio) {
      prio = b.dataset.prio;
      sheet.querySelectorAll('[data-prio]').forEach((x) => x.classList.toggle('on', x === b));
    } else if (b.dataset.wd) {
      const w = +b.dataset.wd;
      wds = wds.includes(w) ? wds.filter((x) => x !== w) : [...wds, w];
      syncWds();
    } else if (b.dataset.wds) {
      wds = b.dataset.wds.split(',').map(Number);
      syncWds();
    } else if ('del' in b.dataset) {
      (async () => {
        if (curKind === 'task') {
          await S.deleteTask(id);
          close();
          toast('Tapşırıq silindi');
        } else {
          close();
          if (await ask('Vərdiş silinsin? Bu gündən görünməyəcək, keçmiş qeydləri statistikada qalacaq.', 'Sil', true)) {
            await S.archiveHabit(id);
            toast('Vərdiş silindi');
          }
        }
      })();
    }
  });

  F.due_date.addEventListener('change', () => { dueDate = F.due_date.value || null; syncDate(); });
  F.due_time.addEventListener('input', () => {
    F.remind.disabled = !F.due_time.value;
    if (!F.due_time.value) F.remind.checked = false;
  });

  form.addEventListener('submit', async (e) => {
    e.preventDefault();
    const name = title.value.trim();
    const fail = (msg) => { err.textContent = msg; err.hidden = false; title.classList.add('shake'); setTimeout(() => title.classList.remove('shake'), 400); };
    if (!name) { fail('Ad boş ola bilməz.'); title.focus(); return; }
    if (curKind === 'task') {
      const data = { title: name, due_date: dueDate, due_time: F.due_time.value || null, priority: prio, remind: F.remind.checked };
      if (isNew) await S.addTask(data); else await S.updateTask(id, data);
      if (data.remind && N.permission() === 'default') actions['notif-enable']();
    } else {
      if (!wds.length) { fail('Ən azı bir gün seçin.'); return; }
      const data = { title: name, weekdays: wds, remind_time: F.remind_time.value || null };
      if (isNew) await S.addHabit(data); else await S.updateHabit(id, data);
      if (data.remind_time && N.permission() === 'default') actions['notif-enable']();
    }
    close();
    toast(isNew ? 'Əlavə edildi' : 'Yadda saxlanıldı');
  });

  title.focus();
}

async function runCarry() {
  const ids = await S.autoCarry();
  if (!ids.length) return;
  const choice = Object.fromEntries(ids.map((id) => [id, 'today']));
  const opts = [['today', 'Bu gün'], ['inbox', 'Tarixsiz'], ['delete', 'Sil']];
  const { sheet, close } = openSheet(`
    <h3>Dünəndən qalanlar</h3>
    <p class="hint">${ids.length} tamamlanmamış iş avtomatik bu günə keçirildi. İstəsəniz başqa seçim edin.</p>
    <ul class="review">
      ${ids.map((id) => {
        const t = S.state.tasks.get(id);
        return `<li><span class="title">${esc(t.title)}${t.carry_count >= 3 ? ` <span class="tag tag-warn">${t.carry_count} dəfə daşınıb</span>` : ''}</span>
          <div class="seg small" role="group" aria-label="${esc(t.title)}">
            ${opts.map(([v, l]) => `<button type="button" data-id="${id}" data-c="${v}" class="${v === 'today' ? 'on' : ''}">${l}</button>`).join('')}
          </div></li>`;
      }).join('')}
    </ul>
    <div class="sheet-actions"><button class="btn primary" data-ok>Təsdiqlə</button></div>`, { label: 'Gün sonu icmalı' });

  sheet.addEventListener('click', async (e) => {
    const b = e.target.closest('button');
    if (!b) return;
    if (b.dataset.c) {
      choice[b.dataset.id] = b.dataset.c;
      sheet.querySelectorAll(`[data-id="${b.dataset.id}"]`).forEach((x) => x.classList.toggle('on', x === b));
    } else if ('ok' in b.dataset) {
      close();
      for (const [id, c] of Object.entries(choice)) {
        if (c === 'inbox') await S.updateTask(id, { due_date: null });
        else if (c === 'delete') await S.deleteTask(id);
      }
    }
  });
}

// ---------- toast ----------
let toastTimer = null;
function toast(msg, { action, fn, ms = 2600 } = {}) {
  const el = $('#toast');
  if (!el) return;
  el.innerHTML = `<span>${esc(msg)}</span>${action ? `<button>${esc(action)}</button>` : ''}`;
  if (action) $('button', el).addEventListener('click', () => { el.classList.remove('show'); fn?.(); });
  el.classList.add('show');
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => el.classList.remove('show'), action ? Math.max(ms, 8000) : ms);
}

// =====================================================================
// Giriş ekranı
// =====================================================================
function renderAuth(error) {
  document.body.classList.remove('locked');
  let mode = 'login';
  app.innerHTML = `
    <div class="auth">
      <div class="logo" aria-hidden="true"><img src="icons/icon.svg" alt="" width="72" height="72"></div>
      <h1>Günüm</h1>
      <p class="muted">Günün planı, vərdişlər və irəliləyiş — bir yerdə.</p>
      <form class="auth-form" novalidate>
        <div class="seg" role="group" aria-label="Rejim">
          <button type="button" data-m="login" class="on">Daxil ol</button>
          <button type="button" data-m="signup">Qeydiyyat</button>
        </div>
        <label class="field"><span class="flabel">E-poçt</span><input type="email" name="email" autocomplete="email" required></label>
        <label class="field"><span class="flabel">Şifrə</span><input type="password" name="password" autocomplete="current-password" minlength="6" required></label>
        <p class="err" ${error ? '' : 'hidden'}>${esc(error || '')}</p>
        <p class="ok" hidden></p>
        <button type="submit" class="btn primary wide">Daxil ol</button>
        <div class="or"><span>və ya</span></div>
        <button type="button" class="btn google wide" data-google>
          <svg viewBox="0 0 24 24" aria-hidden="true"><path fill="#4285F4" d="M22.5 12.3c0-.8-.1-1.5-.2-2.2H12v4.2h5.9a5 5 0 01-2.2 3.3v2.7h3.5c2.1-1.9 3.3-4.7 3.3-8z"/><path fill="#34A853" d="M12 23c3 0 5.5-1 7.2-2.7l-3.5-2.7c-1 .7-2.2 1-3.7 1-2.9 0-5.3-1.9-6.2-4.5H2.2v2.8A11 11 0 0012 23z"/><path fill="#FBBC05" d="M5.8 14.1a6.6 6.6 0 010-4.2V7.1H2.2a11 11 0 000 9.8z"/><path fill="#EA4335" d="M12 5.4c1.6 0 3.1.6 4.2 1.7l3.1-3.1A11 11 0 002.2 7.1l3.6 2.8C6.7 7.3 9.1 5.4 12 5.4z"/></svg>
          Google ilə davam et</button>
        ${!navigator.onLine ? '<p class="hint center">İlk giriş üçün internet bağlantısı lazımdır. Daxil olandan sonra tətbiq oflayn da işləyəcək.</p>' : ''}
      </form>
    </div>`;

  const form = $('.auth-form', app);
  const err = $('.err', form);
  const ok = $('.ok', form);
  const submit = $('[type=submit]', form);
  const AF = form.elements;

  form.addEventListener('click', (e) => {
    const b = e.target.closest('button');
    if (b?.dataset.m) {
      mode = b.dataset.m;
      form.querySelectorAll('[data-m]').forEach((x) => x.classList.toggle('on', x === b));
      submit.textContent = mode === 'login' ? 'Daxil ol' : 'Hesab yarat';
      AF.password.autocomplete = mode === 'login' ? 'current-password' : 'new-password';
      err.hidden = true;
      ok.hidden = true;
    } else if (b && 'google' in b.dataset) {
      if (!navigator.onLine) { err.textContent = 'İnternet bağlantısı yoxdur.'; err.hidden = false; return; }
      Sync.signInWithGoogle();
    }
  });

  form.addEventListener('submit', async (e) => {
    e.preventDefault();
    err.hidden = true;
    ok.hidden = true;
    const email = AF.email.value.trim();
    const password = AF.password.value;
    if (!/^\S+@\S+\.\S+$/.test(email)) { err.textContent = 'E-poçt ünvanı düzgün deyil.'; err.hidden = false; return; }
    if (password.length < 6) { err.textContent = 'Şifrə ən azı 6 simvol olmalıdır.'; err.hidden = false; return; }
    submit.disabled = true;
    try {
      if (mode === 'login') {
        await Sync.signIn(email, password);
      } else if ((await Sync.signUp(email, password)) === 'confirm') {
        ok.textContent = 'Təsdiq linki e-poçtunuza göndərildi. Linkə keçəndən sonra avtomatik daxil olacaqsınız.';
        ok.hidden = false;
        submit.disabled = false;
        return;
      }
      await Sync.afterLogin();
      start();
    } catch (ex) {
      err.textContent = ex.message;
      err.hidden = false;
      submit.disabled = false;
    }
  });
}

// =====================================================================
// Service Worker
// =====================================================================
function registerSW() {
  if (!('serviceWorker' in navigator)) return;
  addEventListener('beforeinstallprompt', (e) => {
    e.preventDefault();
    deferredInstall = e;
    if (view === 'profile') render();
  });
  navigator.serviceWorker.register('./sw.js').then((reg) => {
    reg.addEventListener('updatefound', () => {
      const nw = reg.installing;
      nw?.addEventListener('statechange', () => {
        if (nw.state === 'installed' && navigator.serviceWorker.controller) {
          toast('Yeni versiya hazırdır', { action: 'Yenilə', fn: () => nw.postMessage('skipWaiting') });
        }
      });
    });
  }).catch((e) => console.warn('[sw]', e));
  let reloading = false;
  navigator.serviceWorker.addEventListener('controllerchange', () => {
    if (!hadController || reloading) return;
    reloading = true;
    location.reload();
  });
}

boot().catch((e) => {
  console.error(e);
  app.innerHTML = `<div class="auth"><h1>Xəta baş verdi</h1><p class="muted">${esc(e.message)}</p><button class="btn primary" onclick="location.reload()">Yenidən yüklə</button></div>`;
});
