import 'dart:async';

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:pose_native/pose_native.dart';

import '../pose/pose_frame.dart';
import '../widgets/skeleton_painter.dart';

/// Live Capture: camera preview, skeleton overlay, people count, FPS.
/// (RECORD / STOP arrives in milestone 3.)
class LiveCapturePage extends StatefulWidget {
  const LiveCapturePage({super.key});

  @override
  State<LiveCapturePage> createState() => _LiveCapturePageState();
}

enum _CameraState { askingPermission, permissionDenied, starting, running, failed }

class _LiveCapturePageState extends State<LiveCapturePage> {
  StreamSubscription<Map<Object?, Object?>>? _subscription;
  _CameraState _state = _CameraState.askingPermission;
  String? _error;
  PoseFrame? _frame;
  bool _showSkeleton = true;
  String _model = 'lite';
  bool _preferGpu = true;

  @override
  void initState() {
    super.initState();
    _subscription = PoseNative.events.listen(_onEvent, onError: (Object e) {
      setState(() => _error = e.toString());
    });
    _requestPermissionAndStart();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    PoseNative.stop();
    super.dispose();
  }

  Future<void> _requestPermissionAndStart() async {
    setState(() => _state = _CameraState.askingPermission);
    final status = await Permission.camera.request();
    if (!mounted) return;
    if (!status.isGranted) {
      setState(() => _state = _CameraState.permissionDenied);
      return;
    }
    await _start();
  }

  Future<void> _start() async {
    setState(() {
      _state = _CameraState.starting;
      _error = null;
      _frame = null;
    });
    try {
      await PoseNative.start(PoseNativeSettings(model: _model, preferGpu: _preferGpu));
      if (!mounted) return;
      setState(() => _state = _CameraState.running);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _state = _CameraState.failed;
        _error = e.toString();
      });
    }
  }

  void _onEvent(Map<Object?, Object?> event) {
    if (!mounted) return;
    final type = event['type'];
    if (type == 'frame') {
      setState(() => _frame = PoseFrame.fromMap(event));
    } else if (type == 'status' && event['state'] == 'error') {
      setState(() => _error = event['message'] as String?);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('Live Capture'),
        actions: <Widget>[
          IconButton(
            tooltip: _showSkeleton ? 'Hide skeleton' : 'Show skeleton',
            icon: Icon(_showSkeleton ? Icons.visibility : Icons.visibility_off),
            color: _showSkeleton ? Theme.of(context).colorScheme.primary : null,
            onPressed: () => setState(() => _showSkeleton = !_showSkeleton),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Expanded(child: Center(child: _buildPreviewArea())),
            _buildStatsBar(context),
            _buildControls(context),
          ],
        ),
      ),
    );
  }

  Widget _buildPreviewArea() {
    switch (_state) {
      case _CameraState.askingPermission:
        return const _Message(text: 'Asking for camera permission...');
      case _CameraState.permissionDenied:
        return _Message(
          text: 'Camera permission is needed to detect poses.',
          action: FilledButton(
            onPressed: () async {
              final status = await Permission.camera.status;
              if (status.isPermanentlyDenied) {
                await openAppSettings();
              } else {
                await _requestPermissionAndStart();
              }
            },
            child: const Text('Allow camera'),
          ),
        );
      case _CameraState.failed:
        return _Message(
          text: _error ?? 'The camera could not start.',
          action: FilledButton(onPressed: _start, child: const Text('Try again')),
        );
      case _CameraState.starting:
      case _CameraState.running:
        // 3:4 portrait box: same shape as the 4:3 camera stream, so nothing is cropped.
        return AspectRatio(
          aspectRatio: 3 / 4,
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              const PoseCameraPreview(),
              if (_showSkeleton)
                IgnorePointer(child: CustomPaint(painter: SkeletonPainter(frame: _frame))),
              if (_state == _CameraState.starting)
                const Center(child: CircularProgressIndicator()),
            ],
          ),
        );
    }
  }

  Widget _buildStatsBar(BuildContext context) {
    final frame = _frame;
    final people = frame?.poses.length ?? 0;
    final textStyle = Theme.of(context).textTheme.bodyMedium;
    return Container(
      width: double.infinity,
      color: const Color(0xFF15181D),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Wrap(
            spacing: 18,
            runSpacing: 6,
            children: <Widget>[
              _Stat(label: 'People', value: '$people'),
              _Stat(label: 'FPS', value: frame == null ? '-' : frame.fps.toStringAsFixed(1)),
              _Stat(
                label: 'Inference',
                value: frame == null ? '-' : '${frame.inferenceMs.toStringAsFixed(0)} ms',
              ),
              _Stat(label: 'Model', value: frame?.model.toUpperCase() ?? _model.toUpperCase()),
              _Stat(label: 'Runs on', value: frame?.delegate ?? '-'),
            ],
          ),
          if (_error != null && _state == _CameraState.running)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(_error!, style: textStyle?.copyWith(color: Colors.orangeAccent)),
            ),
        ],
      ),
    );
  }

  Widget _buildControls(BuildContext context) {
    final busy = _state == _CameraState.starting;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      child: Row(
        children: <Widget>[
          Expanded(
            child: SegmentedButton<String>(
              segments: const <ButtonSegment<String>>[
                ButtonSegment<String>(value: 'lite', label: Text('Lite')),
                ButtonSegment<String>(value: 'full', label: Text('Full')),
              ],
              selected: <String>{_model},
              onSelectionChanged: busy || _state != _CameraState.running
                  ? null
                  : (Set<String> value) {
                      setState(() => _model = value.first);
                      _start();
                    },
            ),
          ),
          const SizedBox(width: 12),
          FilterChip(
            label: const Text('GPU'),
            selected: _preferGpu,
            onSelected: busy || _state != _CameraState.running
                ? null
                : (bool value) {
                    setState(() => _preferGpu = value);
                    _start();
                  },
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(label, style: theme.textTheme.labelSmall?.copyWith(color: Colors.white60)),
        Text(value, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
      ],
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.text, this.action});

  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(text, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
          if (action != null) ...<Widget>[const SizedBox(height: 16), action!],
        ],
      ),
    );
  }
}
