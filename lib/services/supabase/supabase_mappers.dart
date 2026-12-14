/// Pemetaan kolom snake_case (PostgREST) ke field camelCase model Dart.
///
/// Model fromJson yang sudah ada tetap memakai key camelCase; mapper ini
/// menjembatani nama kolom DB tanpa mengubah format JSON model lama.
String snakeToCamel(String key) {
  if (!key.contains('_')) return key;
  final parts = key.split('_');
  final buffer = StringBuffer(parts.first);
  for (var i = 1; i < parts.length; i++) {
    final part = parts[i];
    if (part.isEmpty) continue;
    buffer.write(part[0].toUpperCase());
    if (part.length > 1) buffer.write(part.substring(1));
  }
  return buffer.toString();
}

Map<String, dynamic> rowToCamel(Map<dynamic, dynamic> row) {
  return row.map((key, value) => MapEntry(snakeToCamel(key.toString()), value));
}
