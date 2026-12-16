import 'dart:typed_data';

class InstalledApp {
  const InstalledApp({
    required this.packageName,
    required this.versionName,
    required this.versionCode,
    required this.label,
    required this.isSystem,
    this.iconBytes,
  });

  final String packageName;
  final String versionName;
  final int versionCode;
  final String label;
  final bool isSystem;
  final Uint8List? iconBytes;
}

class DownloadTask {
  DownloadTask({
    required this.appId,
    required this.packageName,
    required this.appName,
    required this.url,
    required this.status,
    this.versionName,
    this.sha256,
    this.expectedSize,
    this.progress = 0,
    this.receivedBytes = 0,
    this.totalBytes,
    this.filePath,
    this.error,
  });

  final String appId;
  final String packageName;
  final String appName;
  final String url;
  final String? versionName;
  final String? sha256;
  final int? expectedSize;

  DownloadStatus status;
  double progress;
  int receivedBytes;
  int? totalBytes;
  String? filePath;
  String? error;

  bool get isActive =>
      status == DownloadStatus.queued ||
      status == DownloadStatus.downloading ||
      status == DownloadStatus.verifying;
}

enum DownloadStatus {
  queued,
  downloading,
  verifying,
  completed,
  failed,
  canceled,
}
