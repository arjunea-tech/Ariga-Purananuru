import 'dart:convert';

/// Loose readers for the Laravel JSON, which is not strictly typed
/// (ids arrive as numbers or strings, lists may be null, and so on).
/// They mirror the `||` / `??` fallbacks the Angular code relies on.

int? asIntOrNull(Object? v) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v) ?? double.tryParse(v)?.toInt();
  return null;
}

int asInt(Object? v, [int fallback = 0]) => asIntOrNull(v) ?? fallback;

double asDouble(Object? v, [double fallback = 0]) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v) ?? fallback;
  return fallback;
}

/// The JavaScript "truthy string" idiom: null and '' give [fallback].
String str(Object? v, [String fallback = '']) {
  if (v == null) return fallback;
  if (v is String) return v.isEmpty ? fallback : v;
  return v.toString();
}

/// First non-empty string among [values], like `a || b || c` in JavaScript.
String firstStr(List<Object?> values, [String fallback = '']) {
  for (final v in values) {
    final s = str(v);
    if (s.isNotEmpty) return s;
  }
  return fallback;
}

List<dynamic> asList(Object? v) => v is List ? v : const [];

Map<String, dynamic> asMap(Object? v) {
  if (v is Map<String, dynamic>) return v;
  if (v is Map) return v.map((k, val) => MapEntry(k.toString(), val));
  return <String, dynamic>{};
}

List<Map<String, dynamic>> asMapList(Object? v) => asList(v).whereType<Map>().map(asMap).toList();

bool truthy(Object? v) {
  if (v == null || v == false) return false;
  if (v is num) return v != 0;
  if (v is String) return v.isNotEmpty;
  return true;
}

/// Parses a JSON string, returning null when it is not valid JSON.
dynamic tryDecode(String? s) {
  if (s == null) return null;
  try {
    return jsonDecode(s);
  } catch (_) {
    return null;
  }
}

/// Deep copy of decoded JSON, so a parsed structure can be changed safely.
dynamic deepCopy(Object? v) {
  if (v is Map) return v.map((k, val) => MapEntry(k.toString(), deepCopy(val)));
  if (v is List) return v.map(deepCopy).toList();
  return v;
}

List<T> shuffled<T>(Iterable<T> items) => items.toList()..shuffle();

/// Strips HTML tags, decoding the common entities.
String stripHtml(String html) => html
    .replaceAll(RegExp(r'<[^>]*>'), '')
    .replaceAll('&nbsp;', ' ')
    .replaceAll('&amp;', '&')
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"')
    .replaceAll('&#39;', "'")
    .trim();
