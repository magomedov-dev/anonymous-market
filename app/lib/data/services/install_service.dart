import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/installed_app.dart';

class InstallService {
  static const MethodChannel _channel = MethodChannel('anonymous_market/native');

  Future<List<InstalledApp>> getInstalledApps() async {
    final raw = await _channel.invokeMethod<List<dynamic>>('getInstalledApps');
    if (raw == null) return const [];
    final result = <InstalledApp>[];
    for (final item in raw) {
      if (item is! Map) continue;
      final map = Map<String, dynamic>.from(item);
      Uint8List? icon;
      final encoded = map['iconBase64'];
      if (encoded is String && encoded.isNotEmpty) {
        try {
          icon = base64Decode(encoded);
        } on FormatException {
          icon = null;
        }
      }
      result.add(
        InstalledApp(
          packageName: map['packageName']?.toString() ?? '',
          versionName: map['versionName']?.toString() ?? '',
          versionCode: (map['versionCode'] as num?)?.toInt() ?? 0,
          label: map['label']?.toString() ?? '',
          isSystem: map['isSystem'] == true,
          iconBytes: icon,
        ),
      );
    }
    return result;
  }

  Future<bool> canInstallPackages() async {
    final value = await _channel.invokeMethod<bool>('canInstallPackages');
    return value ?? true;
  }

  Future<void> openInstallSettings() async {
    await _channel.invokeMethod<void>('openInstallSettings');
  }

  Future<String> installApk(String path) async {
    final result = await _channel.invokeMethod<String>('installApk', {
      'path': path,
    });
    return result ?? 'error';
  }

  Future<bool> openApp(String packageName) async {
    final value = await _channel.invokeMethod<bool>('openApp', {
      'package': packageName,
    });
    return value ?? false;
  }

  Future<bool> uninstallApp(String packageName) async {
    final value = await _channel.invokeMethod<bool>('uninstallApp', {
      'package': packageName,
    });
    return value ?? false;
  }
}
