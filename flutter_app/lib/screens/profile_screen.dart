import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../dates.dart';
import '../editors.dart';
import '../platform.dart';
import '../reminders.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final p = Pal.of(context);
          final a = store.active;
          if (a == null) return const Scaffold();
          return Scaffold(
            appBar: AppBar(backgroundColor: p.bg, surfaceTintColor: Colors.transparent, title: const Text('Profil', style: TextStyle(fontWeight: w9, fontSize: 22))),
            body: ListView(padding: EdgeInsets.fromLTRB(16, 4, 16, 24 + MediaQuery.paddingOf(context).bottom), children: [
              const _Accounts(),
              const SectionTitle('Bildirişlər'),
              const NotificationCard(),
              const SectionTitle('Gün'),
              FlatCard(
                child: Column(children: [
                  Row(children: [
                    const Expanded(child: _Label('Səhər xatırlatması', 'Günün planı hər səhər gəlir')),
                    if (store.morningTime != null)
                      TextButton(
                        onPressed: () async {
                          final t = await pickTime(context, store.morningTime);
                          if (t != null) await store.setMorning(t);
                        },
                        child: Text(store.morningTime!),
                      ),
                    Switch(
                      value: store.morningTime != null,
                      onChanged: (v) async {
                        await store.setMorning(v ? '08:00' : null);
                        if (v && context.mounted) await ensureNotifications(context);
                      },
                    ),
                  ]),
                  const SizedBox(height: 14),
                  Row(children: [
                    const Expanded(child: _Label('Günün bitmə saatı', 'Bu saata qədər edilən işlər əvvəlki günə yazılır')),
                    DropdownButton<int>(
                      value: store.dayStartHour,
                      underline: const SizedBox(),
                      borderRadius: BorderRadius.circular(16),
                      style: TextStyle(fontFamily: 'Nunito', color: p.blue, fontWeight: w7, fontSize: 16),
                      items: [for (var h = 0; h <= 5; h++) DropdownMenuItem(value: h, child: Text('${two(h)}:00'))],
                      onChanged: (v) => store.setDayStart(v!),
                    ),
                  ]),
                ]),
              ),
              const SectionTitle('Məlumatlar'),
              FlatCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text('Hər şey yalnız bu telefonda saxlanılır. Telefonu dəyişəndə ehtiyat nüsxə ilə köçürə bilərsiniz.', style: TextStyle(color: p.muted, fontSize: 15.5)),
                  const SizedBox(height: 10),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    Pick('Ehtiyat nüsxə saxla', on: false, icon: Icons.save_alt_rounded, onTap: () => _export(context)),
                    Pick('Nüsxədən bərpa et', on: false, icon: Icons.upload_file_rounded, onTap: () => _import(context)),
                    Pick('Bu hesabı təmizlə', on: false, icon: Icons.delete_outline_rounded, onTap: () async {
                      if (await confirm(context, 'Məlumatlar silinsin?', '“${a.name}” hesabının bütün tapşırıq, vərdiş və hədəfləri silinəcək. Digər hesablara toxunulmur.', 'Təmizlə')) {
                        await store.wipe();
                        if (context.mounted) toast(context, 'Məlumatlar silindi');
                      }
                    }),
                  ]),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 22),
                child: Text('Günüm 2.0.0', textAlign: TextAlign.center, style: TextStyle(color: p.muted)),
              ),
            ]),
          );
        },
      );

  Future<void> _export(BuildContext context) async {
    final name = store.active!.name.replaceAll(RegExp(r'[\\/:*?"<>|\s]+'), '-');
    try {
      final ok = await Platform.saveText('gunum-$name-${store.today}.json', store.exportJson());
      if (ok && context.mounted) toast(context, 'Ehtiyat nüsxə saxlanıldı');
    } on PlatformException catch (e) {
      if (context.mounted) toast(context, e.message ?? 'Saxlanılmadı');
    }
  }

  Future<void> _import(BuildContext context) async {
    try {
      final text = await Platform.openText();
      if (text == null) return;
      final n = await store.importJson(text);
      if (context.mounted) toast(context, '$n qeyd bərpa edildi');
    } on StoreError catch (e) {
      if (context.mounted) toast(context, e.message);
    } on PlatformException catch (e) {
      if (context.mounted) toast(context, e.message ?? 'Fayl açılmadı');
    }
  }
}

class _Label extends StatelessWidget {
  const _Label(this.title, this.sub);
  final String title, sub;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontWeight: w7, fontSize: 16.5)),
        Text(sub, style: TextStyle(color: Pal.of(context).muted, fontSize: 14.5)),
      ]);
}

