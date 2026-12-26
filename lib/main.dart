import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'app_state.dart';
import 'data/app_db.dart';
import 'data/community.dart';
import 'data/org.dart';
import 'data/presets.dart';
import 'l10n/app_localizations.dart';
import 'services/auth.dart';
import 'services/call_directory.dart';
import 'services/native.dart';
import 'services/report.dart';
import 'services/store.dart';
import 'ui/caller_names.dart';
import 'ui/home.dart';
import 'ui/onboarding.dart';
import 'ui/theme.dart';
import 'ui/url_warning.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Android 15+ luôn tràn viền; bật cho cả bản cũ để giao diện giống nhau.
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final dir = await getApplicationSupportDirectory();
  final db = await AppDb.open();
  final auth = AuthClient(
    load: () async => (await db.settings())['session'],
    save: (s) => db.setSetting('session', s),
  );
  final directory = defaultTargetPlatform == TargetPlatform.iOS
      ? CallDirectory()
      : null;
  final state = AppState(
    db,
    directory == null ? Native() : IosNative(directory),
    PresetRepository(cacheDir: dir.path),
    communityRepo: communityEnabled ? CommunityRepository(auth) : null,
    communityOn: communityEnabled,
    orgRepo: OrgRepository(cacheDir: dir.path),
    loadTrangTrang: () => rootBundle.loadString('assets/trang-trang.json'),
    reportClient: ReportClient(auth),
    auth: auth,
    directory: directory,
    callerNames: (own, spam, kinds) => callerNames(
      lookupAppLocalizations(const Locale('vi')),
      own,
      spam,
      kinds,
    ),
  );
  await state.init();
  // App có thể được mở từ một liên kết trong tin nhắn thay vì từ biểu tượng.
  final url = await state.native.takeUrl();
  runApp(RuinSpamApp(state: state, store: ProStore(), initialUrl: url));
}

class RuinSpamApp extends StatefulWidget {
  const RuinSpamApp({
    super.key,
    required this.state,
    this.store,
    this.initialUrl,
  });
  final AppState state;

  /// null trong test.
  final ProStore? store;

  /// Liên kết đã mở app này; hiện màn cảnh báo trước mọi thứ khác.
  final String? initialUrl;

  @override
  State<RuinSpamApp> createState() => _RuinSpamAppState();
}

class _RuinSpamAppState extends State<RuinSpamApp> {
  // Dựng một lần: MaterialApp dựng lại mỗi khi trạng thái đổi.
  static final _light = appTheme(Brightness.light);
  static final _dark = appTheme(Brightness.dark);

  late String? _url = widget.initialUrl;
  AppState get state => widget.state;

  /// Đóng màn cảnh báo. App được mở riêng để kiểm tra liên kết nên thoát hẳn,
  /// trả người dùng về đúng chỗ họ vừa bấm.
  void _done() {
    setState(() => _url = null);
    SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (_, _) => MaterialApp(
        debugShowCheckedModeBanner: false,
        onGenerateTitle: (c) => AppLocalizations.of(c).appTitle,
        theme: _light,
        darkTheme: _dark,
        themeMode: switch (state.appearance) {
          'sang' => ThemeMode.light,
          'toi' => ThemeMode.dark,
          _ => ThemeMode.system,
        },
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: _url != null
            ? UrlWarningScreen(url: _url!, native: state.native, onDone: _done)
            : state.onboarded
            ? HomeScreen(state: state, store: widget.store)
            : OnboardingScreen(state: state, store: widget.store),
      ),
    );
  }
}
