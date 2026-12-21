// Günüm — vaxtı çatan xatırlatmaları Web Push ilə göndərir.
// pg_cron hər dəqiqə çağırır (supabase/cron.sql). Hər istifadəçinin öz saat qurşağına görə işləyir.
//
// Lazım olan secrets:
//   VAPID_PUBLIC_KEY, VAPID_PRIVATE_KEY, VAPID_SUBJECT (məs. mailto:siz@example.com), CRON_SECRET
// SUPABASE_URL və SUPABASE_SERVICE_ROLE_KEY Supabase tərəfindən avtomatik verilir.

import webpush from "npm:web-push@3.6.7";
import { createClient } from "npm:@supabase/supabase-js@2";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const CRON_SECRET = Deno.env.get("CRON_SECRET") ?? "";

webpush.setVapidDetails(
  Deno.env.get("VAPID_SUBJECT") ?? "mailto:admin@example.com",
  Deno.env.get("VAPID_PUBLIC_KEY")!,
  Deno.env.get("VAPID_PRIVATE_KEY")!,
);

const db = createClient(SUPABASE_URL, SERVICE_KEY, { auth: { persistSession: false } });

// Cron gecikə bilər: vaxtı son 10 dəqiqədə çatmış, hələ göndərilməmiş xatırlatmalar göndərilir.
const WINDOW_MIN = 10;
const WEEKDAYS = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"];

function safeTz(tz: string | null | undefined) {
  try {
    new Intl.DateTimeFormat("en", { timeZone: tz ?? "Asia/Baku" });
    return tz ?? "Asia/Baku";
  } catch {
    return "Asia/Baku";
  }
}

function localNow(tz: string) {
  const f = new Intl.DateTimeFormat("en-CA", {
    timeZone: tz, year: "numeric", month: "2-digit", day: "2-digit",
    hour: "2-digit", minute: "2-digit", hourCycle: "h23", weekday: "short",
  });
  const p = Object.fromEntries(f.formatToParts(new Date()).map((x) => [x.type, x.value]));
  return {
    date: `${p.year}-${p.month}-${p.day}`,
    hm: `${p.hour}:${p.minute}`,
    wd: WEEKDAYS.indexOf(p.weekday) + 1,
  };
}

const toMin = (hm: string) => {
  const [h, m] = hm.split(":").map(Number);
  return h * 60 + m;
};

const isDue = (time: string | null, nowHm: string) => {
  if (!time) return false;
  const diff = toMin(nowHm) - toMin(time);
  return diff >= 0 && diff < WINDOW_MIN;
};

type Msg = { key: string; title: string; body: string };
type Sub = { endpoint: string; p256dh: string; auth: string; user_id: string };

Deno.serve(async (req) => {
  if (!CRON_SECRET || req.headers.get("Authorization") !== `Bearer ${CRON_SECRET}`) {
    return new Response("unauthorized", { status: 401 });
  }

  const { data: subs, error } = await db.from("push_subscriptions").select("endpoint,p256dh,auth,user_id");
  if (error) return Response.json({ error: error.message }, { status: 500 });

  const byUser = new Map<string, Sub[]>();
  for (const s of (subs ?? []) as Sub[]) {
    if (!byUser.has(s.user_id)) byUser.set(s.user_id, []);
    byUser.get(s.user_id)!.push(s);
  }
  if (!byUser.size) return Response.json({ ok: true, sent: 0 });

  const { data: profiles } = await db
    .from("profiles").select("user_id,timezone,morning_time").in("user_id", [...byUser.keys()]);

  let sent = 0;
  for (const [uid, userSubs] of byUser) {
    const prof = profiles?.find((p) => p.user_id === uid);
    const now = localNow(safeTz(prof?.timezone));
    const msgs: Msg[] = [];

    // Tapşırıqlar
    const { data: tasks } = await db.from("tasks")
      .select("id,title,due_time,priority")
      .eq("user_id", uid).eq("due_date", now.date).eq("remind", true)
      .is("done_at", null).is("deleted_at", null).not("due_time", "is", null);
    for (const t of tasks ?? []) {
      if (isDue(t.due_time, now.hm)) {
        msgs.push({
          key: `task-${t.id}-${now.date}`,
          title: t.title,
          body: t.priority === "high" ? "Vacib tapşırıq vaxtıdır" : "Tapşırıq vaxtıdır",
        });
      }
    }

    // Vərdişlər
    const { data: habits } = await db.from("habits")
      .select("id,title,remind_time,archived_at")
      .eq("user_id", uid).is("deleted_at", null).not("remind_time", "is", null)
      .lte("start_date", now.date).contains("weekdays", [now.wd]);
    const dueHabits = (habits ?? []).filter((h) =>
      (!h.archived_at || now.date < h.archived_at) && isDue(h.remind_time, now.hm)
    );
    if (dueHabits.length) {
      const { data: logs } = await db.from("habit_logs")
        .select("habit_id").eq("user_id", uid).eq("day", now.date).eq("done", true).is("deleted_at", null);
      const done = new Set((logs ?? []).map((l) => l.habit_id));
      for (const h of dueHabits) {
        if (!done.has(h.id)) msgs.push({ key: `habit-${h.id}-${now.date}`, title: h.title, body: "Vərdiş vaxtıdır" });
      }
    }

    // Səhər plan xatırlatması
    if (prof?.morning_time && isDue(prof.morning_time, now.hm)) {
      const { count } = await db.from("tasks").select("id", { count: "exact", head: true })
        .eq("user_id", uid).eq("due_date", now.date).is("deleted_at", null);
      msgs.push({
        key: `morning-${now.date}`,
        title: "Günün planı",
        body: count ? `Bu gün ${count} tapşırıq planlanıb. Uğurlar!` : "Bu gün üçün hələ plan yoxdur. Günü planlamağa nə deyirsiniz?",
      });
    }

    for (const m of msgs) {
      // Hər bildiriş yalnız bir dəfə: açar artıq varsa keç.
      const { data: inserted } = await db.from("sent_notifications")
        .upsert({ key: `${uid}:${m.key}` }, { onConflict: "key", ignoreDuplicates: true })
        .select("key");
      if (!inserted?.length) continue;

      const payload = JSON.stringify({ title: m.title, body: m.body, tag: m.key, url: "./#/today" });
      for (const s of userSubs) {
        try {
          await webpush.sendNotification({ endpoint: s.endpoint, keys: { p256dh: s.p256dh, auth: s.auth } }, payload, { TTL: 3600 });
          sent++;
        } catch (e) {
          const code = (e as { statusCode?: number }).statusCode;
          if (code === 404 || code === 410) await db.from("push_subscriptions").delete().eq("endpoint", s.endpoint);
          else console.error("push error", code, (e as Error).message);
        }
      }
    }
  }

  // Köhnə qeydləri təmizlə (təxminən saatda bir)
  if (new Date().getUTCMinutes() === 0) {
    await db.from("sent_notifications").delete().lt("created_at", new Date(Date.now() - 3 * 864e5).toISOString());
  }

  return Response.json({ ok: true, sent });
});
