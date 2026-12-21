-- =====================================================================
-- Günüm — bildiriş cron-u
-- send-reminders funksiyasını hər dəqiqə çağırır.
-- Əvvəlcə: Database → Extensions bölməsindən "pg_cron" və "pg_net" aktiv edin.
-- Aşağıdakı iki dəyəri öz məlumatlarınızla əvəz edin:
--   <PROJECT_REF>  → layihənin ref-i (URL-dəki https://<PROJECT_REF>.supabase.co)
--   <CRON_SECRET>  → `supabase secrets set CRON_SECRET=...` ilə təyin etdiyiniz gizli söz
-- =====================================================================

select cron.unschedule('gunum-reminders')
where exists (select 1 from cron.job where jobname = 'gunum-reminders');

select cron.schedule(
  'gunum-reminders',
  '* * * * *',
  $$
  select net.http_post(
    url     := 'https://<PROJECT_REF>.supabase.co/functions/v1/send-reminders',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'Authorization', 'Bearer <CRON_SECRET>'
    ),
    body    := '{}'::jsonb
  );
  $$
);
