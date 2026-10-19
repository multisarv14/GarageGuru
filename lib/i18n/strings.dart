import 'package:flutter/foundation.dart';

part 'strings_data.dart';

/// App-wide translations (English, Hindi, Marathi).
///
/// The language is an in-app preference stored with the session rather than the device locale,
/// so it can change instantly without fighting the system setting. Lookups fall back to English
/// and finally to the key itself, so a missing translation never shows a blank.
class Strings {
  Strings._();

  static const languages = ['en', 'hi', 'mr'];

  static final ValueNotifier<String> language = ValueNotifier('en');

  static String get(String key, [String? lang]) {
    final table = switch (lang ?? language.value) {
      'hi' => _hi,
      'mr' => _mr,
      _ => _en,
    };
    return table[key] ?? _en[key] ?? key;
  }

  /// Every key that exists, so a coverage test can spot gaps.
  static Set<String> keys() => _en.keys.toSet();

  static Set<String> missingIn(String lang) => switch (lang) {
        'hi' => _en.keys.toSet().difference(_hi.keys.toSet()),
        'mr' => _en.keys.toSet().difference(_mr.keys.toSet()),
        _ => <String>{},
      };
}

/// Translate [key] in the active language.
String t(String key) => Strings.get(key);

/// Pick inline text for the active language — for one-off phrases outside the shared table.
String tl(String en, String hi, String mr) => switch (Strings.language.value) {
      'hi' => hi,
      'mr' => mr,
      _ => en,
    };

/// Search hints per tab, as the Kotlin app's LanguageHelper had them.
String searchPlaceholder(String tab) {
  switch (Strings.language.value) {
    case 'hi':
      return switch (tab) {
        'jobs' => 'गाड़ी, प्लेट या ग्राहक नाम से खोजें...',
        'system' => 'स्पेयर पार्ट या पार्ट नंबर से खोजें...',
        'customers' => 'ग्राहक प्रोफाइल या मोबाइल नंबर से खोजें...',
        'cashbook' => 'कैशबुक एंट्री खोजें...',
        'reports' => 'रिपोर्ट अवधि नीचे चुनें...',
        _ => 'गाड़ी, VIN या ग्राहक खोजें...',
      };
    case 'mr':
      return switch (tab) {
        'jobs' => 'गाडी, नंबर किंवा ग्राहकाच्या नावाने शोधा...',
        'system' => 'स्पेयर पार्ट किंवा कोडने शोधा...',
        'customers' => 'ग्राहक किंवा मोबाईल नंबरने शोधा...',
        'cashbook' => 'कॅशबुक शोधा...',
        'reports' => 'खालून रिपोर्टचा कालावधी निवडा...',
        _ => 'गाडी, VIN किंवा ग्राहक शोधा...',
      };
    default:
      return switch (tab) {
        'jobs' => 'Search jobs by vehicle, plate or customer...',
        'system' => 'Search stock parts by name or SKU...',
        'customers' => 'Search client profiles, phone, vehicle plate...',
        'cashbook' => 'Search cash transactions...',
        'reports' => 'Pick a report period below...',
        _ => 'Search vehicle, VIN or customer...',
      };
  }
}

String languageChangedMessage(String lang) => switch (lang) {
      'hi' => 'भाषा बदलकर हिंदी कर दी गई है',
      'mr' => 'भाषा बदलून मराठी केली आहे',
      _ => 'Language changed to English',
    };

String languageName(String lang) => switch (lang) {
      'hi' => 'हिंदी',
      'mr' => 'मराठी',
      _ => 'English',
    };
