import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'app_state.dart';
import 'data/app_db.dart';
import 'data/presets.dart';
import 'l10n/app_localizations.dart';
import 'services/native.dart';
import 'services/store.dart';
import 'ui/home.dart';
import 'ui/onboarding.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Android 15+ luôn tràn viền; bật cho cả bản cũ để giao diện giống nhau.
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final dir = await getApplicationSupportDirectory();
  final state = AppState(
    await AppDb.open(),
    Native(),
    PresetRepository(cacheDir: dir.path),
  );
  await state.init();
  runApp(RuinSpamApp(state: state, store: ProStore()));
}

class RuinSpamApp extends StatelessWidget {
  const RuinSpamApp({super.key, required this.state, this.store});
  final AppState state;

  /// null trong test.
  final ProStore? store;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      onGenerateTitle: (c) => AppLocalizations.of(c).appTitle,
      theme: appTheme(Brightness.light),
      darkTheme: appTheme(Brightness.dark),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: ListenableBuilder(
        listenable: state,
        builder: (_, _) => state.onboarded
            ? HomeScreen(state: state, store: store)
            : OnboardingScreen(state: state, store: store),
      ),
    );
  }
}
