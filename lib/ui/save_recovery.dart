import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/i18n/app_locale.dart';
import '../engine/game_controller.dart';
import '../engine/save_store.dart';
import 'system_theme.dart';

/// Full-screen recovery gate shown when the persisted save exists but cannot be
/// imported. It intentionally blocks normal gameplay so automatic saving can
/// never overwrite the original data before the player makes an explicit
/// choice.
class CorruptSaveRecoveryScreen extends StatefulWidget {
  const CorruptSaveRecoveryScreen({super.key, required this.controller});

  final GameController controller;

  @override
  State<CorruptSaveRecoveryScreen> createState() =>
      _CorruptSaveRecoveryScreenState();
}

class _CorruptSaveRecoveryScreenState extends State<CorruptSaveRecoveryScreen> {
  bool _retryingLoad = false;
  bool _preserving = false;
  bool _startingNew = false;
  bool _confirmOpen = false;
  String? _actionMessage;
  bool _actionIsError = false;

  bool get _busy => _retryingLoad || _preserving || _startingNew;

  void _setActionMessage(String? message, {required bool isError}) {
    if (!mounted) return;
    setState(() {
      _actionMessage = message;
      _actionIsError = isError;
    });
  }

  Future<void> _retryLoad() async {
    if (_busy || _confirmOpen) return;
    setState(() {
      _retryingLoad = true;
      _actionMessage = null;
      _actionIsError = false;
    });
    final ok = await widget.controller.retryLoadSave();
    if (!mounted) return;
    setState(() {
      _retryingLoad = false;
      if (!ok) {
        _actionIsError = true;
        _actionMessage = widget.controller.corruptSaveRaw == null
            ? AppLocale.t('recovery_missing')
            : AppLocale.t('recovery_retry_failed');
      }
    });
  }

  Future<void> _preserveBackup() async {
    if (_busy || _confirmOpen) return;
    if (widget.controller.corruptSaveRaw == null) {
      _setActionMessage(AppLocale.t('recovery_no_raw'), isError: true);
      return;
    }
    setState(() {
      _preserving = true;
      _actionMessage = null;
      _actionIsError = false;
    });
    final ok = await widget.controller.preserveCorruptSaveBackup();
    if (!mounted) return;
    setState(() {
      _preserving = false;
      _actionIsError = !ok;
      _actionMessage = AppLocale.t(
        ok ? 'recovery_preserve_done' : 'recovery_preserve_failed',
      );
    });
  }

  Future<void> _copyRawSave() async {
    if (_busy || _confirmOpen) return;
    final raw = widget.controller.corruptSaveRaw;
    if (raw == null) {
      _setActionMessage(AppLocale.t('recovery_no_raw'), isError: true);
      return;
    }
    try {
      await Clipboard.setData(ClipboardData(text: raw));
      _setActionMessage(AppLocale.t('recovery_copy_done'), isError: false);
    } catch (_) {
      _setActionMessage(AppLocale.t('recovery_copy_failed'), isError: true);
    }
  }

  Future<void> _confirmStartNewGame() async {
    if (_busy || _confirmOpen) return;
    _confirmOpen = true;
    bool? confirmed;
    try {
      confirmed = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => const _StartNewGameConfirmDialog(),
      );
    } finally {
      _confirmOpen = false;
    }
    if (!mounted || confirmed != true) return;

