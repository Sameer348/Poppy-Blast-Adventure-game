import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'models/level.dart';
import 'screens/home_screen.dart';
import 'services/audio_service.dart';
import 'services/progress_store.dart';
import 'theme/app_theme.dart';
import 'widgets/common.dart';

/// Every level, loaded once at start.
late List<Level> levels;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(['Fredoka and Nunito fonts'], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });
  levels = Level.parseAll(await rootBundle.loadString('assets/levels/levels.json'));
  final store = await ProgressStore.load();
  runApp(PoppyBlastApp(store: store));
  // Not awaited: the game is playable while sounds load.
  AudioService.instance.init(store);
}

class PoppyBlastApp extends StatefulWidget {
  const PoppyBlastApp({super.key, required this.store});
  final ProgressStore store;

  @override
  State<PoppyBlastApp> createState() => _PoppyBlastAppState();
}

class _PoppyBlastAppState extends State<PoppyBlastApp> {
  late final _lifecycle = AppLifecycleListener(
    onHide: () => AudioService.instance.setForeground(false),
    onShow: () => AudioService.instance.setForeground(true),
  );

  @override
  void initState() {
    super.initState();
    _lifecycle;
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => StoreScope(
    store: widget.store,
    child: MaterialApp(
      title: 'Poppy Blast Adventure',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      // Very large system text would break the game layout; allow some.
      builder: (context, child) => AnnotatedRegion(
        value: SystemUiOverlayStyle.light,
        child: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.2, child: child!),
      ),
      home: const HomeScreen(),
    ),
  );
}
