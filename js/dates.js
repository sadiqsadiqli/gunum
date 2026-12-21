// Tarix köməkçiləri. Bütün günlər "YYYY-MM-DD" açarı ilə, cihazın yerli vaxtına görə saxlanılır.

export const MONTHS = ['Yanvar', 'Fevral', 'Mart', 'Aprel', 'May', 'İyun', 'İyul', 'Avqust', 'Sentyabr', 'Oktyabr', 'Noyabr', 'Dekabr'];
// ISO həftə günü: 1 = bazar ertəsi ... 7 = bazar
export const WEEKDAYS = ['Bazar ertəsi', 'Çərşənbə axşamı', 'Çərşənbə', 'Cümə axşamı', 'Cümə', 'Şənbə', 'Bazar'];
export const WEEKDAYS_SHORT = ['B.e', 'Ç.a', 'Ç', 'C.a', 'C', 'Ş', 'B'];

const pad = (n) => String(n).padStart(2, '0');

export function keyOf(d) {
  return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`;
}

export function parse(key) {
  const [y, m, d] = key.split('-').map(Number);
  return new Date(y, m - 1, d);
}

export function addDays(key, n) {
  const d = parse(key);
  d.setDate(d.getDate() + n);
  return keyOf(d);
}

export function isoWeekday(key) {
  const g = parse(key).getDay();
  return g === 0 ? 7 : g;
}

/** b - a, günlərlə */
export function diffDays(a, b) {
  return Math.round((parse(b) - parse(a)) / 864e5);
}

/**
 * Məntiqi "bu gün". Günün bitmə saatı 04:00-dırsa, gecə 01:30-da hələ dünən sayılır.
 */
export function today(dayStartHour = 0) {
  return keyOf(new Date(Date.now() - dayStartHour * 3600e3));
}

export function longLabel(key) {
  const d = parse(key);
  return `${d.getDate()} ${MONTHS[d.getMonth()].toLocaleLowerCase('az')}, ${WEEKDAYS[isoWeekday(key) - 1].toLocaleLowerCase('az')}`;
}

export function shortLabel(key) {
  const d = parse(key);
  return `${d.getDate()} ${MONTHS[d.getMonth()].toLocaleLowerCase('az')}`;
}
