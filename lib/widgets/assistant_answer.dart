import 'package:flutter/material.dart';
import '../constants/app_colors.dart';

/// Renders numbered lines and a safe subset of emphasis, without HTML or links.
class AssistantAnswer extends StatelessWidget {
  const AssistantAnswer(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final spans = <InlineSpan>[];
    final emphasis = RegExp(r'\*\*(.+?)\*\*');
    var end = 0;
    for (final match in emphasis.allMatches(text)) {
      spans.add(TextSpan(text: text.substring(end, match.start)));
      // FV | Highlight key words in the reply
      spans.add(TextSpan(
          text: match.group(1),
          style: TextStyle(
              fontWeight: FontWeight.bold, color: AppColors.accent(context))));
      end = match.end;
    }
    spans.add(TextSpan(text: text.substring(end)));
    return SelectableText.rich(TextSpan(
        style: TextStyle(color: AppColors.ink(context), height: 1.65),
        children: spans));
  }
}
