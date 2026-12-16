import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;

import 'appgallery_parser.dart';

class AppGalleryClient {
  AppGalleryClient({http.Client? httpClient})
    : _client = httpClient ?? http.Client();

  static const String userAgent =
      'Mozilla/5.0 (Linux; Android 14; Pixel 7) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36';
  static const String _edgeHost = 'https://web-dre.hispace.dbankcloud.com/edge';
  static const String _referer = 'https://appgallery.huawei.com/';
  static const String _origin = 'https://appgallery.huawei.com';
  static const String _locale = 'ru';
  static const int serviceType = 20;
  static const int _maxConcurrentRequests = 2;
  static const Duration _minRequestGap = Duration(milliseconds: 250);

  final http.Client _client;
  final String _identityId = _generateUuid();
  final Map<String, String> _cookies = {};
  String? _interfaceCode;
  DateTime? _interfaceCodeTime;
  Future<void>? _interfaceCodeFuture;
  int _activeRequests = 0;
  final List<Completer<void>> _requestQueue = [];
  DateTime _lastRequestStarted = DateTime.fromMillisecondsSinceEpoch(0);

  static String _generateUuid() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  Map<String, String> _headers({int? timestamp, bool jsonBody = false}) {
    final headers = <String, String>{
      'User-Agent': userAgent,
      'Referer': _referer,
      'Origin': _origin,
      'Accept': 'application/json, text/plain, */*',
      'Identity-Id': _identityId,
      'Interface-Code':
          '${_interfaceCode ?? 'null'}_${timestamp ?? DateTime.now().millisecondsSinceEpoch}',
    };
    if (jsonBody) headers['Content-Type'] = 'application/json';
    if (_cookies.isNotEmpty) {
      headers['Cookie'] = _cookies.entries
          .map((entry) => '${entry.key}=${entry.value}')
          .join('; ');
    }
    return headers;
  }

  void _captureCookies(http.BaseResponse response) {
    final values =
        response.headersSplitValues['set-cookie'] ??
        (response.headers['set-cookie'] != null
            ? [response.headers['set-cookie']!]
            : const <String>[]);
    for (final raw in values) {
      for (final part in raw.split(RegExp(r',(?=[^;,]+=)'))) {
        final pair = part.split(';').first.trim();
        final index = pair.indexOf('=');
        if (index <= 0) continue;
        final name = pair.substring(0, index).trim();
        final value = pair.substring(index + 1).trim();
        if (name.isNotEmpty) _cookies[name] = value;
      }
    }
  }

  Future<T> _gated<T>(Future<T> Function() action) async {
    if (_activeRequests >= _maxConcurrentRequests) {
      final waiter = Completer<void>();
      _requestQueue.add(waiter);
      await waiter.future;
    }
    _activeRequests++;
    try {
      final elapsed = DateTime.now().difference(_lastRequestStarted);
      if (elapsed < _minRequestGap) {
        await Future<void>.delayed(_minRequestGap - elapsed);
      }
      _lastRequestStarted = DateTime.now();
      return await action();
    } finally {
      _activeRequests--;
      if (_requestQueue.isNotEmpty) {
        _requestQueue.removeAt(0).complete();
      }
    }
  }

  Future<void> _ensureInterfaceCode({bool force = false}) {
    final issued = _interfaceCodeTime;
    if (!force &&
        _interfaceCode != null &&
        issued != null &&
        DateTime.now().difference(issued) < const Duration(minutes: 10)) {
      return Future<void>.value();
    }
    final pending = _interfaceCodeFuture;
    if (pending != null) return pending;
    final future = _fetchInterfaceCode();
    _interfaceCodeFuture = future;
    return future.whenComplete(() {
      if (identical(_interfaceCodeFuture, future)) {
        _interfaceCodeFuture = null;
      }
    });
  }

  Future<void> _fetchInterfaceCode() async {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final uri = Uri.parse(
      '$_edgeHost/webedge/getInterfaceCode?zone=&locale=$_locale',
    );
    final headers = _headers(timestamp: timestamp, jsonBody: true);
    final response = await _gated(
      () => _client
          .post(
            uri,
            headers: headers,
            body: jsonEncode({
              'params': <String, dynamic>{},
              'zone': '',
              'locale': _locale,
            }),
          )
          .timeout(const Duration(seconds: 30)),
    );
    _captureCookies(response);
    if (response.statusCode != 200) {
      throw AppGalleryException(
        'Не удалось подключиться к каталогу (${response.statusCode})',
      );
    }
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! String || decoded.isEmpty) {
      throw const AppGalleryException('Каталог временно недоступен');
    }
    _interfaceCode = decoded;
    _interfaceCodeTime = DateTime.now();
  }

  Future<Map<String, dynamic>> _getApi(
    Map<String, String> query, {
    bool retryWithFreshCode = true,
  }) async {
    await _ensureInterfaceCode();
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final uri = Uri.parse('$_edgeHost/uowap/index')
        .replace(queryParameters: {...query, 'zone': '', 'locale': _locale});
    final response = await _gated(
      () => _client
          .get(uri, headers: _headers(timestamp: timestamp))
          .timeout(const Duration(seconds: 30)),
    );
    _captureCookies(response);
    final body = utf8.decode(response.bodyBytes).trim();

    if (response.statusCode == 403 || body.isEmpty) {
      if (retryWithFreshCode) {
        _interfaceCode = null;
        await _ensureInterfaceCode(force: true);
        return _getApi(query, retryWithFreshCode: false);
      }
      throw const AppGalleryException('Каталог отклонил запрос');
    }
    if (response.statusCode != 200) {
      throw AppGalleryException(
        'Сервер каталога вернул код ${response.statusCode}',
      );
    }
    dynamic decoded;
    try {
      decoded = jsonDecode(body);
    } on FormatException {
      throw const AppGalleryException('Некорректный ответ каталога');
    }
    if (decoded is! Map) {
      throw const AppGalleryException('Некорректный ответ каталога');
    }
    final map = Map<String, dynamic>.from(decoded);
    final rtnCode = map['rtnCode'];
    if (rtnCode == 1002) {
      if (retryWithFreshCode) {
        _interfaceCode = null;
        await _ensureInterfaceCode(force: true);
        return _getApi(query, retryWithFreshCode: false);
      }
      throw const AppGalleryException('Ошибка проверки доступа к каталогу');
    }
    if (rtnCode is int && rtnCode != 0) {
      throw AppGalleryException(
        map['rtnDesc']?.toString() ?? 'Ошибка каталога ($rtnCode)',
      );
    }
    return map;
  }

  Future<Map<String, dynamic>> getTemplate() {
    return _getApi({
      'method': 'internal.getTemplate',
      'serviceType': '$serviceType',
    });
  }

  Future<Map<String, dynamic>> getTabDetail({
    required String uri,
    int page = 1,
    int maxResults = 25,
  }) {
    return _getApi({
      'method': 'internal.getTabDetail',
      'serviceType': '$serviceType',
      'reqPageNum': '$page',
      'uri': uri,
      'maxResults': '$maxResults',
    });
  }

  Future<Map<String, dynamic>> searchPage(
    String query, {
    int page = 1,
    int maxResults = 25,
  }) {
    return getTabDetail(
      uri: 'searchApp|$query',
      page: page,
      maxResults: maxResults,
    );
  }

  Future<Map<String, dynamic>> appDetailsPage(String appId) {
    return getTabDetail(uri: 'app|$appId', maxResults: 25);
  }

  static String downloadUrl(String appId) =>
      'https://appgallery.cloud.huawei.com/appdl/$appId';

  void close() {
    _client.close();
  }
}
