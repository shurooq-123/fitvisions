import 'package:flutter/material.dart';
import '../services/appearance.dart';
import '../services/app_language.dart';
import 'prototype_ui.dart';

class AppearanceSwitch extends StatelessWidget {
  const AppearanceSwitch({super.key});

  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return PrototypePanel(
      radius: 24,
      padding: 4,
      child: Padding(
          padding: const EdgeInsets.all(12),
          child: Wrap(spacing: 12, runSpacing: 8, children: [
            ChoiceChip(
                avatar: const Icon(Icons.light_mode_outlined),
                label: const AppText('Light'),
                selected: !dark,
                // FV | Switch to light mode
                onSelected: (_) => Appearance.setDark(false)),
            ChoiceChip(
                avatar: const Icon(Icons.dark_mode_outlined),
                label: const AppText('Dark'),
                selected: dark,
                // FV | Switch to dark mode
                onSelected: (_) => Appearance.setDark(true)),
          ])),
    );
  }
}
