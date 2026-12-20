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

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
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
    ThemeData theme(Brightness b) => ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF00696E),
        brightness: b,
      ),
    );
    return MaterialApp(
      onGenerateTitle: (c) => AppLocalizations.of(c).appTitle,
      theme: theme(Brightness.light),
      darkTheme: theme(Brightness.dark),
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
