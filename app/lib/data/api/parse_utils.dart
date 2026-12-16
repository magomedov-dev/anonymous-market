int? parseIntValue(dynamic value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value.trim());
  return null;
}

double? parseDoubleValue(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  if (value is String) {
    return double.tryParse(value.trim().replaceAll(',', '.'));
  }
  return null;
}

String? parseStringValue(dynamic value) {
  if (value == null) return null;
  if (value is String) {
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
  return value.toString();
}

String? appIdFromJson(Map<String, dynamic> json) {
  final direct =
      parseStringValue(json['appid']) ?? parseStringValue(json['appId']);
  if (direct != null) return direct;
  for (final key in [
    'detailId',
    'originalUri',
    'shareUri',
    'relatedDetailId',
  ]) {
    final raw = parseStringValue(json[key]);
    if (raw == null) continue;
    final match = RegExp(r'app\|(C\d+)').firstMatch(raw);
    if (match != null) return match.group(1);
  }
  return null;
}
