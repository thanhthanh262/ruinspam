import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

const _ink = Color(0xFF033236);
const _radius = 28.0;

/// Màu ngoài ColorScheme: nền, quầng màu đầu trang và thanh điều hướng.
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.top,
    required this.bottom,
    required this.glow,
    required this.glowCore,
    required this.panel,
    required this.onPanel,
    required this.navSelected,
    required this.badge,
    required this.onBadge,
    required this.barMuted,
    required this.rail,
    required this.button,
  });

  /// Nền trang, từ trên xuống dưới.
  final Color top, bottom;

  /// Quầng màu sau phần đầu màn Quy tắc: [glowCore] ở tâm, [glow] ở ngoài. Chữ
  /// trên quầng luôn màu trắng.
  final Color glow, glowCore;

  /// Khối nền đậm nằm giữa trang.
  final Color panel, onPanel;
  final Color navSelected;

  /// Vòng tròn sau biểu tượng.
  final Color badge, onBadge;

  /// Cột biểu đồ không được nhấn mạnh.
  final Color barMuted;

  /// Phần còn trống của vòng tròn trên thẻ quy tắc.
  final Color rail;

  /// Hai đầu dải màu của nút chính.
  final (Color, Color) button;

  static const light = AppColors(
    top: Color(0xFFDDEBE0),
    bottom: Color(0xFFF3F8F5),
    glow: Color(0xFF2A6C6D),
    glowCore: Color(0xFF0C4448),
    panel: _ink,
    onPanel: Color(0xFFD5E4E2),
    navSelected: _ink,
    badge: Color(0xFFD3E7E4),
    onBadge: _ink,
    barMuted: Color(0xFF6A9C97),
    rail: Color(0xFFDDEAE6),
    button: (Color(0xFF1D5F60), _ink),
  );

  static const dark = AppColors(
    top: Color(0xFF0D2B2B),
    bottom: Color(0xFF0A1B1B),
    glow: Color(0xFF17504F),
    glowCore: Color(0xFF1D6664),
    panel: Color(0xFF0F4247),
    onPanel: Color(0xFFCFE3E0),
    navSelected: Color(0xFFA5E3D0),
    badge: Color(0xFF234A4A),
    onBadge: Color(0xFFBFEBDD),
    barMuted: Color(0xFF4F8580),
    rail: Color(0xFF2B4747),
    button: (Color(0xFFC6F2E4), Color(0xFFA5E3D0)),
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

/// [onGlow]: thanh trạng thái nằm trên quầng màu đậm nên biểu tượng phải trắng.
SystemUiOverlayStyle _overlay(Brightness b, {bool onGlow = false}) {
  final icons = b == Brightness.light ? Brightness.dark : Brightness.light;
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: onGlow ? Brightness.light : icons,
    statusBarBrightness: onGlow ? Brightness.dark : b,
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
    scaffoldBackgroundColor: light ? AppColors.light.top : AppColors.dark.top,
  );
  final shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(_radius),
  );
  // Năm cỡ chữ, ba độ đậm. Cỡ 40 chỉ dùng một lần mỗi màn, cho điều quan trọng
  // nhất. Dòng thoáng hơn mặc định vì dấu tiếng Việt chồng cao.
  TextStyle style(double size, double line, FontWeight w) => TextStyle(
    fontFamily: 'BeVietnamPro',
    fontSize: size,
    height: line / size,
    fontWeight: w,
    letterSpacing: 0,
    color: c.onSurface,
  );
  const strong = FontWeight.w700;
  const medium = FontWeight.w600;
  const regular = FontWeight.w400;
  final hero = style(40, 48, strong);
  final title = style(20, 27, strong);
  final label = style(16, 24, medium);
  final body = style(16, 24, regular);
  final small = style(14, 20, regular);
  final tiny = style(12, 16, regular);
  const button = Size(64, 56);
  return base.copyWith(
    extensions: [light ? AppColors.light : AppColors.dark],
    textTheme: TextTheme(
      displayLarge: hero,
      displayMedium: hero,
      displaySmall: hero,
      headlineLarge: hero,
      headlineMedium: hero,
      headlineSmall: title,
      titleLarge: title,
      titleMedium: label,
      titleSmall: style(14, 20, medium),
      bodyLarge: body,
      bodyMedium: body,
      bodySmall: small,
      labelLarge: style(14, 20, medium),
      labelMedium: tiny,
      labelSmall: tiny,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      systemOverlayStyle: _overlay(b),
    ),
    cardTheme: CardThemeData(
      color: c.surface,
      elevation: 6,
      shadowColor: Color(light ? 0x40033236 : 0x66000000),
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: shape,
    ),
    listTileTheme: ListTileThemeData(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      titleTextStyle: label,
      subtitleTextStyle: small.copyWith(color: c.onSurfaceVariant),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? c.onPrimary : Colors.white,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? c.primary
            : Color(light ? 0xFF7E908E : 0xFF5C7674),
      ),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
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
        // Style của nút tự tô màu chữ.
        textStyle: label,
        shape: const StadiumBorder(),
        backgroundBuilder: (context, states, child) {
          if (states.contains(WidgetState.disabled)) return child!;
          final (from, to) = context.colors.button;
          return DecoratedBox(
            decoration: ShapeDecoration(
              gradient: LinearGradient(colors: [from, to]),
              shape: const StadiumBorder(),
            ),
            child: child,
          );
        },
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
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(64, 48)),
        side: const WidgetStatePropertyAll(BorderSide.none),
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? c.primary
              : Color.alphaBlend(c.primary.withValues(alpha: 0.1), c.surface),
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? c.onPrimary
              : c.onSurfaceVariant,
        ),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: light ? _ink : AppColors.dark.panel,
      contentTextStyle: body.copyWith(color: Colors.white),
      actionTextColor: AppColors.dark.navSelected,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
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
    this.onGlow = false,
  });

  /// null: không có thanh tiêu đề.
  final String? title;

  /// Trang gốc không có nút quay lại.
  final bool root;
  final Widget body;
  final Widget? bottomBar;

  /// Đầu trang tự vẽ quầng màu đậm, xem [HeroGlow].
  final bool onGlow;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final title = this.title;
    return AnnotatedRegion(
      value: _overlay(t.brightness, onGlow: onGlow),
      child: _Background(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          extendBody: true,
          appBar: title == null
              ? null
              : AppBar(
                  automaticallyImplyLeading: false,
                  toolbarHeight: 68,
                  centerTitle: true,
                  leadingWidth: 72,
                  leading: root ? null : const Center(child: _BackButton()),
                  title: Text(title, style: t.textTheme.titleMedium),
                ),
          body: body,
          bottomNavigationBar: bottomBar,
        ),
      ),
    );
  }
}

