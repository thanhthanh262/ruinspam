import '../l10n/app_localizations.dart';
import '../models/caller.dart';
import '../models/community.dart';
import 'report_screen.dart';

/// Dòng chữ iPhone hiện khi một số gọi tới. Thứ tự ưu tiên phải giống
/// CallerInfo.kt: tên tự đặt, loại tự ghi, cảnh báo, rồi loại cộng đồng báo.
Map<String, String> callerNames(
  AppLocalizations l,
  Iterable<Caller> own,
  Iterable<CommunityNumber> spam,
  Iterable<CommunityKind> kinds,
) => {
  for (final k in kinds)
    if (k.loai != loaiKhac) k.so: l.callerMaybe(kindLabel(l, k.loai)),
  for (final n in spam) n.so: spamTitle(l, n),
  for (final c in own)
    if (c.ten.isNotEmpty || c.loai != null && c.loai != loaiKhac)
      c.so: callerTitle(l, c, c.so),
};
