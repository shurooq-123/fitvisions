import '../services/avatar_generation_navigation.dart';
import 'persistent_navigation_scope.dart';
import 'fashion_backdrop.dart';
import '../services/app_language.dart';
import 'custom_back_button.dart';
import 'package:flutter/material.dart';
import '../constants/app_colors.dart';

const prototypeBackground = Color(0xFFFAF0F3);
const prototypeBrown = Color(0xFF85465F);
const prototypeCard = Color(0xFFFFFAF8);
const prototypeFieldBorder =
    OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(14)));
const prototypeFieldPadding =
    EdgeInsets.symmetric(horizontal: 14, vertical: 12);

class PrototypeLogo extends StatelessWidget {
  const PrototypeLogo({super.key, this.width = 190, this.symbolOnly = false});
  final double width;
  final bool symbolOnly;
  @override
  Widget build(BuildContext context) => AppLanguage.observe(
      context,
      () => ClipRect(
          child: Align(
              alignment: Alignment.topCenter,
              heightFactor: symbolOnly ? .53 : 1,
              child: Image.asset('images/fv.png', width: width))));
}

class PrototypeButton extends StatelessWidget {
  const PrototypeButton(this.label, {super.key, required this.onPressed});
  final String label;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) => AppLanguage.observe(
      context,
      () => ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 145, minHeight: 48),
          child: ElevatedButton(
              onPressed: onPressed,
              style: ElevatedButton.styleFrom(
                  backgroundColor: prototypeBrown,
                  foregroundColor: Colors.white,
                  elevation: 1,
                  shadowColor: const Color(0x3385465F),
                  minimumSize: const Size(0, 44),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20))),
              child: AppText(label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 16)))));
}

class PrototypeNav extends StatelessWidget {
  const PrototypeNav({super.key, this.index = 0, this.navigatorKey});
  final GlobalKey<NavigatorState>? navigatorKey;
  final int index;
  @override
  Widget build(BuildContext context) => AppLanguage.observe(
      context,
      () => PersistentNavigationScope.of(context)
          ? const SizedBox.shrink()
          : BottomNavigationBar(
              currentIndex: index,
              backgroundColor: AppColors.panel(context, Colors.white),
              elevation: 0,
              selectedItemColor: AppColors.accent(context),
              unselectedItemColor: AppColors.muted(context, prototypeBrown),
              selectedLabelStyle:
                  const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
              unselectedLabelStyle:
                  const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
              type: BottomNavigationBarType.fixed,
              onTap: (i) {
                final route =
                    ['/home', '/profile', '/history', '/helpSupport'][i];
                final navigator =
                    navigatorKey?.currentState ?? Navigator.of(context);
                if (ModalRoute.of(context)?.settings.name != route) {
                  if (AvatarGenerationNavigation.route != null) {
                    navigator.pushNamedAndRemoveUntil(
                        route, AvatarGenerationNavigation.keep);
                  } else if (route == '/home') {
                    navigator.pushNamedAndRemoveUntil(route, (r) => false);
                  } else {
                    navigator.pushNamedAndRemoveUntil(
                        route, (r) => r.settings.name == '/home');
                  }
                }
              },
              items: [
                  BottomNavigationBarItem(
                      icon: Icon(Icons.home_outlined, size: 26),
                      label: tr('Home')),
                  BottomNavigationBarItem(
                      icon: Icon(Icons.person_outline, size: 26),
                      label: tr('Profile')),
                  BottomNavigationBarItem(
                      icon: Icon(Icons.history, size: 26),
                      label: tr('History')),
                  BottomNavigationBarItem(
                      icon: Icon(Icons.chat_bubble_outline, size: 24),
                      label: tr('Chatbot')),
                ]));
}

class PrototypePage extends StatelessWidget {
  const PrototypePage(
      {super.key,
      required this.child,
      this.title,
      this.nav = true,
      this.index = 0});
  final Widget child;
  final String? title;
  final bool nav;
  final int index;
  @override
  Widget build(BuildContext context) => AppLanguage.observe(
      context,
      () => Scaffold(
          backgroundColor: AppColors.page(context),
          body: FashionBackdrop(
              child: SafeArea(
                  child: Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 560),
                          child: SingleChildScrollView(
                              padding: EdgeInsets.fromLTRB(
                                  MediaQuery.sizeOf(context).width <= 340
                                      ? 16
                                      : 20,
                                  8,
                                  MediaQuery.sizeOf(context).width <= 340
                                      ? 16
                                      : 20,
                                  24),
                              child: Column(children: [
                                const CustomBackButton(),
                                if (title != null) ...[
                                  const SizedBox(height: 16),
                                  AppText(title!,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                          fontSize: 22,
                                          fontWeight: FontWeight.bold)),
                                  const SizedBox(height: 20)
                                ],
                                child,
                              ])))))),
          bottomNavigationBar: nav ? PrototypeNav(index: index) : null));
}

class PrototypePanel extends StatelessWidget {
  const PrototypePanel(
      {super.key, required this.child, this.radius = 24, this.padding = 24});
  final Widget child;
  final double radius, padding;
  @override
  Widget build(BuildContext context) => AppLanguage.observe(
      context,
      () => Container(
          width: double.infinity,
          padding: EdgeInsets.all(
              padding > 18 && MediaQuery.sizeOf(context).width <= 340
                  ? 18
                  : padding),
          decoration: BoxDecoration(
              color: AppColors.panel(context),
              borderRadius: BorderRadius.circular(radius),
              border: Border.all(
                  color: AppColors.adaptive(context, const Color(0xFFEAD7DF),
                      const Color(0xFF624554))),
              boxShadow: const [
                BoxShadow(
                    color: Color(0x1485465F),
                    blurRadius: 14,
                    offset: Offset(0, 4))
              ]),
          child: Material(type: MaterialType.transparency, child: child)));
}
