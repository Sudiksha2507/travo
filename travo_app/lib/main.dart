import 'package:material_ui/material_ui.dart';

import 'screens/app_shell.dart';
import 'screens/splash_screen.dart';
import 'state/travo_controller.dart';
import 'theme/travo_theme.dart';

void main() {
  runApp(const TravoApp());
}

class TravoApp extends StatefulWidget {
  final TravoController? controller;

  const TravoApp({super.key, this.controller});

  @override
  State<TravoApp> createState() => _TravoAppState();
}

class _TravoAppState extends State<TravoApp> {
  late final TravoController _controller;
  late final bool _ownsController;
  bool _showSplash = true;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? TravoController();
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
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        return MaterialApp(
          title: 'Travo',
          debugShowCheckedModeBanner: false,
          themeMode: _controller.themeMode,
          theme: TravoTheme.build(Brightness.light),
          darkTheme: TravoTheme.build(Brightness.dark),
          home: _showSplash
              ? SplashScreen(
                  onFinished: () {
                    if (mounted) {
                      setState(() => _showSplash = false);
                    }
                  },
                )
              : AppShell(controller: _controller),
        );
      },
    );
  }
}
