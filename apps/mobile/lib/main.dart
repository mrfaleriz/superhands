import 'dart:async';

import 'package:flutter/material.dart';
import 'package:superhands_theme/superhands_theme.dart';

import 'src/connection/pc_connection_service.dart';
import 'src/ui/mobile_home_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SuperHandsMobileApp());
}

/// Root Flutter widget for the SuperHands Android companion app.
class SuperHandsMobileApp extends StatefulWidget {
  const SuperHandsMobileApp({
    this.controller,
    this.checkFirstLaunchGuide = true,
    super.key,
  });

  final PcConnectionController? controller;
  final bool checkFirstLaunchGuide;

  @override
  State<SuperHandsMobileApp> createState() => _SuperHandsMobileAppState();
}

class _SuperHandsMobileAppState extends State<SuperHandsMobileApp> {
  late final PcConnectionController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    if (widget.controller != null) {
      _controller = widget.controller!;
      _ownsController = false;
    } else {
      _controller = PcConnectionService();
      _ownsController = true;
      unawaited(_controller.initialize());
    }
  }

  @override
  void dispose() {
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SuperHands',
      debugShowCheckedModeBanner: false,
      theme: SuperHandsTheme.dark(),
      home: MobileHomePage(
        controller: _controller,
        checkFirstLaunchGuide: widget.checkFirstLaunchGuide,
      ),
    );
  }
}
