// Emulatorda: hesab açır, icazəni yoxlayır, qısa müddət sonraya real xatırlatma qurur.
// Sonra CI tətbiqin prosesini öldürür və bildirişin yenə də gəldiyini yoxlayır.
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gunum/dates.dart';
import 'package:gunum/main.dart' as app;
import 'package:gunum/platform.dart';
import 'package:gunum/reminders.dart';
import 'package:gunum/store.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('xatırlatma', (t) async {
    await app.main();
    await t.pumpAndSettle();
    if (store.active == null) {
      await t.enterText(find.byType(TextField), 'Sınaq');
      await t.tap(find.text('Günə başla'));
      await t.pumpAndSettle();
    }
    expect(await Platform.notificationsAllowed(), isTrue);
    expect(await reminders.enable(), isTrue);
    final at = DateTime.now().add(const Duration(minutes: 3));
    await store.addTask(title: 'EMULATOR XATIRLATMASI', date: keyOf(at), time: '${two(at.hour)}:${two(at.minute)}', remind: true);
    await store.addHabit(title: 'EMULATOR VERDISI', remindTime: '${two(at.hour)}:${two(at.minute)}');
    await reminders.sync();
    await store.flush();
    debugPrint('GUNUM_READY');
  });
}
