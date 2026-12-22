// Tarix köməkçiləri. Günlər "YYYY-MM-DD" açarı ilə, telefonun yerli vaxtına görə saxlanılır.

const months = ['Yanvar', 'Fevral', 'Mart', 'Aprel', 'May', 'İyun', 'İyul', 'Avqust', 'Sentyabr', 'Oktyabr', 'Noyabr', 'Dekabr'];
// ISO həftə günü: 1 = bazar ertəsi ... 7 = bazar
const weekdays = ['Bazar ertəsi', 'Çərşənbə axşamı', 'Çərşənbə', 'Cümə axşamı', 'Cümə', 'Şənbə', 'Bazar'];
const weekdaysShort = ['B.e', 'Ç.a', 'Ç', 'C.a', 'C', 'Ş', 'B'];

String two(int n) => n.toString().padLeft(2, '0');

String keyOf(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${two(d.month)}-${two(d.day)}';

DateTime parseKey(String key) {
  final p = key.split('-').map(int.parse).toList();
  return DateTime(p[0], p[1], p[2]);
}

String addDays(String key, int n) {
  final d = parseKey(key);
  return keyOf(DateTime(d.year, d.month, d.day + n));
}

int isoWeekday(String key) => parseKey(key).weekday;

int diffDays(String a, String b) {
  final x = parseKey(a), y = parseKey(b);
  return DateTime.utc(y.year, y.month, y.day).difference(DateTime.utc(x.year, x.month, x.day)).inDays;
}

/// Azərbaycan əlifbasına uyğun kiçik/böyük hərf (İ→i, I→ı).
String azLower(String s) => s.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase();
String azUpper(String s) => s.replaceAll('i', 'İ').replaceAll('ı', 'I').toUpperCase();

String shortLabel(String key) {
  final d = parseKey(key);
  return '${d.day} ${azLower(months[d.month - 1])}';
}

String longLabel(String key) => '${shortLabel(key)}, ${azLower(weekdays[isoWeekday(key) - 1])}';

String weekdaysLabel(List<int> w) {
  if (w.length == 7) return 'Hər gün';
  final s = w.join(',');
  if (s == '1,2,3,4,5') return 'İş günləri';
  if (s == '6,7') return 'Həftəsonu';
  return w.map((x) => weekdaysShort[x - 1]).join(', ');
}
