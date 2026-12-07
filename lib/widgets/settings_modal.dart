import 'package:material_ui/material_ui.dart';
import 'package:ipo_radar_monitor/models/models.dart';
import 'package:ipo_radar_monitor/theme/app_theme.dart';

/// Opens [SettingsModal] as a centered dialog on desktop (`>= 600px`) or a
/// scrollable modal bottom sheet on mobile (`< 600px`).
Future<void> showSettingsModal(
  BuildContext context, {
  required DataSourceConfig initialConfig,
  required ValueChanged<DataSourceConfig> onSave,
  Future<({bool success, String message})> Function(DataSourceConfig)?
      onTestConnection,
  VoidCallback? onDownloadApk,
}) {
  final isDesktop =
      MediaQuery.sizeOf(context).width >= AppTheme.mobileBreakpoint;

  if (isDesktop) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 24,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560, maxHeight: 720),
            child: SingleChildScrollView(
              child: SettingsModal(
                initialConfig: initialConfig,
                onSave: onSave,
                onTestConnection: onTestConnection,
                onDownloadApk: onDownloadApk,
              ),
            ),
          ),
        );
      },
    );
  }

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (sheetContext) {
      final viewInsets = MediaQuery.viewInsetsOf(sheetContext);
      return Padding(
        padding: EdgeInsets.only(bottom: viewInsets.bottom),
        child: SingleChildScrollView(
          child: SettingsModal(
            initialConfig: initialConfig,
            onSave: onSave,
            onTestConnection: onTestConnection,
            onDownloadApk: onDownloadApk,
          ),
        ),
      );
    },
  );
}

/// Pure, callback-driven configuration form for Demo vs Live JSON/REST API
/// data sources, Bearer API Key authentication, connection testing, and
/// Android APK download settings.
class SettingsModal extends StatefulWidget {
  final DataSourceConfig initialConfig;
  final ValueChanged<DataSourceConfig> onSave;
  final Future<({bool success, String message})> Function(DataSourceConfig)?
      onTestConnection;
  final VoidCallback? onDownloadApk;

  const SettingsModal({
    super.key,
    required this.initialConfig,
    required this.onSave,
    this.onTestConnection,
    this.onDownloadApk,
  });

  @override
  State<SettingsModal> createState() => _SettingsModalState();
}

class _SettingsModalState extends State<SettingsModal> {
  late DataSourceMode _mode;
  late final TextEditingController _endpointController;
  late final TextEditingController _apiKeyController;
  late final TextEditingController _apkUrlController;

  bool _obscureApiKey = true;
  bool _isTesting = false;
  String? _endpointError;
  ({bool success, String message})? _testResult;

  @override
  void initState() {
    super.initState();
    _mode = widget.initialConfig.mode;
    _endpointController = TextEditingController(
      text: widget.initialConfig.endpointUrl,
    );
    _apiKeyController = TextEditingController(
      text: widget.initialConfig.apiKey,
    );
    final initialApk = widget.initialConfig.apkDownloadUrl.trim().isEmpty
        ? DataSourceConfig.defaultApkDownloadUrl
        : widget.initialConfig.apkDownloadUrl;
    _apkUrlController = TextEditingController(text: initialApk);
  }

  @override
  void dispose() {
    _endpointController.dispose();
    _apiKeyController.dispose();
    _apkUrlController.dispose();
    super.dispose();
  }

  DataSourceConfig _buildDraftConfig() {
    final rawApk = _apkUrlController.text.trim();
    return DataSourceConfig(
      mode: _mode,
      endpointUrl: _endpointController.text.trim(),
      apiKey: _apiKeyController.text.trim(),
      apkDownloadUrl:
          rawApk.isEmpty ? DataSourceConfig.defaultApkDownloadUrl : rawApk,
    );
  }

  bool _validateForLive(DataSourceConfig draft) {
    if (_mode == DataSourceMode.live && !draft.hasValidLiveEndpoint) {
      setState(() {
        _endpointError =
            'Enter a valid http:// or https:// JSON endpoint URL.';
      });
      return false;
    }
    if (_endpointError != null) {
      setState(() => _endpointError = null);
    }
    return true;
  }

