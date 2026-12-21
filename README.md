# Günüm

Gündəlik tapşırıqlar, vərdişlər və irəliləyiş üçün **Progressive Web App**. Telefonun ana ekranına tətbiq kimi əlavə olunur, internetsiz işləyir, internet qayıdanda cihazlar arasında sinxronlaşır.

- **Bu gün** — günün tamamlanma faizi (dairəvi və xətti), tapşırıqlar, vərdişlər, tarixsiz siyahı
- **Təqvim** — həftəlik/aylıq görünüş, gələcəyə plan, keçmiş günlərin tarixçəsi, rəngli nöqtələr
- **Statistika** — həftəlik/aylıq qrafik, ən məhsuldar gün, hər vərdiş üçün cari və rekord seriya
- **Profil** — günün bitmə saatı, səhər plan xatırlatması, bildirişlər, JSON/CSV ixrac, çıxış, hesabın silinməsi

Heç bir framework və ya build addımı yoxdur: təmiz HTML, CSS və JavaScript modulları.

---

## Tez başlanğıc (VS Code)

1. Reponu klonlayın və VS Code-da açın:
   ```bash
   git clone https://github.com/ssadigli/gunum.git
   code gunum
   ```
2. VS Code tövsiyə olunan **Live Server** genişlənməsini təklif edəcək — quraşdırın.
3. `index.html` faylına sağ klik → **Open with Live Server**. Tətbiq `http://127.0.0.1:5500` ünvanında açılır.

Live Server istəmirsinizsə, terminalda: `npm start` (Node.js lazımdır).

> Service Worker yalnız `localhost` və ya `https` üzərində işləyir. Faylı birbaşa `file://` ilə açmayın.

Supabase qurulmadan tətbiq **lokal rejimdə** işləyir: hesab yoxdur, data yalnız həmin brauzerdə saxlanılır. Bu, sınaq üçün kifayətdir.

---

## Fayl strukturu

```
index.html              Tətbiqin qabığı
manifest.webmanifest    PWA manifesti (ad, ikonlar, rənglər)
sw.js                   Service Worker: oflayn keş, push bildirişləri
css/app.css             Dizayn (açıq və tünd tema)
js/app.js               İnterfeys: ekranlar, formalar, hadisələr
js/store.js             Məntiq: tapşırıq, vərdiş, faiz, seriya, gün sonu
js/db.js                IndexedDB köməkçisi
js/sync.js              Supabase: giriş və sinxronizasiya
js/notify.js            Bildirişlər (push + lokal)
js/dates.js             Tarix köməkçiləri (Azərbaycan dilində)
js/config.js            Supabase və VAPID açarları
icons/                  Tətbiq ikonları
supabase/schema.sql     Cədvəllər, RLS, triggerlər
supabase/cron.sql       Bildiriş cron-u
supabase/functions/send-reminders/   Push göndərən Edge Function
```

---

## Supabase qurulması (hesab + sinxronizasiya)

