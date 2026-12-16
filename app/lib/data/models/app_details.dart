import '../api/parse_utils.dart';
import 'market_app.dart';

class AppReview {
  const AppReview({
    required this.author,
    required this.text,
    required this.time,
    required this.rating,
  });

  final String author;
  final String text;
  final String time;
  final double? rating;

  factory AppReview.fromJson(Map<String, dynamic> json) {
    return AppReview(
      author: parseStringValue(json['nickName']) ?? 'Пользователь',
      text: parseStringValue(json['commentInfo']) ?? '',
      time: parseStringValue(json['commentTime']) ?? '',
      rating: parseDoubleValue(json['stars']),
    );
  }
}

class AppDetails {
  const AppDetails({
    required this.app,
    required this.description,
    required this.screenshots,
    required this.reviews,
    this.whatsNew,
    this.releaseDate,
    this.website,
    this.permissions = const [],
    this.privacyPolicy,
  });

  final MarketApp app;
  final String description;
  final List<String> screenshots;
  final List<AppReview> reviews;
  final String? whatsNew;
  final String? releaseDate;
  final String? website;
  final List<String> permissions;
  final String? privacyPolicy;
}
