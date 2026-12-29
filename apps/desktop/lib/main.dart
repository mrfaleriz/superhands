import 'dart:async';

import 'package:flutter/material.dart';
import 'package:superhands_theme/superhands_theme.dart';

import 'src/input/desktop_control_bridge.dart';
import 'src/server/desktop_ws_server.dart';
import 'src/ui/desktop_home_page.dart';
import 'src/window/global_stop_hotkey.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SuperHandsDesktopApp());
}

/// Root Flutter widget for the SuperHands Windows receiver app.
class SuperHandsDesktopApp extends StatefulWidget {
  const SuperHandsDesktopApp({
    this.controller,
    super.key,
  });

  final DesktopServerController? controller;

  @override
  State<SuperHandsDesktopApp> createState() => _SuperHandsDesktopAppState();
}

class _SuperHandsDesktopAppState extends State<SuperHandsDesktopApp> {
  late final DesktopServerController _controller;
  DesktopControlBridge? _controlBridge;
  GlobalStopHotkey? _stopHotkey;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    if (widget.controller != null) {
      _controller = widget.controller!;
      _ownsController = false;
    } else {
      DesktopWsServer? wsServer;
      final bridge = DesktopControlBridge(
        startForegroundWatcher: true,
        onStatusChanged: ({
          required bool paused,
          required bool youtubeMode,
          required String foregroundTitle,
          required bool textBoxFocused,
        }) {
          wsServer?.sendStatus(
            paused: paused,
            youtubeMode: youtubeMode,
            foregroundTitle: foregroundTitle,
            textBoxFocused: textBoxFocused,
          );
        },
      );
      wsServer = DesktopWsServer(
        onAuthenticatedMessage: bridge.handleMessage,
        onClientConnected: bridge.pushCurrentStatus,
        onClientDisconnected: bridge.releaseSafety,
      );
      final hotkey = GlobalStopHotkey(onTriggered: bridge.triggerEmergencyStop);
      unawaited(hotkey.start());

      _controlBridge = bridge;
      _controller = wsServer;
      _stopHotkey = hotkey;
      _ownsController = true;
      unawaited(_controller.start());
    }
  }

  @override
  void dispose() {
    _stopHotkey?.dispose();
    if (_ownsController) {
      _controller.dispose();
    }
    _controlBridge?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SuperHands',
      debugShowCheckedModeBanner: false,
      theme: SuperHandsTheme.dark(),
      home: DesktopHomePage(
        controller: _controller,
        controlBridge: _controlBridge,
      ),
    );
  }
}