1. [supabase.com](https://supabase.com)-da yeni layihə yaradın.
2. **SQL Editor** → `supabase/schema.sql` faylının məzmununu yapışdırın → **Run**.
3. **Project Settings → API** bölməsindən `Project URL` və `anon public` açarını götürüb `js/config.js` faylına yazın:
   ```js
   SUPABASE_URL: 'https://xxxx.supabase.co',
   SUPABASE_ANON_KEY: 'eyJhbGciOi...',
   ```
4. **Authentication → URL Configuration**:
   - **Site URL**: tətbiqin ünvanı, məs. `https://ssadigli.github.io/gunum/`
   - **Redirect URLs**: həmin ünvan və lokal test üçün `http://127.0.0.1:5500/`
5. E-poçtla qeydiyyat standart olaraq aktivdir. Təsdiq məktubu istəmirsinizsə: **Authentication → Providers → Email → Confirm email** söndürün.

### Google ilə giriş

1. [Google Cloud Console](https://console.cloud.google.com/apis/credentials) → **OAuth client ID** (Web application) yaradın.
2. **Authorized redirect URIs**: `https://<PROJECT_REF>.supabase.co/auth/v1/callback`
3. Client ID və Secret-i Supabase → **Authentication → Providers → Google** bölməsinə yazıb aktiv edin.

---

## Push bildirişləri (tətbiq bağlı olanda da)

Bu hissə istəyə bağlıdır. Qurulmasa, bildirişlər yalnız tətbiq açıq olanda gəlir.

1. VAPID açarları yaradın:
   ```bash
   npx web-push generate-vapid-keys
   ```
   **Public Key**-i `js/config.js` → `VAPID_PUBLIC_KEY` sahəsinə yazın.
2. [Supabase CLI](https://supabase.com/docs/guides/cli) ilə funksiyanı yerləşdirin:
   ```bash
   supabase login
   supabase link --project-ref <PROJECT_REF>
   supabase secrets set VAPID_PUBLIC_KEY=... VAPID_PRIVATE_KEY=... VAPID_SUBJECT=mailto:siz@example.com CRON_SECRET=<uzun-təsadüfi-söz>
   supabase functions deploy send-reminders --no-verify-jwt
   ```
3. **Database → Extensions** bölməsində `pg_cron` və `pg_net` aktiv edin.
4. `supabase/cron.sql` faylında `<PROJECT_REF>` və `<CRON_SECRET>` dəyərlərini əvəz edib SQL Editor-da işə salın.

**iPhone qeydi:** iOS-da bildirişlər yalnız iOS 16.4+ versiyada və tətbiq **Safari → Paylaş → Ana ekrana əlavə et** ilə quraşdırıldıqda işləyir.

---

## GitHub Pages ilə yayımlama

1. GitHub-da repo → **Settings → Pages**.
2. **Source**: *Deploy from a branch*, **Branch**: `main`, qovluq `/ (root)` → **Save**.
3. Bir neçə dəqiqə sonra tətbiq `https://ssadigli.github.io/gunum/` ünvanında açılacaq.
4. Supabase istifadə edirsinizsə, bu ünvanı **Site URL** və **Redirect URLs** siyahısına əlavə etməyi unutmayın.

**Yeni versiya buraxanda** `sw.js` faylında `VERSION` dəyərini artırın (məs. `gunum-v1.0.1`). Bunu etməsəniz, istifadəçilər köhnə keşlənmiş faylları görə bilər. Yeni versiya hazır olanda tətbiq özü "Yenilə" təklif edir.

---

## Necə işləyir

**Gün sonu.** Günün bitmə saatı standart olaraq 00:00-dır və Profil bölməsindən dəyişdirilir (məs. 03:00 seçsəniz, gecə 02:00-da edilən iş əvvəlki günə yazılır). Tamamlanmayan tapşırıqlar növbəti açılışda avtomatik bu günə keçirilir və qısa icmal göstərilir: hər iş üçün *Bu gün*, *Tarixsiz* və ya *Sil* seçə bilərsiniz. 3 dəfə daşınan tapşırıq qırmızı işarə alır.

**Faiz.** Həmin günün tapşırıqları və həmin günə planlanmış vərdişlər bərabər çəkidə hesablanır.

**Seriya.** Yalnız vərdişin planlandığı günlər hesaba düşür; plana düşməyən günlər seriyanı qırmır. Bu gün hələ bitmədiyi üçün edilməmiş vərdiş seriyanı qırmır.

**Oflayn və sinxronizasiya.** Hər dəyişiklik əvvəlcə cihazdakı IndexedDB-yə yazılır və göndərilməmiş kimi işarələnir. İnternet olanda dəyişikliklər Supabase-ə göndərilir, digər cihazlardakı dəyişikliklər çəkilir. Eyni qeyd iki cihazda oflayn dəyişdirilibsə, daha gec dəyişdirilmiş versiya qalır. Silinən qeydlər dərhal silinmir, yalnız işarələnir ki, digər cihazlar da silinməni görsün.

**Vərdişi silmək** onu bu gündən gizlədir, amma keçmiş günlərin statistikası dəyişmir.

---

## Lisenziya

MIT
