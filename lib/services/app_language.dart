import 'dart:async';
import 'recent_records.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../l10n/arabic.dart';

class AppLanguage {
  static final locale = ValueNotifier(const Locale('en'));
  // FV | Restore the saved language
  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    locale.value =
        Locale(prefs.getString('fitvisions.language') == 'ar' ? 'ar' : 'en');
  }

  static Future<void> set(String code) async {
    if (code != 'ar' && code != 'en') return;
    // FV | Switch the app language
    locale.value = Locale(code);
    final prefs = await SharedPreferences.getInstance();
    // FV | Save the language on this device
    await prefs.setString('fitvisions.language', code);
    unawaited(RecentRecords.savePreferences(prefs)
        .catchError((Object e) => debugPrint('Preference sync pending')));
  }

  static void watch(BuildContext context) {
    Localizations.localeOf(context);
  }

  // FV | Rebuild widgets when the language changes
  static Widget observe(BuildContext context, Widget Function() build) {
    watch(context);
    return build();
  }
}

// FV | Translate messages and dynamic values
String tr(String text) {
  final paragraphs = text.split('\n\n');
  if (paragraphs.length == 2 &&
      RegExp(r'[\u0600-\u06ff]').hasMatch(paragraphs.first) &&
      !RegExp(r'[\u0600-\u06ff]').hasMatch(paragraphs.last)) {
    return AppLanguage.locale.value.languageCode == 'ar'
        ? tr(paragraphs.first)
        : paragraphs.last;
  }

  if (text.contains(' | ') && RegExp(r'[\u0600-\u06ff]').hasMatch(text)) {
    final pieces = text.split(' | ');
    if (pieces.length == 2)
      return AppLanguage.locale.value.languageCode == 'ar'
          ? tr(pieces[0])
          : pieces[1];
  }
  if (AppLanguage.locale.value.languageCode != 'ar') return text;
  // FV | Look up the Arabic translation
  final exact = arabic[text];
  if (exact != null) return exact;
  if (text.contains('\n')) return text.split('\n').map(tr).join('\n');
  if (text.contains('OMR')) {
    for (final separator in [' • ', ' / ', ' — ', ' · ']) {
      if (text.contains(separator))
        return text.split(separator).map(tr).join(separator);
    }
    if (RegExp(r'^\d+(?:\.\d+)? OMR$').hasMatch(text)) {
      return text.replaceFirst('OMR', tr('OMR'));
    }
  }
  if (text.startsWith('الخطة: ')) return 'الخطة: ${tr(text.substring(7))}';
  final unread = RegExp(r'^Notifications \((\d+) unread\)$').firstMatch(text);
  if (unread != null) return 'الإشعارات (${unread[1]} غير مقروءة)';
  final months = RegExp(r'^(\d+) [Mm]onths?$').firstMatch(text);
  if (months != null) return '${months[1]} شهر';
  final enterDigits = RegExp(r'^Enter (\d+) digits$').firstMatch(text);
  if (enterDigits != null) return 'أدخل ${enterDigits[1]} أرقام';
  if (text.startsWith('Enter ') && arabic.containsKey(text.substring(6)))
    return 'أدخل ${tr(text.substring(6))}';
  final colon = text.indexOf(': ');
  if (colon > 0 && arabic.containsKey(text.substring(0, colon)))
    return '${tr(text.substring(0, colon))}: ${tr(text.substring(colon + 2))}';
  // History titles are composed from stable English labels and saved options.
  // Translate known UI fragments only; keep user-authored text and data intact.
  if (RegExp(r'^(Generated|Edited|Subscription|Measurements|Profile|Payment)\b')
      .hasMatch(text)) {
    final keys = arabic.keys.where((k) => k.isNotEmpty).toList()
      ..sort((a, b) => b.length.compareTo(a.length));
    final pattern = RegExp(
        '(?<![A-Za-z])(?:${keys.map(RegExp.escape).join('|')})(?![A-Za-z])');
    return text.replaceAllMapped(pattern, (m) => arabic[m[0]]!);
  }
  return text;
}

String? trError(String? text) => text == null ? null : tr(text);

/// Translates presentation only. Stored answers, IDs and AI prompts stay stable.
class AppText extends StatelessWidget {
  const AppText(this.data,
      {super.key,
      this.style,
      this.strutStyle,
      this.textAlign,
      this.textDirection,
      this.locale,
      this.softWrap,
      this.overflow,
      this.textScaleFactor,
      this.textScaler,
      this.maxLines,
      this.semanticsLabel,
      this.textWidthBasis,
      this.textHeightBehavior,
      this.selectionColor});
  final String data;
  final TextStyle? style;
  final StrutStyle? strutStyle;
  final TextAlign? textAlign;
  final TextDirection? textDirection;
  final Locale? locale;
  final bool? softWrap;
  final TextOverflow? overflow;
  final double? textScaleFactor;
  final TextScaler? textScaler;
  final int? maxLines;
  final String? semanticsLabel;
  final TextWidthBasis? textWidthBasis;
  final TextHeightBehavior? textHeightBehavior;
  final Color? selectionColor;
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Locale>(
      valueListenable: AppLanguage.locale,
      builder: (_, language, __) => Text(tr(data),
          style: style,
          strutStyle: strutStyle,
          textAlign: textAlign,
          textDirection: textDirection,
          locale: locale ?? language,
          softWrap: softWrap,
          overflow: overflow,
          textScaler: textScaler ??
              (textScaleFactor == null
                  ? null
                  : TextScaler.linear(textScaleFactor!)),
          maxLines: maxLines,
          semanticsLabel: semanticsLabel,
          textWidthBasis: textWidthBasis,
          textHeightBehavior: textHeightBehavior,
          selectionColor: selectionColor));
}