class _Background extends StatelessWidget {
  const _Background({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [context.colors.top, context.colors.bottom],
      ),
    ),
    child: child,
  );
}

/// Quầng màu sau phần đầu trang, cuộn cùng nội dung. Cao theo [headerHeight] để
/// chữ trắng luôn nằm trên nền đậm, kể cả khi chữ được phóng to.
class HeroGlow extends Decoration {
  const HeroGlow(this.colors, this.headerHeight);
  final AppColors colors;

  /// Đọc lúc vẽ, vì chiều cao chỉ biết sau khi dàn trang.
  final ValueGetter<double> headerHeight;

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) => _GlowPainter(this);
}

class _GlowPainter extends BoxPainter {
  _GlowPainter(this.glow);
  final HeroGlow glow;

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    final w = configuration.size!.width;
    final h = glow.headerHeight();
    if (h <= 0) return;
    // Hai gradient hai màu chồng nhau. Một gradient nhiều màu bị lốm đốm ở chỗ
    // nối màu trên một số GPU.
    void ring(Color color, double rx, double ry, double solid) {
      final area = Rect.fromCenter(
        center: offset + Offset(w * 0.1, h * 0.5),
        width: rx * 2,
        height: ry * 2,
      );
      canvas
        ..save()
        ..translate(area.center.dx, area.center.dy)
        ..scale(rx, ry)
        ..drawCircle(
          Offset.zero,
          1,
          Paint()
            ..shader = RadialGradient(
              colors: [color, color.withValues(alpha: 0)],
              stops: [solid, 1],
            ).createShader(Rect.fromCircle(center: Offset.zero, radius: 1)),
        )
        ..restore();
    }

    ring(glow.colors.glow, w * 1.45, h * 1.15, 0.62);
    ring(glow.colors.glowCore, w * 0.95, h * 0.85, 0);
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

/// Thanh điều hướng dưới cùng. Nội dung cuộn mờ dần phía sau thanh.
class BottomNav extends StatelessWidget {
  const BottomNav({
    super.key,
    required this.selected,
    required this.onSelected,
    required this.items,
  });
  final int selected;
  final ValueChanged<int> onSelected;
  final List<(IconData, String)> items;

  Widget _item(BuildContext context, int i) {
    final t = Theme.of(context);
    final (icon, label) = items[i];
    final on = i == selected;
    final color = on
        ? context.colors.navSelected
        : t.colorScheme.onSurfaceVariant;
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: on,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => onSelected(i),
          child: SizedBox(
            height: 56,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 22, color: color),
                const SizedBox(height: 4),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      style: t.textTheme.labelMedium!.copyWith(
                        fontWeight: on ? FontWeight.w700 : null,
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
  Widget build(BuildContext context) {
    final c = context.colors.bottom;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0, 0.24],
          colors: [c.withValues(alpha: 0), c],
        ),
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 8),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 20, 8, 0),
          // Như NavigationBar chuẩn: nhãn chỉ phóng tới 1,3 lần.
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.3,
            child: Material(
              type: MaterialType.transparency,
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
    );
  }
}

/// Biểu tượng khối trong assets/icons.
class SolidIcon extends StatelessWidget {
  const SolidIcon(this.name, {super.key, required this.size});
  final String name;
  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/icons/$name.png',
    width: size,
    height: size,
    filterQuality: FilterQuality.medium,
    excludeFromSemantics: true,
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
