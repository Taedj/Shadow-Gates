import 'dart:convert';

import 'package:flutter/services.dart';

const _indexHosts = {'raw.githubusercontent.com', 'github.com'};
const apkUpdateLimit = 384 * 1024 * 1024;

bool validUpdateIndexUrl(String value) =>
    _secureUrl(value, _indexHosts) != null;

Uri? _secureUrl(String input, Set<String> hosts) {
  final uri = Uri.tryParse(input);
  if (uri == null ||
      uri.scheme != 'https' ||
      !hosts.contains(uri.host) ||
      uri.userInfo.isNotEmpty ||
      uri.hasFragment ||
      uri.port != 443) {
    return null;
  }
  return uri;
}

class ApkRelease {
  const ApkRelease._(
    this.name,
    this.code,
    this.size,
    this.url,
    this.sha256,
    this.notesEn,
    this.notesAr,
  );

  final String name;
  final int code;
  final int size;
  final Uri url;
  final String sha256;
  final String notesEn;
  final String notesAr;

  static ApkRelease? parse(
    String source, {
    required String packageId,
    required int installedCode,
    required int sdk,
  }) {
    final data = jsonDecode(source);
    if (data is! Map<String, dynamic> ||
        data['schemaVersion'] != 1 ||
        data['channel'] != 'development' ||
        data['packageId'] != packageId) {
      throw const FormatException('Invalid release index.');
    }
    final code = data['versionCode'];
    final name = data['versionName'];
    final size = data['size'];
    final minSdk = data['minSdk'];
    final hash = data['sha256'];
    final notes = data['notes'];
    final url = _secureUrl(data['url'] is String ? data['url'] : '', {
      'github.com',
    });
    if (code is! int ||
        code < 1 ||
        code > 2100000000 ||
        name is! String ||
        name.trim().isEmpty ||
        name.length > 48 ||
        size is! int ||
        size < 1 ||
        size > apkUpdateLimit ||
        minSdk is! int ||
        minSdk < 1 ||
        hash is! String ||
        !RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(hash) ||
        url == null ||
        !RegExp(r'^/[^/]+/[^/]+/releases/download/[^/]+/[^/]+\.apk$')
            .hasMatch(url.path) ||
        notes is! Map ||
        notes['en'] is! String ||
        notes['ar'] is! String ||
        (notes['en'] as String).length > 1500 ||
        (notes['ar'] as String).length > 1500) {
      throw const FormatException('Invalid release metadata.');
    }
    if (code <= installedCode || minSdk > sdk) return null;
    return ApkRelease._(
      name,
      code,
      size,
      url,
      hash.toLowerCase(),
      notes['en'],
      notes['ar'],
    );
  }
}

class ApkUpdateService {
  ApkUpdateService() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'progress' && call.arguments is int) {
        onProgress?.call((call.arguments as int).clamp(0, 100));
      }
    });
  }

  static const _channel = MethodChannel('shadow_gates/apk_updates');
  static const defaultUrl = String.fromEnvironment(
    'APK_UPDATE_INDEX_URL',
    defaultValue:
        'https://github.com/Taedj/Shadow-Gates/releases/latest/download/update.json',
  );
  void Function(int)? onProgress;

  Future<String> loadUrl() async =>
      await _channel.invokeMethod<String>('getUrl') ?? defaultUrl;

  Future<void> saveUrl(String url) =>
      _channel.invokeMethod<void>('setUrl', {'url': url});

  Future<ApkRelease?> check(String url) async {
    final result = await _channel.invokeMapMethod<String, Object?>('check', {
      'url': url,
    });
    if (result == null) throw const FormatException('Missing release index.');
    return ApkRelease.parse(
      result['index'] as String,
      packageId: result['packageId'] as String,
      installedCode: result['versionCode'] as int,
      sdk: result['sdk'] as int,
    );
  }

  Future<void> download(ApkRelease release) =>
      _channel.invokeMethod<void>('download', {
        'url': release.url.toString(),
        'size': release.size,
        'versionCode': release.code,
        'sha256': release.sha256,
      });

  Future<void> cancel() => _channel.invokeMethod<void>('cancel');
  Future<bool> install() async =>
      await _channel.invokeMethod<String>('install') == 'opened';

  void dispose() => _channel.setMethodCallHandler(null);
}
