// Supabase layihənizin məlumatlarını bura yazın (README-də "Supabase qurulması" bölməsinə baxın).
// Sahələr boş qalsa, tətbiq "lokal rejim"də işləyir: data yalnız bu cihazda saxlanılır, hesab və sinxronizasiya olmur.
// Anon açarı ictimai açardır, brauzer kodunda saxlanması normaldır. service_role açarını HEÇ VAXT bura yazmayın.

export const CONFIG = {
  SUPABASE_URL: '',       // məs.: 'https://abcdxyz.supabase.co'
  SUPABASE_ANON_KEY: '',  // Project Settings → API → anon public
  VAPID_PUBLIC_KEY: '',   // `npx web-push generate-vapid-keys` əmrinin verdiyi Public Key
};
