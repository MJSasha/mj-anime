import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'auth.dart';
import 'skip_segments.dart';
import 'ui.dart';

class SkipSettings extends StatelessWidget {
  final SharedPreferences prefs;
  const SkipSettings({super.key, required this.prefs});

  @override
  Widget build(BuildContext context) => labelButton(
    'Пропуск фрагментов',
    () => _showSettings(context),
    icon: Icons.fast_forward_outlined,
  );

  Future<void> _showSettings(BuildContext context) => showDialog<void>(
    context: context,
    builder: (dialog) => StatefulBuilder(
      builder: (dialog, update) {
        final timing = readAutoSkip(prefs);
        return _SkipDialog(
          title: 'Пропуск фрагментов',
          children: [
            labelButton(
              'Начало автопропуска · ${timing.start.label}',
              () async {
                final start = await _choose(
                  dialog,
                  'Начало автопропуска',
                  AutoSkipStart.values,
                  timing.start,
                  (value) => value.label,
                );
                if (start == null) return;
                await prefs.setString(autoSkipStartPreference, start.name);
                if (dialog.mounted) update(() {});
              },
              icon: Icons.timer_outlined,
              autofocus: true,
            ),
            labelButton(
              'Время отсчёта · ${autoSkipDurationLabel(timing.seconds)}',
              () async {
                final seconds = await _choose(
                  dialog,
                  'Время отсчёта',
                  autoSkipDurations,
                  timing.seconds,
                  autoSkipDurationLabel,
                );
                if (seconds == null) return;
                await prefs.setInt(autoSkipSecondsPreference, seconds);
                if (dialog.mounted) update(() {});
              },
              icon: Icons.timer_outlined,
            ),
            for (final kind in SegmentKind.values)
              TvSettingToggle(
                title: Text(kind.label),
                value: kind.enabled(prefs),
                onChanged: (enabled) async {
                  await prefs.setBool(kind.preferenceKey, enabled);
                  if (dialog.mounted) update(() {});
                },
              ),
            labelButton('Лицензия SkipDB', () async {
              try {
                await platform.invokeMethod<void>(
                  'openUrl',
                  'https://skipdb.tv/license',
                );
              } on PlatformException catch (e) {
                if (dialog.mounted) errorMessage(dialog, e);
              } on MissingPluginException {
                if (dialog.mounted) errorMessage(dialog, 'Ссылка недоступна');
              }
            }, icon: Icons.info_outline),
          ],
        );
      },
    ),
  );

  Future<T?> _choose<T>(
    BuildContext context,
    String title,
    List<T> options,
    T current,
    String Function(T) label,
  ) => showDialog<T>(
    context: context,
    builder: (dialog) => _SkipDialog(
      title: title,
      children: [
        for (final value in options)
          labelButton(
            label(value),
            () => Navigator.pop(dialog, value),
            selected: value == current,
            autofocus: value == current,
          ),
      ],
    ),
  );
}

class _SkipDialog extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const _SkipDialog({required this.title, required this.children});

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    onKeyEvent: (_, event) {
      if (event.logicalKey != LogicalKeyboardKey.goBack &&
          event.logicalKey != LogicalKeyboardKey.browserBack) {
        return KeyEventResult.ignored;
      }
      if (event is KeyDownEvent) Navigator.pop(context);
      return KeyEventResult.handled;
    },
    child: AlertDialog(
      title: Text(title),
      scrollable: true,
      content: SizedBox(
        width: 420,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: children,
        ),
      ),
    ),
  );
}
