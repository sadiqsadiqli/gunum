/// Hazır şablonlar. time verilibsə, tapşırıq/vərdiş həmin saatda xatırladılır.
class TemplateItem {
  const TemplateItem(this.title, {this.habit = false, this.time, this.high = false, this.days = const [1, 2, 3, 4, 5, 6, 7]});
  final String title;
  final bool habit;
  final String? time;
  final bool high;
  final List<int> days;
}

class TemplatePack {
  const TemplatePack(this.title, this.art, this.items);
  final String title;
  final PackArt art;
  final List<TemplateItem> items;
}

enum PackArt { sunrise, desk, heart, home, book, coin, phone, tent }

const _work = [1, 2, 3, 4, 5];

const templatePacks = [
  TemplatePack('Səhər rutini', PackArt.sunrise, [
    TemplateItem('Bir stəkan su iç', habit: true, time: '07:30'),
    TemplateItem('Yatağı yığ', habit: true),
    TemplateItem('10 dəqiqə məşq et', habit: true, time: '07:45'),
    TemplateItem('Günün üç əsas işini yaz', habit: true, time: '08:15'),
  ]),
  TemplatePack('İş günü', PackArt.desk, [
    TemplateItem('Ən vacib işi birinci bitir', time: '10:00', high: true),
    TemplateItem('E-poçtlara cavab ver', time: '11:30'),
    TemplateItem('Komanda ilə qısa görüş', time: '14:00'),
    TemplateItem('Sabahın planını hazırla', habit: true, time: '17:30', days: _work),
  ]),
  TemplatePack('Sağlamlıq', PackArt.heart, [
    TemplateItem('Kifayət qədər su iç', habit: true),
    TemplateItem('30 dəqiqə gəzinti', habit: true, time: '19:00'),
    TemplateItem('Yatmazdan əvvəl telefonu kənara qoy', habit: true, time: '22:30'),
    TemplateItem('Həkim yoxlamasına yazıl'),
  ]),
  TemplatePack('Ev işləri', PackArt.home, [
    TemplateItem('Bazarlıq siyahısı hazırla'),
    TemplateItem('Paltar yu', habit: true, time: '11:00', days: [6]),
    TemplateItem('Otağı yığışdır', habit: true, days: [3, 7]),
    TemplateItem('Gülləri sula', habit: true, time: '18:00', days: [1, 4]),
    TemplateItem('Zibili at', habit: true, time: '20:00'),
  ]),
  TemplatePack('Təhsil', PackArt.book, [
    TemplateItem('10 səhifə kitab oxu', habit: true, time: '21:30'),
    TemplateItem('10 yeni xarici söz öyrən', habit: true, time: '20:30'),
    TemplateItem('Dərsi təkrarla', time: '19:00'),
    TemplateItem('Ev tapşırığını bitir', time: '17:00', high: true),
  ]),
  TemplatePack('Maliyyə', PackArt.coin, [
    TemplateItem('Günün xərclərini yaz', habit: true, time: '21:00'),
    TemplateItem('Kommunal ödənişləri et', high: true),
    TemplateItem('Aylıq büdcəni hazırla'),
    TemplateItem('Lazımsız abunəlikləri ləğv et'),
  ]),
  TemplatePack('Sosial media', PackArt.phone, [
    TemplateItem('Həftəlik kontent planı hazırla', habit: true, time: '10:00', days: [1]),
    TemplateItem('Bir story paylaş', habit: true, time: '13:00', days: _work),
    TemplateItem('Şərh və mesajlara cavab ver', habit: true, time: '18:00', days: _work),
    TemplateItem('Statistikanı yoxla', habit: true, time: '17:00', days: [5]),
  ]),
  TemplatePack('Həftəsonu', PackArt.tent, [
    TemplateItem('Ailə və ya dostlarla görüş'),
    TemplateItem('Təbiətə çıx'),
    TemplateItem('Yeni yemək bişir'),
    TemplateItem('Gələn həftəni planla', habit: true, time: '19:00', days: [7]),
  ]),
];

const goalTemplates = [
  (title: '5 kitab oxu', target: 5, unit: 'kitab'),
  (title: '30 gün məşq et', target: 30, unit: 'gün'),
  (title: '100 xarici söz öyrən', target: 100, unit: 'söz'),
  (title: '10 yeni yemək bişir', target: 10, unit: 'yemək'),
  (title: '20 gün erkən dur', target: 20, unit: 'gün'),
];
