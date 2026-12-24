import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

const _ink = Color(0xFF033236);
const _radius = 24.0;

/// Màu ngoài ColorScheme: nền gradient và thanh điều hướng.
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.glowTop,
    required this.background,
    required this.glowBottom,
    required this.nav,
    required this.onNav,
    required this.navSelected,
    required this.onNavSelected,
    required this.badge,
    required this.onBadge,
    required this.barMuted,
  });

  /// Nền [background], ánh màu [glowTop] ở góc trên trái và [glowBottom] ở góc
  /// dưới phải.
  final Color glowTop, background, glowBottom;
  final Color nav, onNav, navSelected, onNavSelected;

  /// Vòng tròn sau biểu tượng.
  final Color badge, onBadge;

  /// Cột biểu đồ không được nhấn mạnh.
  final Color barMuted;

  static const light = AppColors(
    glowTop: Color(0xFFBDD5B7),
    background: Color(0xFFE2EDE6),
    glowBottom: Color(0xFFB9D9D1),
    nav: _ink,
    onNav: Color(0xFFD5E4E2),
    navSelected: Colors.white,
    onNavSelected: _ink,
    badge: Color(0xFFD3E7E4),
    onBadge: _ink,
    barMuted: Color(0xFF6A9C97),
  );

  static const dark = AppColors(
    glowTop: Color(0xFF17302A),
    background: Color(0xFF0A1B1B),
    glowBottom: Color(0xFF0D2B2B),
    nav: Color(0xFF0F4247),
    onNav: Color(0xFFCFE3E0),
    navSelected: Color(0xFFE4F4EF),
    onNavSelected: _ink,
    badge: Color(0xFF234A4A),
    onBadge: Color(0xFFBFEBDD),
    barMuted: Color(0xFF4F8580),
  );

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(AppColors? other, double t) =>
      t < 0.5 || other == null ? this : other;
}

extension ThemeX on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
}

SystemUiOverlayStyle _overlay(Brightness b) {
  final icons = b == Brightness.light ? Brightness.dark : Brightness.light;
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: icons,
    statusBarBrightness: b,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarIconBrightness: icons,
  );
}

