import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'api.dart';
import 'skip_segments.dart';

int _integer(Object? value, [int fallback = 0]) =>
    value is num && value.isFinite
    ? value.toInt()
    : int.tryParse('$value') ?? fallback;

final _imdbId = RegExp(r'^tt[0-9]{7,12}$');
const _cacheAge = Duration(hours: 12);
const _mappingsUrl =
    'https://raw.githubusercontent.com/Fribb/anime-lists/master/anime-list-full.json';

typedef _Series = ({String imdb, int season, int offset});

class SkipDb {
  Future<Map<int, _Series>>? _mappings;
  DateTime? _mappingsExpires;
  final _responses = <Uri, ({Json data, DateTime expires})>{};

  Future<List<SkipSegment>> load(
    Json anime,
    int episode,
    int durationMs,
  ) async {
    if (episode < 1 || episode > 9999 || durationMs < 1000) return [];
    final mal = _integer(anime['shikimori_id']);
    final imdb = '${anime['imdb_id'] ?? ''}';
    final season = _integer(anime['season_number']);
    try {
      final series = _imdbId.hasMatch(imdb) && season >= 1 && season <= 999
          ? (imdb: imdb, season: season, offset: 0)
          : mal > 0
          ? (await _loadMappings())[mal]
          : null;
      if (series == null) return [];
      final mappedEpisode = episode + series.offset;
      if (mappedEpisode < 1 || mappedEpisode > 9999) return [];
      final uri = Uri.https('api.skipdb.tv', '/api/segments', {
        'imdb_id': series.imdb,
        'season': '${series.season}',
        'episode': '$mappedEpisode',
        'duration': '${(durationMs + 500) ~/ 1000}',
      });
      final cached = _responses[uri];
      final Json data;
      if (cached != null && cached.expires.isAfter(DateTime.now())) {
        data = cached.data;
      } else {
        data = object(jsonDecode(utf8.decode(await _read(uri, 16 * 1024))));
        if (_responses.length >= 256) _responses.remove(_responses.keys.first);
        _responses[uri] = (data: data, expires: DateTime.now().add(_cacheAge));
      }
      return parseSkipSegments(data, durationMs);
    } on Exception {
      return [];
    }
  }

  Future<Map<int, _Series>> _loadMappings() async {
    if (_mappingsExpires?.isAfter(DateTime.now()) != true) {
      _mappingsExpires = DateTime.now().add(_cacheAge);
      _mappings = _read(
        Uri.parse(_mappingsUrl),
        12 * 1024 * 1024,
      ).then((bytes) => compute(_parseSeries, bytes));
    }
    try {
      return await _mappings!;
    } catch (_) {
      _mappingsExpires = null;
      rethrow;
    }
  }
}

Future<List<int>> _read(Uri uri, int limit) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
  try {
    return await (() async {
      final request = await client.getUrl(uri);
      request.followRedirects = false;
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final response = await request.close();
      if (response.statusCode != HttpStatus.ok) {
        throw const HttpException('Skip lookup unavailable');
      }
      return response.fold<List<int>>([], (bytes, chunk) {
        if (bytes.length + chunk.length > limit) {
          throw const HttpException('Skip lookup response too large');
        }
        return bytes..addAll(chunk);
      });
    })().timeout(const Duration(seconds: 5));
  } finally {
    client.close(force: true);
  }
}

Map<int, _Series> _parseSeries(List<int> bytes) {
  final result = <int, _Series>{};
  final ambiguous = <int>{};
  for (final row in objects(jsonDecode(utf8.decode(bytes)))) {
    final mal = _integer(row['mal_id']);
    if (mal <= 0 || _integer(object(row['themoviedb_id'])['tv']) <= 0) continue;
    final ids = row['imdb_id'];
    final imdb = ids is List && ids.length == 1 ? '${ids.single}' : '';
    final season = _integer(object(row['season'])['tmdb']);
    if (!_imdbId.hasMatch(imdb) || season < 1 || season > 999) continue;
    final offset = _integer(object(row['episode_offset'])['tmdb']);
    final series = (imdb: imdb, season: season, offset: offset);
    if (result.containsKey(mal) && result[mal] != series) ambiguous.add(mal);
    result[mal] = series;
  }
  result.removeWhere((mal, _) => ambiguous.contains(mal));
  return result;
}

List<SkipSegment> parseSkipSegments(Json response, int durationMs) {
  final segments = object(response['segments']);
  final matches = <SkipSegment>[];
  for (final kind in SegmentKind.values) {
    final marker = object(segments[kind.name]);
    final start = _integer(marker['start_ms'], -1);
    final end = _integer(marker['end_ms'], -1);
    final match = marker['match'];
    final offset = _integer(marker['offset_ms'], 15001);
    final confidence = double.tryParse('${marker['confidence']}');
    final clippedEnd = end.clamp(0, durationMs);
    if (!(match == 'exact' || (match == 'shifted' && offset.abs() <= 15000)) ||
        confidence == null ||
        !confidence.isFinite ||
        confidence < .7 ||
        start < 0 ||
        start >= durationMs ||
        end > durationMs + 2000 ||
        clippedEnd - start < 5000) {
      continue;
    }
    matches.add((kind: kind, startMs: start, endMs: clippedEnd));
  }
  final preview = matches
      .where((s) => s.kind == SegmentKind.preview)
      .firstOrNull;
  if (preview != null) {
    final index = matches.indexWhere(
      (s) =>
          s.kind == SegmentKind.outro &&
          s.startMs < preview.endMs &&
          preview.startMs < s.endMs,
    );
    if (index >= 0) {
      final outro = matches[index];
      if (preview.startMs <= outro.startMs) {
        matches.removeAt(index);
      } else {
        matches[index] = (
          kind: outro.kind,
          startMs: outro.startMs,
          endMs: preview.startMs,
        );
      }
    }
  }
  return matches..sort((a, b) => a.startMs.compareTo(b.startMs));
}
