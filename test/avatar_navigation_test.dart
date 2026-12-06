import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fitvisions/screens/ai_generation_screen.dart';
import 'package:fitvisions/screens/personal_cloth_measurement_screen.dart';
import 'package:fitvisions/services/avatar_generation_navigation.dart';
import 'package:fitvisions/widgets/prototype_ui.dart';

void main() {
  testWidgets(
      'Avatar request survives profile/history and resumes without a second request',
      (tester) async {
    final pending = Completer<Uint8List>();
    final bytes = File('images/bridal_satin.png').readAsBytesSync();
    var calls = 0;
    final nav = GlobalKey<NavigatorState>();
    Widget tab(String title, int index) => Scaffold(
        body: Text(title), bottomNavigationBar: PrototypeNav(index: index));
    await tester.pumpWidget(
        MaterialApp(navigatorKey: nav, initialRoute: '/home', routes: {
      '/home': (_) => tab('Home page', 0),
      '/profile': (_) => tab('Profile page', 1),
      '/history': (_) => tab('History page', 2),
      '/generateAvatar': (_) => const PersonalClothMeasurementScreen(),
      '/login': (_) => const Scaffold(body: Text('Login page')),
    }));
    nav.currentState!.push(MaterialPageRoute(
        builder: (_) => AiGenerationScreen(
            title: 'Avatar',
            prompt: 'Outfit',
            avatar: true,
            autoGenerate: true,
            generator: (prompt, refs) {
              calls++;
              return pending.future;
            })));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    final state = tester.state(find.byType(AiGenerationScreen));
    expect(calls, 1);
    expect(AvatarGenerationNavigation.route, isNotNull);
    await tester.tap(find.text('Profile').last);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Profile page'), findsOneWidget);
    await tester.tap(find.text('History').last);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('History page'), findsOneWidget);
    nav.currentState!.pushNamed('/generateAvatar');
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(tester.state(find.byType(AiGenerationScreen)), same(state));
    await tester.pump(const Duration(seconds: 1));
    expect((state as dynamic).busy, true);
    expect(calls, 1);
    await tester.tap(find.text('Profile').last);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Profile page'), findsOneWidget);
    pending.complete(bytes);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    nav.currentState!.pushNamed('/generateAvatar');
    await tester.pumpAndSettle();
    expect(tester.state(find.byType(AiGenerationScreen)), same(state));
    expect((state as dynamic).output, bytes);
    expect((state as dynamic).busy, false);
    expect(calls, 1);
    nav.currentState!.pushNamedAndRemoveUntil('/login', (_) => false);
    await tester.pumpAndSettle();
    expect(AvatarGenerationNavigation.route, isNull);
  });
}