class _Accounts extends StatelessWidget {
  const _Accounts();

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Column(children: [
      for (final a in store.accounts)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: FlatCard(
            color: a.id == store.activeId ? p.blueSoft : null,
            padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
            onTap: a.id == store.activeId
                ? null
                : () async {
                    await store.switchAccount(a.id);
                    if (context.mounted) Navigator.of(context).popUntil((r) => r.isFirst);
                  },
            child: Row(children: [
              Avatar(a, size: 44),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: w9, fontSize: 17)),
                  Text(a.id == store.activeId ? 'Hazırda aktivdir' : 'Keçmək üçün toxun', style: TextStyle(color: p.muted, fontSize: 14.5)),
                ]),
              ),
              PopupMenuButton<String>(
                tooltip: '${a.name}: seçimlər',
                color: p.card,
                elevation: 3,
                icon: Icon(Icons.more_vert_rounded, color: p.muted),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'name', child: Text('Adı dəyiş')),
                  PopupMenuItem(value: 'del', child: Text('Hesabı sil')),
                ],
                onSelected: (v) async {
                  if (v == 'name') {
                    await openSheet<void>(context, (c) => _nameSheet('Adı dəyiş', 'Yadda saxla', a.name, (n) async {
                          await store.renameAccount(a.id, n);
                          if (c.mounted) Navigator.pop(c);
                        }));
                  } else if (await confirm(context, 'Hesab silinsin?', '“${a.name}” bütün məlumatları ilə birlikdə silinəcək. Geri qaytarmaq olmur.', 'Hesabı sil')) {
                    final wasActive = a.id == store.activeId;
                    if (wasActive && context.mounted) Navigator.of(context).popUntil((r) => r.isFirst);
                    await store.deleteAccount(a.id);
                  }
                },
              ),
            ]),
          ),
        ),
      if (store.accounts.length < Store.maxAccounts)
        SizedBox(
          width: double.infinity,
          child: TextButton.icon(
            onPressed: () => openSheet<void>(context, (c) => _nameSheet('Yeni hesab', 'Yarat və keç', '', (n) async {
                  await store.createAccount(n);
                  if (c.mounted) Navigator.of(c).popUntil((r) => r.isFirst);
                })),
            icon: const Icon(Icons.add_rounded),
            label: Text('Yeni hesab (${store.accounts.length} / ${Store.maxAccounts})'),
          ),
        )
      else
        Padding(
          padding: const EdgeInsets.all(8),
          child: Text('Ən çox ${Store.maxAccounts} hesab açmaq olur.', style: TextStyle(color: p.muted)),
        ),
    ]);
  }

  Widget _nameSheet(String title, String button, String initial, Future<void> Function(String) save) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text(title, style: const TextStyle(fontWeight: w9, fontSize: 21)),
        const SizedBox(height: 14),
        NameForm(button: button, initial: initial, onSave: save),
      ]);
}

/// Bildirişlərin vəziyyəti və yoxlanması.
class NotificationCard extends StatefulWidget {
  const NotificationCard({super.key});
  @override
  State<NotificationCard> createState() => _NotificationCardState();
}

class _NotificationCardState extends State<NotificationCard> with WidgetsBindingObserver {
  bool? _allowed;
  bool _battery = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    final a = await Platform.notificationsAllowed();
    final b = await Platform.batteryUnrestricted();
    if (mounted) {
      setState(() {
        _allowed = a;
        _battery = b;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final on = _allowed;
    if (on == null) return const FlatCard(child: SizedBox(height: 40));
    if (!on) {
      return FlatCard(
        color: p.sunSoft,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Bildirişlər bağlıdır', style: TextStyle(fontWeight: w9, fontSize: 18)),
          const SizedBox(height: 4),
          const Text('Aktivləşdirəndə telefona dərhal təsdiq bildirişi gələcək.', style: TextStyle(fontSize: 15.5)),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: () async {
              final ok = await reminders.enable();
              if (!ok) await reminders.openSettings(); // icazə əvvəl rədd edilibsə, Android yenidən soruşmur
              await _load();
            },
            child: const Text('Bildirişləri aktivləşdir'),
          ),
        ]),
      );
    }
    return FlatCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.check_circle_rounded, color: p.leaf),
          const SizedBox(width: 10),
          const Expanded(child: Text('Bildirişlər aktivdir', style: TextStyle(fontWeight: w9, fontSize: 17))),
        ]),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          Pick('İndi yoxla', on: false, onTap: () => reminders.sendNow('Yoxlama bildirişi', 'Hər şey işləyir!')),
          Pick('1 dəqiqə sonra yoxla', on: false, onTap: () async {
            await reminders.sendInOneMinute();
            if (context.mounted) toast(context, 'Tətbiqi bağlayın. Bildiriş 1 dəqiqəyə gələcək.');
          }),
        ]),
        if (!_battery) ...[
          const SizedBox(height: 16),
          Text('Bəzi telefonlar batareyaya qənaət üçün xatırlatmaları dayandırır. Bildirişlər gecikirsə, məhdudiyyəti götürün.', style: TextStyle(color: p.muted, fontSize: 15)),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () async {
                await Platform.requestBatteryUnrestricted();
                await _load();
              },
              child: const Text('Məhdudiyyəti götür'),
            ),
          ),
        ],
      ]),
    );
  }
}
