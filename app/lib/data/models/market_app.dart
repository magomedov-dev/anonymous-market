import '../api/parse_utils.dart';

class MarketApp {
  const MarketApp({
    required this.appId,
    required this.packageName,
    required this.name,
    required this.iconUrl,
    this.developer,
    this.category,
    this.shortDescription,
    this.rating,
    this.sizeDesc,
    this.sizeBytes,
    this.versionName,
    this.versionCode,
    this.installsText,
    this.minAge,
    this.sha256,
    this.detailId,
    this.tagName,
  });

  final String appId;
  final String packageName;
  final String name;
  final String iconUrl;
  final String? developer;
  final String? category;
  final String? shortDescription;
  final double? rating;
  final String? sizeDesc;
  final int? sizeBytes;
  final String? versionName;
  final int? versionCode;
  final String? installsText;
  final String? minAge;
  final String? sha256;
  final String? detailId;
  final String? tagName;

  String get downloadUrl => 'https://appgallery.cloud.huawei.com/appdl/$appId';

  String get displayCategory => category ?? tagName ?? '';

  static double? _ratingFrom(Map<String, dynamic> json) {
    final score = parseDoubleValue(json['score']);
    if (score != null && score > 0) return score;
    final stars = parseDoubleValue(json['stars']);
    if (stars != null && stars > 0) return stars;
    final rating = parseDoubleValue(json['rating']);
    if (rating != null && rating > 0) return rating;
    return null;
  }

  factory MarketApp.fromJson(Map<String, dynamic> json) {
    final appId = appIdFromJson(json);
    final packageName =
        parseStringValue(json['package']) ??
        parseStringValue(json['packageName']) ??
        '';
    final name = parseStringValue(json['name']) ?? packageName;
    if (appId == null) {
      throw const FormatException('В элементе приложения нет appId');
    }
    final fullSize = parseIntValue(json['fullSize']);
    final size = parseIntValue(json['size']);
    final sizeBytes = parseIntValue(json['sizeBytes']);
    return MarketApp(
      appId: appId,
      packageName: packageName,
      name: name,
      iconUrl:
          parseStringValue(json['icon']) ??
          parseStringValue(json['icoUri']) ??
          parseStringValue(json['iconUrl']) ??
          '',
      developer: parseStringValue(json['developer']),
      category:
          parseStringValue(json['kindName']) ??
          parseStringValue(json['tagName']) ??
          parseStringValue(json['category']),
      shortDescription:
          parseStringValue(json['editorDescribe']) ??
          parseStringValue(json['memo']) ??
          parseStringValue(json['shortDescription']),
      rating: _ratingFrom(json),
      sizeDesc: parseStringValue(json['sizeDesc']),
      sizeBytes: (fullSize != null && fullSize > 0)
          ? fullSize
          : (size != null && size > 0 ? size : sizeBytes),
      versionName:
          parseStringValue(json['appVersionName']) ??
          parseStringValue(json['versionName']) ??
          parseStringValue(json['version']),
      versionCode: parseIntValue(json['versionCode']),
      installsText:
          parseStringValue(json['downCountDesc']) ??
          parseStringValue(json['installsText']),
      minAge:
          parseStringValue(json['gradeDesc']) ??
          parseStringValue(json['minAge']),
      sha256: parseStringValue(json['sha256']),
      detailId: parseStringValue(json['detailId']),
      tagName: parseStringValue(json['tagName']),
    );
  }

  MarketApp withFallback(MarketApp? fallback) {
    if (fallback == null) return this;
    return MarketApp(
      appId: appId,
      packageName: packageName.isNotEmpty ? packageName : fallback.packageName,
      name: name.isNotEmpty ? name : fallback.name,
      iconUrl: iconUrl.isNotEmpty ? iconUrl : fallback.iconUrl,
      developer: developer ?? fallback.developer,
      category: category ?? fallback.category,
      shortDescription: shortDescription ?? fallback.shortDescription,
      rating: rating ?? fallback.rating,
      sizeDesc: sizeDesc ?? fallback.sizeDesc,
      sizeBytes: sizeBytes ?? fallback.sizeBytes,
      versionName: versionName ?? fallback.versionName,
      versionCode: versionCode ?? fallback.versionCode,
      installsText: installsText ?? fallback.installsText,
      minAge: minAge ?? fallback.minAge,
      sha256: sha256 ?? fallback.sha256,
      detailId: detailId ?? fallback.detailId,
      tagName: tagName ?? fallback.tagName,
    );
  }

  Map<String, dynamic> toJson() => {
    'appId': appId,
    'packageName': packageName,
    'name': name,
    'iconUrl': iconUrl,
    'developer': developer,
    'category': category,
    'shortDescription': shortDescription,
    'rating': rating,
    'sizeDesc': sizeDesc,
    'sizeBytes': sizeBytes,
    'versionName': versionName,
    'versionCode': versionCode,
    'installsText': installsText,
    'minAge': minAge,
    'sha256': sha256,
    'detailId': detailId,
    'tagName': tagName,
  };

  @override
  bool operator ==(Object other) =>
      other is MarketApp &&
      other.appId == appId &&
      other.packageName == packageName;

  @override
  int get hashCode => Object.hash(appId, packageName);
}
