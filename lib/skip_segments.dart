import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';

// Ported from MJWatch's SkipDb.kt and SkipSegments.kt.
enum SegmentKind {
  intro('Опенинг', 'Пропустить опенинг'),
  recap('В предыдущих сериях', 'Пропустить «В предыдущих сериях»'),
  outro('Титры', 'Пропустить титры'),
  preview('Анонс следующей серии', 'Пропустить анонс');

  const SegmentKind(this.label, this.action);

  final String label, action;
  String get preferenceKey => 'skip-segment-$name';
  bool enabled(SharedPreferences prefs) => prefs.getBool(preferenceKey) ?? true;
}

enum AutoSkipStart {
  early('За 5 секунд до метки', 5000),
  atMarker('В момент метки'),
  off('Отключить');

  const AutoSkipStart(this.label, [this.leadMs = 0]);

  final String label;
  final int leadMs;
}

const autoSkipStartPreference = 'auto-skip-start';
const autoSkipSecondsPreference = 'auto-skip-seconds';
const autoSkipDurations = [5, 10, 15, 0];

String autoSkipDurationLabel(int seconds) =>
    seconds == 0 ? 'Нет, пропускать сразу' : '$seconds с';

typedef AutoSkip = ({AutoSkipStart start, int seconds});

AutoSkip readAutoSkip(SharedPreferences prefs) {
  final savedStart = prefs.getString(autoSkipStartPreference);
  final legacy = prefs.getBool('autoSkipOpeningEnding');
  final start = AutoSkipStart.values
      .where((value) => value.name == savedStart)
      .firstOrNull;
  final seconds = prefs.getInt(autoSkipSecondsPreference);
  return (
    start:
        start ??
        switch (legacy) {
          true => AutoSkipStart.atMarker,
          false => AutoSkipStart.off,
          null => AutoSkipStart.early,
        },
    seconds: autoSkipDurations.contains(seconds)
        ? seconds!
        : legacy == true
        ? 0
        : 5,
  );
}

typedef SkipSegment = ({SegmentKind kind, int startMs, int endMs});
typedef SkipOffer = ({SkipSegment segment, int? seconds});

List<SkipSegment> episodeSegments(Json episode, int durationMs) {
  final marks = object(episode['skipdata']);
  return [
    for (final (key, kind) in [
      ('opening', SegmentKind.intro),
      ('ending', SegmentKind.outro),
    ])
      ?_episodeSegment(object(marks[key]), kind, durationMs),
  ]..sort((a, b) => a.startMs.compareTo(b.startMs));
}

SkipSegment? _episodeSegment(Json marker, SegmentKind kind, int durationMs) {
  final start = double.tryParse('${marker['start']}');
  final end = double.tryParse('${marker['stop']}');
  if (start == null ||
      end == null ||
      !start.isFinite ||
      !end.isFinite ||
      start < 0 ||
      end <= start ||
      end > durationMs / 1000) {
    return null;
  }
  final startMs = (start * 1000).round();
  final endMs = (end * 1000).round();
  return endMs > startMs ? (kind: kind, startMs: startMs, endMs: endMs) : null;
}

class SegmentSkipState {
  SkipOffer? offer;
  SkipSegment? _current;
  bool _dismissed = false;
  int _elapsed = 0;
  int? _previousTick;
  AutoSkip? _timing;

  SkipOffer? update({
    required List<SkipSegment> segments,
    required int positionMs,
    required int nowMs,
    required bool playing,
    required bool blocked,
    required SharedPreferences prefs,
  }) {
    final timing = readAutoSkip(prefs);
    final enabled = segments.where((s) => s.kind.enabled(prefs));
    final next =
        enabled.where((s) => _contains(s, positionMs)).firstOrNull ??
        enabled
            .where((s) => _contains(s, positionMs, timing.start.leadMs))
            .firstOrNull;
    if (next != _current) {
      _current = next;
      _dismissed = false;
      discontinuity();
    }
    if (timing != _timing) {
      _timing = timing;
      discontinuity();
    }
    if (next == null || _dismissed || blocked) {
      _previousTick = null;
      return offer = null;
    }
    final delay = timing.start == AutoSkipStart.off
        ? null
        : timing.seconds * 1000;
    if (delay != null && playing) {
      if (_previousTick case final previous?) {
        _elapsed += (nowMs - previous).clamp(0, 500);
      }
      _previousTick = nowMs;
    } else {
      _previousTick = null;
    }
    return offer = (
      segment: next,
      seconds: delay == null
          ? null
          : ((delay - _elapsed).clamp(0, delay) + 999) ~/ 1000,
    );
  }

  SkipSegment? takeTarget(int positionMs) {
    final segment = offer?.segment;
    if (segment == null ||
        !_contains(segment, positionMs, _timing!.start.leadMs)) {
      return null;
    }
    dismiss();
    return segment;
  }

  void dismiss() {
    _dismissed = true;
    offer = null;
    discontinuity();
  }

  void pauseCountdown() => _previousTick = null;

  void discontinuity() {
    _elapsed = 0;
    pauseCountdown();
  }

  bool _contains(SkipSegment s, int positionMs, [int leadMs = 0]) =>
      positionMs >= (s.startMs - leadMs).clamp(0, s.startMs) &&
      positionMs < s.endMs;
}
