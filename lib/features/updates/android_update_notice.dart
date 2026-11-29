import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

const _enabled = bool.fromEnvironment('HOCALIST_WEBSITE_UPDATES');
const _qa = bool.fromEnvironment('HOCALIST_UPDATE_TEST');
const _channel = MethodChannel('hocalist/website_updates');
final _manifestUrl = Uri.parse(
  _qa
      ? 'http://127.0.0.1:48915/latest.json'
      : 'https://www.hocalist.com/download/android-preview/latest',
);

class AndroidUpdateRelease {
  const AndroidUpdateRelease(this.build, this.bytes, this.sha256);

  final int build;
  final int bytes;
  final String sha256;

  static AndroidUpdateRelease? parse(Object? value, int installedBuild) {
    if (value is! Map<String, dynamic>) return null;
    final build = value['build'];
    final bytes = value['bytes'];
    final hash = value['sha256'];
    if (build is! int ||
        build <= installedBuild ||
        bytes is! int ||
        bytes <= 0 ||
        bytes > 250000000 ||
        hash is! String ||
        !RegExp(r'^[0-9a-f]{64}$').hasMatch(hash)) {
      return null;
    }
    return AndroidUpdateRelease(build, bytes, hash);
  }

  Future<bool?> download() => _channel.invokeMethod<bool>('download', {
    'build': build,
    'bytes': bytes,
    'sha256': sha256,
  });
}

class AndroidUpdateNotice extends StatefulWidget {
  const AndroidUpdateNotice({
    required this.navigatorKey,
    required this.child,
    super.key,
  });

  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;

  @override
  State<AndroidUpdateNotice> createState() => _AndroidUpdateNoticeState();
}

class _AndroidUpdateNoticeState extends State<AndroidUpdateNotice>
    with WidgetsBindingObserver {
  // The guest and signed-in shells can replace one another in the same launch.
  static int _presentedBuild = 0;
  DateTime? _lastCheck;
  bool _checking = false;

  bool get _supported =>
      (_enabled || _qa) &&
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android;

  @override
  void initState() {
    super.initState();
    if (!_supported) return;
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_check()));
  }

  @override
  void dispose() {
    if (_supported) WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_check());
  }

  Future<void> _check() async {
    if (!mounted || _checking) return;
    final now = DateTime.now();
    final last = _lastCheck;
    if (last != null && now.difference(last) < const Duration(seconds: 30))
      return;
    _lastCheck = now;
    _checking = true;
    final client = http.Client();
    try {
      final installed = await _channel.invokeMethod<int>('installedBuild');
      if (installed == null || !mounted) return;
      final response = await client
          .get(_manifestUrl)
          .timeout(const Duration(seconds: 6));
      if (response.statusCode != 200 || !mounted) return;
      final release = AndroidUpdateRelease.parse(
        jsonDecode(response.body),
        installed,
      );
      final navigator = widget.navigatorKey.currentState;
      final overlay = navigator?.overlay;
      if (release == null ||
          release.build <= _presentedBuild ||
          navigator == null ||
          overlay == null ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
        return;
      }
      _presentedBuild = release.build;
      unawaited(
        navigator.push<void>(
          DialogRoute<void>(
            context: overlay.context,
            barrierDismissible: false,
            builder: (_) => _UpdateDialog(release: release),
          ),
        ),
      );
    } catch (_) {
      // A version check should never block the app when offline.
    } finally {
      client.close();
      _checking = false;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _UpdateDialog extends StatefulWidget {
  const _UpdateDialog({required this.release});
  final AndroidUpdateRelease release;

  @override
  State<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<_UpdateDialog> {
  bool _busy = false;
  bool _downloaded = false;
  bool _needsPermission = false;
  String? _message;

  Future<void> _update() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      if (!_downloaded) {
        if (await widget.release.download() != true)
          throw StateError('Download unavailable');
        if (!mounted) return;
        setState(() => _downloaded = true);
      }
      final opened = await _channel.invokeMethod<bool>('install');
      if (!mounted) return;
      setState(() => _needsPermission = opened == false);
    } on PlatformException catch (error) {
      if (!mounted) return;
      setState(() {
        if (error.code == 'update_unavailable') _downloaded = false;
        _message = _downloaded
            ? 'Couldn’t open the Android installer. Try again.'
            : 'Couldn’t download the update. Check your connection and try again.';
      });
    } catch (_) {
      if (mounted)
        setState(() => _message = 'The update is unavailable. Try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openSettings() async {
    try {
      await _channel.invokeMethod<bool>('settings');
    } catch (_) {
      if (mounted) {
        setState(() => _message = 'Couldn’t open Android settings.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = (widget.release.bytes / 1000000).toStringAsFixed(1);
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        scrollable: true,
        title: const Text('Update available'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _downloaded
                  ? 'Hocalist build ${widget.release.build} is ready to install.'
                  : 'Download Hocalist build ${widget.release.build} ($size MB).',
            ),
            if (_busy && !_downloaded) ...[
              const SizedBox(height: 16),
              const LinearProgressIndicator(
                semanticsLabel: 'Downloading update',
              ),
            ],
            if (_needsPermission) ...[
              const SizedBox(height: 12),
              const Text(
                'Allow Hocalist to install updates in Android settings, then come back to install.',
              ),
              TextButton(
                onPressed: _busy ? null : _openSettings,
                child: const Text('Android settings'),
              ),
            ],
            if (_message case final message?) ...[
              const SizedBox(height: 12),
              Text(message),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
            child: const Text('Later'),
          ),
          FilledButton(
            onPressed: _busy ? null : _update,
            child: Text(_downloaded ? 'Install update' : 'Download update'),
          ),
        ],
      ),
    );
  }
}
