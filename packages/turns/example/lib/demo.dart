import 'package:flutter/widgets.dart';
import 'package:turns_example/src/demo/demo_page.dart';

/// Runs the launch demo on its own:
///
/// ```sh
/// flutter run -d macos -t lib/demo.dart
/// ```
///
/// Type anything into the composer: each key types the next characters of
/// the scripted prompt, and Enter sends it. ⌘R starts a new take, ⌘T skips
/// to the team chat and ⌘E shows the finale.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    WidgetsApp(
      title: 'turns',
      color: const Color(0xFF171717),
      debugShowCheckedModeBanner: false,
      pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
        settings: settings,
        pageBuilder: (context, _, _) => builder(context),
      ),
      home: const DemoPage(),
    ),
  );
}
