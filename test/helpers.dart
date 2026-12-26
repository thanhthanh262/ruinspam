import 'package:ruinspam/data/app_db.dart';
import 'package:ruinspam/data/presets.dart';
import 'package:ruinspam/services/native.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class FakeNative implements Native {
  RoleStatus role = RoleStatus.held;
  bool notifications = true;
  int notificationRequests = 0;
  String? shared;
  (bool, List<String>) old = (true, const []);
  int reloads = 0;
  void Function()? onShared;
  void Function()? onUrl;
  void Function()? onNumber;
  String? url;
  String? opened;
  bool canOpenUrl = true;
  String? number;
  bool overlay = false;

  @override
  void listen({
    required void Function() onShared,
    required void Function() onUrl,
    required void Function() onNumber,
  }) {
    this.onShared = onShared;
    this.onUrl = onUrl;
    this.onNumber = onNumber;
  }

  @override
  Future<RoleStatus> roleStatus() async => role;
  @override
  Future<RoleStatus> requestRole() async => role = RoleStatus.held;
  @override
  Future<bool> requestNotifications() async {
    notificationRequests++;
    return notifications;
  }

  @override
  Future<bool> canOverlay() async => overlay;
  @override
  Future<bool> openOverlaySettings() async => overlay = true;

  bool biometric = false;
  bool biometricOk = true;
  int biometricPrompts = 0;
  @override
  Future<bool> canBiometric() async => biometric;
  @override
  Future<bool> authenticate(String title, String cancel) async {
    biometricPrompts++;
    return biometricOk;
  }

  @override
  Future<void> reload() async => reloads++;
  @override
  Future<String?> takeSharedText() async {
    final s = shared;
    shared = null;
    return s;
  }

  @override
  Future<String?> takeUrl() async {
    final u = url;
    url = null;
    return u;
  }

  @override
  Future<String?> takeNumber() async {
    final n = number;
    number = null;
    return n;
  }

  @override
  Future<bool> openUrl(String url) async {
    opened = url;
    return canOpenUrl;
  }

  @override
  Future<(bool, List<String>)> legacy() async => old;
}

Future<AppDb> memoryDb() {
  sqfliteFfiInit();
  // noIsolate: widget test chạy trong FakeAsync, không chờ được isolate khác.
  return AppDb.open(
    factory: databaseFactoryFfiNoIsolate,
    path: inMemoryDatabasePath,
  );
}

const presetsJson = '''
{"schema":1,"version":2,"sets":[
 {"id":"a","name":"Bộ A","description":"Mô tả A","rules":[{"prefix":"0899","x":6},{"prefix":"+224","x":-1}]},
 {"id":"b","name":"Bộ B","description":"Mô tả B","rules":[{"prefix":"0888","x":6}]}],
 "uy_tin":{"name":"Số uy tín","description":"Mô tả uy tín","orgs":[{"name":"Tổ chức A","numbers":["0911111111"]}]}}''';

PresetRepository presetRepo([String cacheDir = 'khong-ton-tai']) =>
    PresetRepository(cacheDir: cacheDir, loadAsset: () async => presetsJson);