  Future<void> _handleTestConnection() async {
    final draft = _buildDraftConfig();
    if (!_validateForLive(draft)) {
      setState(() {
        _testResult = (
          success: false,
          message: 'Invalid Live URL — must start with http:// or https://',
        );
      });
      return;
    }

    if (widget.onTestConnection == null) {
      setState(() {
        _testResult = (
          success: true,
          message: _mode == DataSourceMode.demo
              ? 'Demo seed dataset ready.'
              : 'Endpoint URL format is valid.',
        );
      });
      return;
    }

    setState(() {
      _isTesting = true;
      _testResult = null;
    });

    try {
      final result = await widget.onTestConnection!(draft);
      if (!mounted) return;
      setState(() {
        _isTesting = false;
        _testResult = result;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isTesting = false;
        _testResult = (success: false, message: 'Connection failed: $error');
      });
    }
  }

  void _handleSave() {
    final draft = _buildDraftConfig();
    if (!_validateForLive(draft)) {
      return;
    }
    widget.onSave(draft);
    final navigator = Navigator.maybeOf(context);
    if (navigator != null && navigator.canPop()) {
      navigator.pop();
    }
  }

  void _handleCancel() {
    final navigator = Navigator.maybeOf(context);
    if (navigator != null && navigator.canPop()) {
      navigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = IpoColors.of(context);
    final isLive = _mode == DataSourceMode.live;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header
          Row(
            children: [
              Icon(Icons.tune_rounded, color: colors.accent, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Data Source & App Settings',
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 16.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Switch between Demo seed data and your live IPO Radar JSON API.',
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Close',
                onPressed: _handleCancel,
                icon: Icon(Icons.close_rounded, color: colors.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Divider(color: colors.border),
          const SizedBox(height: 16),

          // Data Source Mode Toggle
          Text(
            'Data Source Mode',
            style: TextStyle(
              color: colors.textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _ModeOptionTile(
                  key: const Key('settings_mode_demo'),
                  icon: Icons.dataset_outlined,
                  title: 'Demo / Seed Data',
                  subtitle: 'Instant built-in feed',
                  selected: !isLive,
                  onTap: () {
                    setState(() {
                      _mode = DataSourceMode.demo;
                      _endpointError = null;
                      _testResult = null;
                    });
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ModeOptionTile(
                  key: const Key('settings_mode_live'),
                  icon: Icons.cloud_sync_outlined,
                  title: 'Live Endpoint (JSON/REST)',
                  subtitle: 'Custom REST feed',
                  selected: isLive,
                  onTap: () {
                    setState(() {
                      _mode = DataSourceMode.live;
                      _testResult = null;
                    });
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // API Endpoint URL
          Text(
            'API Endpoint URL',
            style: TextStyle(
              color: isLive ? colors.textPrimary : colors.textSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            key: const Key('settings_endpoint_input'),
            controller: _endpointController,
            enabled: isLive,
            keyboardType: TextInputType.url,
            style: AppTheme.monoStyle(
              context,
              fontSize: 13,
              color: isLive ? colors.textPrimary : colors.textSecondary,
            ),
            onChanged: (_) {
              if (_endpointError != null) {
                setState(() => _endpointError = null);
              }
            },
            decoration: InputDecoration(
              hintText: 'https://your-host.example/api/ipo-radar.json',
              errorText: _endpointError,
              prefixIcon: Icon(
                Icons.link_rounded,
                size: 18,
                color: isLive ? colors.accent : colors.textSecondary,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(
                  color: isLive
                      ? colors.accent.withValues(alpha: 0.65)
                      : colors.border,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Bearer Token / API Key
          Text(
            'Bearer Token / API Key (Optional)',
            style: TextStyle(
              color: isLive ? colors.textPrimary : colors.textSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            key: const Key('settings_apikey_input'),
            controller: _apiKeyController,
            enabled: isLive,
            obscureText: _obscureApiKey,
            style: AppTheme.monoStyle(
              context,
              fontSize: 13,
              color: isLive ? colors.textPrimary : colors.textSecondary,
            ),
            decoration: InputDecoration(
              hintText: 'Optional Authorization: Bearer <token>',
              prefixIcon: Icon(
                Icons.key_rounded,
                size: 18,
                color: colors.textSecondary,
              ),
              suffixIcon: IconButton(
                key: const Key('settings_apikey_visibility_btn'),
                tooltip: _obscureApiKey ? 'Show API key' : 'Hide API key',
                onPressed: isLive
                    ? () => setState(() => _obscureApiKey = !_obscureApiKey)
                    : null,
                icon: Icon(
                  _obscureApiKey
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 18,
                  color: colors.textSecondary,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Latest Android APK URL
          Text(
            'Latest Android APK URL',
            style: TextStyle(
              color: colors.textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            key: const Key('settings_apk_url_input'),
            controller: _apkUrlController,
            keyboardType: TextInputType.url,
            style: AppTheme.monoStyle(context, fontSize: 13),
            decoration: InputDecoration(
              hintText: DataSourceConfig.defaultApkDownloadUrl,
              prefixIcon: Icon(
                Icons.android_rounded,
                size: 18,
                color: colors.positive,
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Test Connection + Download Latest APK actions
          Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              OutlinedButton.icon(
                key: const Key('settings_test_btn'),
                onPressed: _isTesting ? null : _handleTestConnection,
                style: OutlinedButton.styleFrom(
                  foregroundColor: colors.accent,
                  side: BorderSide(color: colors.accent.withValues(alpha: 0.5)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                icon: _isTesting
                    ? SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: colors.accent,
                        ),
                      )
                    : const Icon(Icons.wifi_tethering_rounded, size: 17),
                label: Text(_isTesting ? 'Testing...' : 'Test Connection'),
              ),
              OutlinedButton.icon(
                key: const Key('settings_download_apk_btn'),
                onPressed: widget.onDownloadApk,
                style: OutlinedButton.styleFrom(
                  foregroundColor: colors.positive,
                  side: BorderSide(
                    color: colors.positive.withValues(alpha: 0.5),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                icon: const Icon(Icons.download_rounded, size: 17),
                label: const Text('Download Latest APK'),
              ),
            ],
          ),

          if (_testResult != null) ...[
            const SizedBox(height: 12),
            Container(
              key: const Key('settings_test_status'),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: _testResult!.success
                    ? colors.positiveBg
                    : colors.negativeBg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: (_testResult!.success
                          ? colors.positive
                          : colors.negative)
                      .withValues(alpha: 0.5),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    _testResult!.success
                        ? Icons.check_circle_outline_rounded
                        : Icons.error_outline_rounded,
                    size: 16,
                    color: _testResult!.success
                        ? colors.positive
                        : colors.negative,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _testResult!.message,
                      style: TextStyle(
                        color: _testResult!.success
                            ? colors.positive
                            : colors.negative,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 18),
          Divider(color: colors.border),
          const SizedBox(height: 14),

          // Footer Cancel + Save
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TextButton(
                key: const Key('settings_cancel_btn'),
                onPressed: _handleCancel,
                child: const Text('Cancel'),
              ),
              FilledButton.icon(
                key: const Key('settings_save_btn'),
                onPressed: _handleSave,
                style: FilledButton.styleFrom(
                  backgroundColor: colors.accent,
                  foregroundColor: Theme.of(context).colorScheme.onPrimary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                icon: const Icon(Icons.save_rounded, size: 17),
                label: const Text('Save Settings'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ModeOptionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  const _ModeOptionTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = IpoColors.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? colors.accentBg : colors.surfaceSubtle,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? colors.accent : colors.border,
            width: selected ? 1.4 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 18,
              color: selected ? colors.accent : colors.textSecondary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: selected ? colors.accent : colors.textPrimary,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: colors.textSecondary,
                      fontSize: 11,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
