import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

final uiEnglish = ValueNotifier<bool>(false);
const _key = 'vkv.ui.english';
int _generation = 0;
Future<void> restoreUiLanguage() async {
  final g = _generation;
  try {
    final prefs = await SharedPreferences.getInstance();
    if (g == _generation) uiEnglish.value = prefs.getBool(_key) ?? false;
  } catch (_) { /* Keep the current language. */ }
}

class UiLanguagePicker extends StatelessWidget {
  const UiLanguagePicker({super.key});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: uiEnglish,
    builder: (_, en, child) => ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.language),
      title: Text(en ? 'Language' : 'Ngôn ngữ'),
      trailing: DropdownButton<bool>(
        value: en,
        items: const [
          DropdownMenuItem(value: false, child: Text('Tiếng Việt')),
          DropdownMenuItem(value: true, child: Text('English')),
        ],
        onChanged: (value) async {
          if (value == null || value == uiEnglish.value) return;
          final g = ++_generation;
          uiEnglish.value = value;
          try {
            final prefs = await SharedPreferences.getInstance();
            if (g != _generation || await prefs.setBool(_key, value)) return;
          } catch (_) { /* Explain session-only changes below. */ }
          if (g == _generation && context.mounted) {
            ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content:
              Text(value ? 'Language set for this session only.' : 'Chỉ đổi ngôn ngữ trong lần dùng này.')));
          }
        },
      ),
    ),
  );
}
