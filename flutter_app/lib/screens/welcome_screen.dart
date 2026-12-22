import 'package:flutter/material.dart';

import '../scenes.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Scaffold(
      backgroundColor: p.card,
      body: Column(children: [
        // Klaviatura açılanda səhnə kiçilir, forma həmişə görünür
        Expanded(child: SizedBox(width: double.infinity, child: CustomPaint(painter: WelcomeScenePainter(dark: p.dark)))),
        Flexible(
          flex: 0,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Padding(
              padding: EdgeInsets.fromLTRB(24, 24, 24, 24 + MediaQuery.paddingOf(context).bottom),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                const Text('Salam, adın nədir?', style: TextStyle(fontWeight: w9, fontSize: 28, height: 1.15)),
                const SizedBox(height: 6),
                Text('Parol lazım deyil. Hər şey bu telefonda qalır.', style: TextStyle(color: p.muted, fontSize: 16)),
                const SizedBox(height: 18),
                NameForm(button: 'Günə başla', autofocus: false, onSave: store.createAccount),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}