ThemeData appTheme(Brightness b) {
  final light = b == Brightness.light;
  final seeded = ColorScheme.fromSeed(seedColor: _ink, brightness: b);
  final c = light
      ? seeded.copyWith(
          primary: _ink,
          onPrimary: Colors.white,
          surface: Colors.white,
          onSurface: const Color(0xFF0B1F20),
          onSurfaceVariant: const Color(0xFF435655),
          surfaceContainerHighest: const Color(0xFFF6F6F6),
          outline: const Color(0xFF6F7F7E),
          outlineVariant: const Color(0xFFE6ECEB),
        )
      : seeded.copyWith(
          primary: const Color(0xFFA5E3D0),
          onPrimary: _ink,
          surface: const Color(0xFF152B2B),
          onSurface: const Color(0xFFEAF3F1),
          onSurfaceVariant: const Color(0xFFB4C7C4),
          surfaceContainerHighest: const Color(0xFF203A3A),
          outline: const Color(0xFF8DA19E),
          outlineVariant: const Color(0xFF2B4747),
        );
  final base = ThemeData(
    colorScheme: c,
    fontFamily: 'BeVietnamPro',
    scaffoldBackgroundColor: light
        ? const Color(0xFFDDEADB)
        : const Color(0xFF0C1F1E),
  );
  final shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(_radius),
  );
  // ThemeData.textTheme chưa có cỡ chữ; cỡ chữ nằm trong typography.
  final text = base.typography.englishLike
      .merge(base.textTheme)
      .apply(letterSpacingFactor: 0);
  TextStyle bold(TextStyle? s, FontWeight w) => s!.copyWith(fontWeight: w);
  final label = TextStyle(
    fontFamily: 'BeVietnamPro',
    fontSize: 15,
    fontWeight: FontWeight.w600,
  );
  const button = Size(64, 52);
  return base.copyWith(
    extensions: [light ? AppColors.light : AppColors.dark],
    textTheme: text.copyWith(
      headlineMedium: bold(text.headlineMedium, FontWeight.w700),
      headlineSmall: bold(text.headlineSmall, FontWeight.w700),
      titleLarge: bold(text.titleLarge, FontWeight.w700),
      titleMedium: bold(text.titleMedium, FontWeight.w600),
      titleSmall: bold(text.titleSmall, FontWeight.w600),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      systemOverlayStyle: _overlay(b),
    ),
    cardTheme: CardThemeData(
      color: c.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: shape,
    ),
    listTileTheme: ListTileThemeData(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      titleTextStyle: text.bodyLarge!.copyWith(
        color: c.onSurface,
        fontWeight: FontWeight.w600,
        fontSize: 15,
      ),
      subtitleTextStyle: text.bodyMedium!.copyWith(
        color: c.onSurfaceVariant,
        fontSize: 13,
      ),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: c.surfaceContainerHighest,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      // Kiểu gạch chân (đã ẩn nét) để nhãn nằm trong ô, không đè lên viền.
      border: UnderlineInputBorder(
        borderRadius: BorderRadius.circular(_radius),
        borderSide: BorderSide.none,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: button,
        textStyle: label,
        shape: const StadiumBorder(),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: button,
        textStyle: label,
        backgroundColor: c.surface,
        foregroundColor: c.onSurface,
        side: BorderSide.none,
        shape: const StadiumBorder(),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(64, 48),
        textStyle: label,
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: c.primary,
      foregroundColor: c.onPrimary,
      elevation: 2,
      shape: const StadiumBorder(),
      extendedTextStyle: label,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    dialogTheme: DialogThemeData(backgroundColor: c.surface, shape: shape),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    dividerTheme: DividerThemeData(
      color: c.outlineVariant,
      space: 1,
      thickness: 1,
    ),
  );
}

/// Trang có nền gradient. Mỗi trang tự vẽ nền để không nhìn xuyên sang trang
/// dưới trong lúc chuyển cảnh.
class AppPage extends StatelessWidget {
  const AppPage({
    super.key,
    this.title,
    this.root = false,
    required this.body,
    this.bottomBar,
    this.fab,
  });

  /// null: không có thanh tiêu đề.
  final String? title;

  /// Trang gốc dùng tiêu đề lớn căn trái, trang con có nút quay lại.
  final bool root;
  final Widget body;
  final Widget? bottomBar;
  final Widget? fab;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final title = this.title;
    return AnnotatedRegion(
      value: _overlay(t.brightness),
      child: _Background(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          extendBody: true,
          appBar: title == null
              ? null
              : AppBar(
                  automaticallyImplyLeading: false,
                  toolbarHeight: 68,
                  centerTitle: !root,
                  titleSpacing: root ? 20 : 8,
                  leadingWidth: 72,
                  leading: root ? null : const Center(child: _BackButton()),
                  title: Text(
                    title,
                    style: root
                        ? t.textTheme.headlineMedium
                        : t.textTheme.titleMedium,
                  ),
                ),
          body: body,
          bottomNavigationBar: bottomBar,
          floatingActionButton: fab,
        ),
      ),
    );
  }
}

/// Hai gradient hai màu chồng nhau. Một gradient nhiều màu bị lốm đốm ở chỗ nối
/// màu trên một số GPU.
class _Background extends StatelessWidget {
  const _Background({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget glow(Color color, Alignment from, Widget child) => DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: from,
          end: Alignment.center,
          colors: [color, color.withValues(alpha: 0)],
        ),
      ),
      child: child,
    );
    return ColoredBox(
      color: c.background,
      child: glow(
        c.glowTop,
        Alignment.topLeft,
        glow(c.glowBottom, Alignment.bottomRight, child),
      ),
    );
  }
}

class _BackButton extends StatelessWidget {
  const _BackButton();

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return IconButton(
      tooltip: MaterialLocalizations.of(context).backButtonTooltip,
      style: IconButton.styleFrom(
        backgroundColor: c.surface,
        foregroundColor: c.onSurface,
      ),
      icon: const Icon(Icons.arrow_back, size: 20),
      onPressed: () => Navigator.maybePop(context),
    );
  }
}

