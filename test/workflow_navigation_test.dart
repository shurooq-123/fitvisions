import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fitvisions/services/route_visibility.dart';
import 'package:fitvisions/screens/payment_screen.dart';
import 'package:fitvisions/screens/create_clothes_screen.dart';
import 'package:fitvisions/screens/personal_cloth_measurement_screen.dart';
import 'package:fitvisions/widgets/prototype_ui.dart';

void main() {
  for (final target in ['/generateAvatar', '/createClothes', '/payment']) {
    testWidgets('$target survives tab switching and locale rebuild', (tester) async {
      final nav = GlobalKey<NavigatorState>();
      final locale = ValueNotifier(const Locale('en'));
      final observer = RouteVisibility();
      Widget tab(String title, int index) => Scaffold(body: Text(title),
          bottomNavigationBar: PrototypeNav(index: index));
      await tester.pumpWidget(ValueListenableBuilder<Locale>(
        valueListenable: locale, builder: (_, value, __) => MaterialApp(
          navigatorKey: nav, navigatorObservers: [observer], locale: value,
          initialRoute: '/home', routes: {
            '/home': (_) => tab('Home root', 0),
            '/profile': (_) => tab('Profile root', 1),
            '/helpSupport': (_) => tab('Support root', 3),
            '/history': (_) => tab('History root', 2),
            '/login': (_) => const Scaffold(body: Text('Login')),
            '/payment': (_) => const PaymentScreen(),
            '/createClothes': (_) => const CreateClothesScreen(),
            '/generateAvatar': (_) => const PersonalClothMeasurementScreen(),
          })));
      nav.currentState!.pushNamed(target);
      await tester.pumpAndSettle();
      final type = target == '/payment' ? PaymentScreen
          : target == '/createClothes' ? CreateClothesScreen
          : PersonalClothMeasurementScreen;
      final dynamic state = tester.state(find.byType(type));
      if (target == '/payment') {
        state.holder.text = 'Maryam';
      } else if (target == '/createClothes') {
        state.answers['Favourite colour'] = 'Emerald';
      } else {
        state.bodyMeasurements['Height'] = '165';
      }
      await tester.tap(find.text('Profile').last);
      await tester.pumpAndSettle();
      expect(find.text('Profile root'), findsOneWidget);
      locale.value = const Locale('ar');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chatbot').last);
      await tester.pumpAndSettle();
      expect(find.text('Support root'), findsOneWidget);
      await tester.tap(find.text('Home').last);
      await tester.pumpAndSettle();
      expect(tester.state(find.byType(type)), same(state));
      if (target == '/payment') {
        expect(state.holder.text, 'Maryam');
      } else if (target == '/createClothes') {
        expect(state.answers['Favourite colour'], 'Emerald');
      } else {
        expect(state.bodyMeasurements['Height'], '165');
      }
      // Explicit back still leaves the workflow rather than trapping the user.
      nav.currentState!.pop();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Profile').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Home').last);
      await tester.pumpAndSettle();
      expect(find.text('Home root'), findsOneWidget);
      // Logout removes all retained form routes.
      nav.currentState!.pushNamed(target);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Profile').last);
      await tester.pumpAndSettle();
      nav.currentState!.pushNamedAndRemoveUntil('/login', (_) => false);
      await tester.pumpAndSettle();
      expect(find.text('Login'), findsOneWidget);
      expect(find.byType(type, skipOffstage: false), findsNothing);
      await tester.pumpWidget(const SizedBox());
      locale.dispose();
    });
  }
}
