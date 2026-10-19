import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../data/session.dart';
import '../../i18n/strings.dart';
import 'common.dart';

/// English / हिंदी / मराठी picker. Saves the choice and confirms it in the chosen language.
Future<void> showLanguageDialog(BuildContext context) async {
  final picked = await showModalBottomSheet<String>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Choose Language', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
          const SizedBox(height: 2),
          const Text('भाषा निवडा • भाषा चुनें', style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
          const SizedBox(height: 14),
          for (final (code, native, english) in const [
            ('en', 'English', 'English'),
            ('hi', 'हिंदी', 'Hindi'),
            ('mr', 'मराठी', 'Marathi'),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AppCard(
                shadow: false,
                borderColor: Strings.language.value == code ? AppColors.indigo : AppColors.line,
                color: Strings.language.value == code ? AppColors.indigoSoft : Colors.white,
                onTap: () => Navigator.pop(ctx, code),
                child: Row(children: [
                  Container(
                    width: 42,
                    height: 42,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Strings.language.value == code ? AppColors.indigo : AppColors.lineSoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      native.characters.first,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: Strings.language.value == code ? Colors.white : AppColors.charcoal,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(native, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                      Text(english, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                    ]),
                  ),
                  if (Strings.language.value == code) const Icon(Icons.check_circle_rounded, color: AppColors.indigo),
                ]),
              ),
            ),
        ]),
      ),
    ),
  );
  if (picked == null || picked == Strings.language.value) return;
  GarageSession.appLanguage = picked;
  Strings.language.value = picked;
  if (context.mounted) showToast(context, languageChangedMessage(picked));
}

/// Compact pill showing the current language; opens the picker.
class LanguagePill extends StatelessWidget {
  const LanguagePill({super.key, this.dark = false});

  final bool dark;

  @override
  Widget build(BuildContext context) {
    final fg = dark ? Colors.white : AppColors.indigo;
    return Material(
      color: dark ? Colors.white.withValues(alpha: 0.12) : AppColors.indigoSoft,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => showLanguageDialog(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.translate_rounded, size: 15, color: fg),
            const SizedBox(width: 5),
            Text(languageName(Strings.language.value), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg)),
          ]),
        ),
      ),
    );
  }
}
