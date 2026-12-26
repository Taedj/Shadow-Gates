import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/i18n/app_locale.dart';
import '../engine/apk_update_service.dart';
import 'system_theme.dart';

class ApkUpdateButton extends StatefulWidget {
  const ApkUpdateButton({super.key});

  @override
  State<ApkUpdateButton> createState() => _ApkUpdateButtonState();
}

class _ApkUpdateButtonState extends State<ApkUpdateButton> {
  final _service = ApkUpdateService();
  String _url = '';
  bool _busy = true;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    try {
      _url = await _service.loadUrl();
      if (mounted && validUpdateIndexUrl(_url)) await _check();
    } on Exception {
      // An unavailable index must never block entry into the game.
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _message(String key) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(AppLocale.t(key))));
  }

  Future<void> _check({bool manual = false}) async {
    final release = await _service
        .check(_url)
        .timeout(const Duration(seconds: 10));
    if (!mounted) return;
    if (release == null) {
      if (manual) _message('update_current');
      return;
    }
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _UpdateDialog(release: release, service: _service),
    );
  }

  Future<void> _configure() async {
    var input = _url;
    final answer = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(AppLocale.t('update_settings')),
        content: SizedBox(
          width: 420,
          child: TextFormField(
            initialValue: input,
            onChanged: (text) => input = text,
            textDirection: TextDirection.ltr,
            keyboardType: TextInputType.url,
            autocorrect: false,
            decoration: InputDecoration(
              labelText: AppLocale.t('update_url'),
              hintText:
                  'https://github.com/…/releases/latest/download/update.json',
              helperText: AppLocale.t('update_disable'),
              helperMaxLines: 2,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(AppLocale.t('recovery_confirm_cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, input.trim()),
            child: Text(AppLocale.t('update_check')),
          ),
        ],
      ),
    );
    if (!mounted || answer == null) return;
    if (answer.isNotEmpty && !validUpdateIndexUrl(answer)) {
      _message('update_bad_url');
      return;
    }
    setState(() => _busy = true);
    try {
      await _service.saveUrl(answer);
      _url = answer;
      if (answer.isNotEmpty && mounted) await _check(manual: true);
    } on Exception {
      _message('update_check_failed');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _service.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: AppLocale.t('update_settings'),
    onPressed: _busy ? null : _configure,
    icon: const Icon(Icons.system_update, color: SystemTheme.border),
  );
}

enum _Stage { offer, downloading, canceling, installing, error }

class _UpdateDialog extends StatefulWidget {
  const _UpdateDialog({required this.release, required this.service});
  final ApkRelease release;
  final ApkUpdateService service;

  @override
  State<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<_UpdateDialog> {
  _Stage _stage = _Stage.offer;
  int _percent = 0;
  String _error = 'update_failed';
  bool _verified = false;

  Future<void> _update() async {
    try {
      if (!_verified) {
        setState(() {
          _stage = _Stage.downloading;
          _percent = 0;
        });
        widget.service.onProgress = (value) {
          if (mounted) setState(() => _percent = value);
        };
        await widget.service.download(widget.release);
        if (!mounted) return;
        if (_stage == _Stage.canceling) {
          Navigator.pop(context);
          return;
        }
        _verified = true;
      }
      setState(() => _stage = _Stage.installing);
      final opened = await widget.service.install();
      if (!mounted) return;
      if (opened) {
        Navigator.pop(context);
      } else {
        setState(() {
          _error = 'update_permission';
          _stage = _Stage.error;
        });
      }
    } on PlatformException catch (error) {
      if (!mounted) return;
      if (error.code == 'canceled') {
        Navigator.pop(context);
      } else {
        setState(() {
          _error = 'update_failed';
          _stage = _Stage.error;
        });
      }
    }
  }

  @override
  void dispose() {
    widget.service.onProgress = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final release = widget.release;
    final canChoose = _stage == _Stage.offer || _stage == _Stage.error;
    return PopScope(
      canPop: canChoose,
      child: AlertDialog(
        scrollable: true,
        title: Text(AppLocale.t('update_available')),
        content: SizedBox(
          width: 420,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'v${release.name} (${release.code}) · ${(release.size / 1048576).toStringAsFixed(1)} MiB',
                textDirection: TextDirection.ltr,
              ),
              const SizedBox(height: 10),
              if (canChoose)
                Text(AppLocale.isAr ? release.notesAr : release.notesEn),
              if (_stage == _Stage.error) Text(AppLocale.t(_error)),
              if (!canChoose) ...[
                LinearProgressIndicator(
                  value: _stage == _Stage.downloading ? _percent / 100 : null,
                ),
                Text(
                  _stage == _Stage.installing
                      ? AppLocale.t('update_installing')
                      : '$_percent%',
                ),
              ],
            ],
          ),
        ),
        actions: [
          if (canChoose) ...[
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(AppLocale.t('update_later')),
            ),
            FilledButton(
              onPressed: _update,
              child: Text(AppLocale.t('update_accept')),
            ),
          ] else if (_stage == _Stage.downloading)
            TextButton(
              onPressed: () {
                setState(() => _stage = _Stage.canceling);
                widget.service.cancel();
              },
              child: Text(AppLocale.t('recovery_confirm_cancel')),
            ),
        ],
      ),
    );
  }
}