/// Lề chung, chừa chỗ cho thanh điều hướng nổi. [context] phải nằm trong body.
EdgeInsets pagePadding(BuildContext context, {double bottom = 24}) =>
    EdgeInsets.fromLTRB(
      16,
      8,
      16,
      bottom + MediaQuery.paddingOf(context).bottom,
    );

class IconBadge extends StatelessWidget {
  const IconBadge(this.icon, {super.key, this.size = 40});
  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: context.colors.badge,
      shape: BoxShape.circle,
    ),
    child: Icon(icon, size: size / 2, color: context.colors.onBadge),
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 20, 4, 10),
    child: Semantics(
      header: true,
      child: Text(text, style: Theme.of(context).textTheme.titleMedium),
    ),
  );
}

/// Thẻ gồm nhiều dòng, ngăn nhau bằng đường kẻ mảnh.
class TileGroup extends StatelessWidget {
  const TileGroup(this.children, {super.key});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
    child: Column(
      children: [
        for (final (i, c) in children.indexed) ...[
          if (i > 0) const Divider(indent: 16, endIndent: 16),
          c,
        ],
      ],
    ),
  );
}

/// Thanh điều hướng nổi dạng viên thuốc.
class PillNav extends StatelessWidget {
  const PillNav({
    super.key,
    required this.selected,
    required this.onSelected,
    required this.items,
  });
  final int selected;
  final ValueChanged<int> onSelected;
  final List<(IconData, String)> items;

  Widget _item(BuildContext context, int i) {
    final c = context.colors;
    final (icon, label) = items[i];
    final on = i == selected;
    final color = on ? c.onNavSelected : c.onNav;
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: on,
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: () => onSelected(i),
          child: AnimatedContainer(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 200),
            height: 60,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: ShapeDecoration(
              color: c.navSelected.withValues(alpha: on ? 1 : 0),
              shape: const StadiumBorder(),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 20, color: color),
                const SizedBox(height: 3),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: on ? FontWeight.w600 : FontWeight.w500,
                        color: color,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => DecoratedBox(
    // Nội dung cuộn mờ dần phía sau thanh, không lộ ra bên dưới.
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: const [0, 0.7],
        colors: [
          context.colors.glowBottom.withValues(alpha: 0),
          context.colors.glowBottom,
        ],
      ),
    ),
    child: SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        // Như NavigationBar chuẩn: nhãn chỉ phóng tới 1,3 lần.
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: Material(
            color: context.colors.nav,
            shape: const StadiumBorder(),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Row(
                children: [
                  for (var i = 0; i < items.length; i++)
                    Expanded(child: _item(context, i)),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Biểu đồ cột một chuỗi số, cột cuối (hiện tại) được nhấn mạnh. Con số ghi
/// sẵn trên từng cột nên không cần chạm để xem.
class ColumnChart extends StatelessWidget {
  const ColumnChart(this.rows, {super.key});
  final List<(String, int)> rows;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final c = t.colorScheme;
    final max = rows.fold(1, (m, r) => r.$2 > m ? r.$2 : m);
    final radius = BorderRadius.circular(10);
    Widget fit(String s, TextStyle style) => SizedBox(
      height: 20,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(s, style: style),
      ),
    );
    Widget column(String label, int n, {required bool last}) => Column(
      children: [
        fit(
          '$n',
          t.textTheme.labelMedium!.copyWith(
            color: n == 0 ? c.onSurfaceVariant : c.onSurface,
          ),
        ),
        const SizedBox(height: 4),
        Expanded(
          child: Container(
            width: 28,
            alignment: Alignment.bottomCenter,
            decoration: BoxDecoration(
              color: c.surfaceContainerHighest,
              borderRadius: radius,
            ),
            child: FractionallySizedBox(
              heightFactor: n / max,
              child: Container(
                decoration: BoxDecoration(
                  color: last ? c.primary : context.colors.barMuted,
                  borderRadius: radius,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        fit(label, t.textTheme.labelSmall!.copyWith(color: c.onSurfaceVariant)),
      ],
    );
    return SizedBox(
      height: 160,
      child: Row(
        children: [
          for (final (i, (label, n)) in rows.indexed)
            Expanded(
              child: Semantics(
                label: '$label: $n',
                excludeSemantics: true,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: column(label, n, last: i == rows.length - 1),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
