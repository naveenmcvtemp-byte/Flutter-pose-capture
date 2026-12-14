import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'pages/live_capture_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Portrait only, so the skeleton overlay always lines up with the preview.
  await SystemChrome.setPreferredOrientations(<DeviceOrientation>[DeviceOrientation.portraitUp]);
  runApp(const PoseCaptureApp());
}

class PoseCaptureApp extends StatelessWidget {
  const PoseCaptureApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Pose Capture',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF00B8D4),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      home: const LiveCapturePage(),
    );
  }
}