    setState(() {
      _startingNew = true;
      _actionMessage = null;
      _actionIsError = false;
    });
    final started = await widget.controller.startNewGameAfterCorruptSave();
    if (!mounted) return;
    setState(() {
      _startingNew = false;
      if (!started) {
        _actionIsError = true;
        _actionMessage = AppLocale.t('recovery_backup_failed_start');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final raw = controller.corruptSaveRaw;
    final compactWidth = MediaQuery.sizeOf(context).width < 700;

    return Scaffold(
      backgroundColor: SystemTheme.bg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: compactWidth ? 10 : 20,
            vertical: 8,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 700),
              child: Container(
                key: const Key('corrupt_save_recovery_screen'),
                padding: EdgeInsets.all(compactWidth ? 12 : 18),
                decoration: SystemTheme.systemBox(accent: SystemTheme.danger),
                child: Material(
                  type: MaterialType.transparency,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.gpp_bad_outlined,
                            color: SystemTheme.danger,
                            size: 24,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              AppLocale.t('recovery_title'),
                              style: TextStyle(
                                color: const Color(0xFFFCA5A5),
                                fontSize: compactWidth ? 16 : 20,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          OutlinedButton(
                            key: const Key('recovery_language_toggle'),
                            onPressed: AppLocale.toggle,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: BorderSide(
                                color: SystemTheme.border.withValues(alpha: 0.7),
                              ),
                              minimumSize: const Size(44, 40),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                            ),
                            child: Text(
                              AppLocale.isAr ? 'EN' : 'ع',
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        AppLocale.t('recovery_explanation'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
                          height: 1.35,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      if (controller.saveLoadError != null) ...[
                        const SizedBox(height: 8),
                        _RecoveryInfoBox(
                          text: AppLocale.t('recovery_error', {
                            'e': controller.saveLoadError!,
                          }),
                          color: SystemTheme.danger,
                        ),
                      ],
                      if (raw == null) ...[
                        const SizedBox(height: 8),
                        _RecoveryInfoBox(
                          key: const Key('recovery_missing_box'),
                          text: AppLocale.t('recovery_missing'),
                          color: SystemTheme.gold,
                        ),
                      ],
                      if (_actionMessage != null) ...[
                        const SizedBox(height: 8),
                        _RecoveryInfoBox(
                          key: const Key('recovery_action_message'),
                          text: _actionMessage!,
                          color: _actionIsError
                              ? SystemTheme.danger
                              : SystemTheme.success,
                        ),
                      ],
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        alignment: WrapAlignment.center,
                        children: [
                          ElevatedButton.icon(
                            key: const Key('recovery_retry_load'),
                            onPressed: _busy ? null : _retryLoad,
                            icon: _retryingLoad
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.black,
                                    ),
                                  )
                                : const Icon(Icons.refresh, size: 18),
                            label: Text(
                              AppLocale.t(
                                _retryingLoad
                                    ? 'recovery_retrying_load'
                                    : 'recovery_retry_load',
                              ),
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 11.5,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: SystemTheme.border,
                              foregroundColor: Colors.black,
                              minimumSize: const Size(0, 44),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                            ),
                          ),
                          OutlinedButton.icon(
                            key: const Key('recovery_preserve'),
                            onPressed: _busy || raw == null
                                ? null
                                : _preserveBackup,
                            icon: _preserving
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: SystemTheme.gold,
                                    ),
                                  )
                                : const Icon(Icons.save_alt, size: 18),
                            label: Text(
                              AppLocale.t(
                                _preserving
                                    ? 'recovery_preserving'
                                    : 'recovery_preserve',
                              ),
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 11.5,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: BorderSide(
                                color: SystemTheme.gold.withValues(alpha: 0.75),
                              ),
                              minimumSize: const Size(0, 44),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                            ),
                          ),
                          OutlinedButton.icon(
                            key: const Key('recovery_copy_raw'),
                            onPressed: _busy || raw == null
                                ? null
                                : _copyRawSave,
                            icon: const Icon(Icons.copy_all, size: 18),
                            label: Text(
                              AppLocale.t('recovery_copy_raw'),
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 11.5,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: BorderSide(
                                color: SystemTheme.violet.withValues(alpha: 0.8),
                              ),
                              minimumSize: const Size(0, 44),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                            ),
                          ),
                          OutlinedButton.icon(
                            key: const Key('recovery_start_new'),
                            onPressed: _busy ? null : _confirmStartNewGame,
                            icon: _startingNew
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: SystemTheme.danger,
                                    ),
                                  )
                                : const Icon(
                                    Icons.restart_alt,
                                    size: 18,
                                    color: SystemTheme.danger,
                                  ),
                            label: Text(
                              AppLocale.t('recovery_start_new'),
                              style: const TextStyle(
                                color: SystemTheme.danger,
                                fontWeight: FontWeight.w900,
                                fontSize: 11.5,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: SystemTheme.danger,
                              side: BorderSide(
                                color: SystemTheme.danger.withValues(alpha: 0.8),
                              ),
                              minimumSize: const Size(0, 44),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RecoveryInfoBox extends StatelessWidget {
  const _RecoveryInfoBox({super.key, required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.55)),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: Color.lerp(Colors.white, color, 0.35),
          fontSize: 10.5,
          height: 1.3,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _StartNewGameConfirmDialog extends StatelessWidget {
  const _StartNewGameConfirmDialog();

  @override
  Widget build(BuildContext context) {
    final maxHeight = (MediaQuery.sizeOf(context).height - 24).clamp(
      180.0,
      520.0,
    );
    return Dialog(
      key: const Key('recovery_confirm_dialog'),
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 460, maxHeight: maxHeight),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: SystemTheme.systemBox(accent: SystemTheme.danger),
          child: Material(
            type: MaterialType.transparency,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.warning_amber_rounded,
                        color: SystemTheme.danger,
                        size: 22,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          AppLocale.t('recovery_confirm_title'),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    AppLocale.t('recovery_confirm_body'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    AppLocale.t('recovery_confirm_note'),
                    style: const TextStyle(
                      color: SystemTheme.gold,
                      fontSize: 10.5,
                      height: 1.3,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.end,
                    children: [
                      OutlinedButton(
                        key: const Key('recovery_confirm_cancel'),
                        onPressed: () => Navigator.of(context).pop(false),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          minimumSize: const Size(0, 44),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                        ),
                        child: Text(
                          AppLocale.t('recovery_confirm_cancel'),
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                      ElevatedButton(
                        key: const Key('recovery_confirm_start'),
                        onPressed: () => Navigator.of(context).pop(true),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: SystemTheme.danger,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(0, 44),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                        ),
                        child: Text(
                          AppLocale.t('recovery_confirm_start'),
                          style: const TextStyle(fontWeight: FontWeight.w900),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Non-interrupting save lifecycle indicator shown over gameplay. It reflects
/// real [SaveStore] state, never claims success before confirmation, and only
/// shows a transient success pill after a previously visible issue clears.
class SaveStatusIndicator extends StatefulWidget {
  const SaveStatusIndicator({super.key, required this.controller});

  final GameController controller;

  @override
  State<SaveStatusIndicator> createState() => _SaveStatusIndicatorState();
}

class _SaveStatusIndicatorState extends State<SaveStatusIndicator> {
  bool _hadIssue = false;
  bool _showSuccess = false;
  bool _retrying = false;
  bool _detailsOpen = false;
  Timer? _successTimer;

  @override
  void initState() {
    super.initState();
    SaveStore.changes.addListener(_onSaveStoreChanged);
  }

  @override
  void dispose() {
    SaveStore.changes.removeListener(_onSaveStoreChanged);
    _successTimer?.cancel();
    super.dispose();
  }

  bool _inWarningState() {
    return SaveStore.saveStatus == SaveStatus.failed ||
        SaveStore.saveStatus == SaveStatus.retrying ||
        SaveStore.lastError != null;
  }

  bool _isConfirmedClean() {
    return !SaveStore.hasPendingSave &&
        SaveStore.saveStatus == SaveStatus.idle &&
        SaveStore.lastError == null;
  }

  void _onSaveStoreChanged() {
    if (!mounted) return;
    if (_inWarningState()) {
      _hadIssue = true;
      if (_showSuccess) {
        _successTimer?.cancel();
        _showSuccess = false;
      }
      setState(() {});
      return;
    }
    if (_hadIssue && _isConfirmedClean()) {
      _hadIssue = false;
      _successTimer?.cancel();
      _successTimer = Timer(const Duration(milliseconds: 2400), () {
        if (mounted) setState(() => _showSuccess = false);
      });
      setState(() => _showSuccess = true);
      return;
    }
    if (!_isConfirmedClean() && _showSuccess) {
      _successTimer?.cancel();
      _showSuccess = false;
    }
    setState(() {});
  }

  Future<void> _retrySave() async {
    if (_retrying) return;
    setState(() => _retrying = true);
    await widget.controller.retryPendingSave();
    if (!mounted) return;
    setState(() => _retrying = false);
  }

  Future<void> _openDetails() async {
    if (_detailsOpen) return;
    _detailsOpen = true;
    bool? retryRequested;
    try {
      retryRequested = await showDialog<bool>(
        context: context,
        builder: (_) => const _SaveDetailsDialog(),
      );
    } finally {
      _detailsOpen = false;
    }
    if (!mounted) return;
    if (retryRequested == true) {
      await _retrySave();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_showSuccess) {
      return _buildPill(
        key: const Key('save_status_success'),
        accent: SystemTheme.success,
        icon: Icons.cloud_done_outlined,
        title: AppLocale.t('save_success'),
        subtitle: null,
        onTap: null,
      );
    }

    final status = SaveStore.saveStatus;
    final pending = SaveStore.hasPendingSave;
    final hasError = SaveStore.lastError != null;
    final failed = status == SaveStatus.failed || (!pending && hasError);

    if (failed) {
      return _buildPill(
        key: const Key('save_status_failed'),
        accent: SystemTheme.danger,
        icon: Icons.cloud_off_outlined,
        title: AppLocale.t('save_warning_title'),
        subtitle: AppLocale.t('save_failed_progress_warning'),
        onTap: _openDetails,
        trailing: Padding(
          padding: const EdgeInsetsDirectional.only(start: 6),
          child: ElevatedButton.icon(
            key: const Key('save_warning_retry'),
            onPressed: _retrying ? null : _retrySave,
            icon: _retrying
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.black,
                    ),
                  )
                : const Icon(Icons.refresh, size: 16),
            label: Text(
              AppLocale.t('save_retry'),
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 10.5),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: SystemTheme.danger,
              foregroundColor: Colors.white,
              disabledBackgroundColor: SystemTheme.danger.withValues(alpha: 0.45),
              disabledForegroundColor: Colors.white70,
              minimumSize: const Size(0, 40),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            ),
          ),
        ),
      );
    }

    if (pending || status == SaveStatus.saving || status == SaveStatus.retrying) {
      final retrying = status == SaveStatus.retrying;
      return _buildPill(
        key: const Key('save_status_pending'),
        accent: SystemTheme.gold,
        leading:
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: SystemTheme.gold,
              ),
            ),
        icon: null,
        title: AppLocale.t(
          retrying ? 'save_pending_retry' : 'save_saving',
        ),
        subtitle: null,
        onTap: _openDetails,
      );
    }

    return const SizedBox.shrink();
  }

  Widget _buildPill({
    required Key key,
    required Color accent,
    required String title,
    required String? subtitle,
    required VoidCallback? onTap,
    IconData? icon,
    Widget? leading,
    Widget? trailing,
  }) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 460),
      child: Container(
        key: key,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xEB0B1222),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: accent.withValues(alpha: 0.78), width: 1.3),
          boxShadow: [
            BoxShadow(
              color: accent.withValues(alpha: 0.18),
              blurRadius: 12,
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              fit: FlexFit.loose,
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      leading ??
                          (icon != null
                              ? Icon(icon, color: accent, size: 18)
                              : const SizedBox.shrink()),
                      const SizedBox(width: 8),
                      Flexible(
                        fit: FlexFit.loose,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w900,
                                height: 1.15,
                              ),
                            ),
                            if (subtitle != null) ...[
                              const SizedBox(height: 1),
                              Text(
                                subtitle,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 9.5,
                                  height: 1.2,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}

class _SaveDetailsDialog extends StatelessWidget {
  const _SaveDetailsDialog();

  @override
  Widget build(BuildContext context) {
    return Dialog(
      key: const Key('save_details_dialog'),
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 440,
          maxHeight: (MediaQuery.sizeOf(context).height - 24).clamp(
            160.0,
            460.0,
          ),
        ),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: SystemTheme.systemBox(accent: SystemTheme.gold),
          child: Material(
            type: MaterialType.transparency,
            child: ValueListenableBuilder<int>(
              valueListenable: SaveStore.changes,
              builder: (_, _, _) {
                final pending = SaveStore.hasPendingSave;
                final failed =
                    SaveStore.saveStatus == SaveStatus.failed ||
                    (!pending && SaveStore.lastError != null);
                final body = AppLocale.t(
                  failed
                      ? 'save_details_body_failed'
                      : 'save_details_body_pending',
                );
                return SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(
                            failed
                                ? Icons.cloud_off_outlined
                                : Icons.cloud_sync_outlined,
                            color: failed
                                ? SystemTheme.danger
                                : SystemTheme.gold,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              AppLocale.t('save_details_title'),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        body,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          height: 1.35,
                        ),
                      ),
                      if (SaveStore.lastError != null) ...[
                        const SizedBox(height: 8),
                        _RecoveryInfoBox(
                          text: AppLocale.t('save_details_error', {
                            'e': SaveStore.lastError!,
                          }),
                          color: failed
                              ? SystemTheme.danger
                              : SystemTheme.gold,
                        ),
                      ],
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        alignment: WrapAlignment.end,
                        children: [
                          OutlinedButton(
                            key: const Key('save_details_close'),
                            onPressed: () => Navigator.of(context).pop(false),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              minimumSize: const Size(0, 44),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                            ),
                            child: Text(
                              AppLocale.t('save_details_close'),
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          ElevatedButton.icon(
                            key: const Key('save_details_retry'),
                            onPressed: () => Navigator.of(context).pop(true),
                            icon: const Icon(Icons.refresh, size: 17),
                            label: Text(
                              AppLocale.t('save_retry'),
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: SystemTheme.gold,
                              foregroundColor: Colors.black,
                              minimumSize: const Size(0, 44),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
