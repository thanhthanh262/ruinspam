import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

const _ink = Color(0xFF0E2A2D);
const _brand = Color(0xFF0B4246);
const _radius = 26.0;

/// Màu của một thẻ màu: dải nền và chữ trên đó.
class CardTone {
  const CardTone(this.from, this.to, this.ink, this.muted);
  final Color from, to, ink, muted;
}

/// Màu ngoài ColorScheme.
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.page,
    required this.field,
    required this.badge,
    required this.onBadge,
    required this.barMuted,
    required this.bar,
    required this.rail,
    required this.brand,
    required this.sage,
    required this.mint,
  });

  /// Nền trang.
  final Color page;

  /// Nền ô nhập và phần chưa chọn của nút chuyển.
  final Color field;

  /// Ô vuông sau biểu tượng, nút phụ và nhãn chọn.
  final Color badge, onBadge;

  /// Cột biểu đồ không được nhấn mạnh.
  final Color barMuted;

  /// Phần đã đầy và phần còn trống của thanh mảnh.
  final Color bar, rail;

  /// Ba màu thẻ, đậm tới nhạt.
  final CardTone brand, sage, mint;

  static const _deep = CardTone(
    Color(0xFF25645F),
    Color(0xFF0A3F43),
    Colors.white,
    Color(0xFFD9E8E5),
  );

  static const light = AppColors(
    page: Colors.white,
    field: Color(0xFFF1F6F4),
    badge: Color(0xFFEAF2F0),
    onBadge: _ink,
    barMuted: Color(0xFFBFD8D3),
    bar: Color(0xFF3E837C),
    rail: Color(0xFFE6EEEC),
    brand: _deep,
    sage: CardTone(
      Color(0xFFDCEAD8),
      Color(0xFFBCD4B6),
      _ink,
      Color(0xFF33504A),
    ),
    mint: CardTone(
      Color(0xFFE4F1EF),
      Color(0xFFC9E1DD),
      _ink,
      Color(0xFF33504F),
    ),
  );

  static const dark = AppColors(
    page: Color(0xFF0A1A1B),
    field: Color(0xFF17302F),
    badge: Color(0xFF1E3B3B),
    onBadge: Color(0xFFCDEBE3),
    barMuted: Color(0xFF3D6A66),
    bar: Color(0xFF7CC4B4),
    rail: Color(0xFF26403F),
    brand: _deep,
    sage: CardTone(
      Color(0xFF35523F),
      Color(0xFF243D2F),
      Color(0xFFEFF6EE),
      Color(0xFFCADACB),
    ),
    mint: CardTone(
      Color(0xFF24494A),
      Color(0xFF183637),
      Color(0xFFEAF5F3),
      Color(0xFFBFD6D3),
    ),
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
  final x = light ? AppColors.light : AppColors.dark;
  final seeded = ColorScheme.fromSeed(seedColor: _brand, brightness: b);
  final c = light
      ? seeded.copyWith(
          primary: _brand,
          onPrimary: Colors.white,
          surface: Colors.white,
          onSurface: _ink,
          onSurfaceVariant: const Color(0xFF5A6C6B),
          surfaceContainerHighest: x.field,
          outline: const Color(0xFF7C8C8A),
          outlineVariant: x.rail,
          error: const Color(0xFF8E1B17),
          errorContainer: const Color(0xFFFBEDEB),
          onErrorContainer: const Color(0xFF6E1511),
        )
      : seeded.copyWith(
          primary: const Color(0xFFA5E3D0),
          onPrimary: const Color(0xFF06292C),
          surface: const Color(0xFF12282A),
          onSurface: const Color(0xFFEAF3F1),
          onSurfaceVariant: const Color(0xFFA9BDBA),
          surfaceContainerHighest: x.field,
          outline: const Color(0xFF8DA19E),
          outlineVariant: x.rail,
          error: const Color(0xFFFFB4A9),
          errorContainer: const Color(0xFF4A1D1A),
          onErrorContainer: const Color(0xFFFFDAD4),
        );
  // Nhấn bằng nét vừa và màu, không dùng chữ đậm: số to mà đậm thì rất nặng.
  // Dòng thoáng hơn mặc định vì dấu tiếng Việt chồng cao.
  TextStyle style(double size, double line, FontWeight w, [Color? color]) =>
      TextStyle(
        fontFamily: 'Lexend',
        fontSize: size,
        height: line / size,
        fontWeight: w,
        letterSpacing: 0,
        color: color ?? c.onSurface,
      );
  const medium = FontWeight.w500;
  const regular = FontWeight.w400;
  final head = style(32, 42, medium);
  final number = style(28, 36, medium);
  final title = style(20, 28, medium);
  final section = style(18, 26, medium);
  final label = style(16, 24, medium);
  final body = style(16, 24, regular);
  final small = style(14, 20, FontWeight.w300, c.onSurfaceVariant);
  final tiny = style(12, 16, regular, c.onSurfaceVariant);
  RoundedRectangleBorder rounded(double r) =>
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(r));
  const button = Size(64, 54);
  return ThemeData(
    colorScheme: c,
    fontFamily: 'Lexend',
    scaffoldBackgroundColor: x.page,
    extensions: [x],
    textTheme: TextTheme(
      displayLarge: head,
      displayMedium: head,
      displaySmall: head,
      headlineLarge: head,
      headlineMedium: number,
      headlineSmall: number,
      titleLarge: title,
      titleMedium: section,
      titleSmall: label,
      bodyLarge: body,
      bodyMedium: body,
      bodySmall: small,
      labelLarge: style(14, 20, regular),
      labelMedium: tiny,
      labelSmall: tiny,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: x.page,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      systemOverlayStyle: _overlay(b),
    ),
    cardTheme: CardThemeData(
      color: c.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 10,
      shadowColor: Color(light ? 0x2E033236 : 0x66000000),
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: rounded(_radius),
    ),
    listTileTheme: ListTileThemeData(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      horizontalTitleGap: 14,
      minVerticalPadding: 8,
      titleTextStyle: body,
      subtitleTextStyle: small,
      iconColor: c.onSurfaceVariant,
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
    sliderTheme: SliderThemeData(
      inactiveTrackColor: x.rail,
      inactiveTickMarkColor: Colors.transparent,
      activeTickMarkColor: Colors.transparent,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: x.bar,
      linearTrackColor: x.rail,
    ),
    chipTheme: ChipThemeData(
      showCheckmark: false,
      side: BorderSide.none,
      shape: rounded(16),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      color: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? c.primary : x.badge,
      ),
      labelStyle: style(
        14,
        20,
        regular,
        WidgetStateColor.resolveWith(
          (s) => s.contains(WidgetState.selected) ? c.onPrimary : x.onBadge,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: x.field,
      labelStyle: body.copyWith(color: c.onSurfaceVariant),
      hintStyle: body.copyWith(color: c.onSurfaceVariant),
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      // Kiểu gạch chân (đã ẩn nét) để nhãn nằm trong ô, không đè lên viền.
      border: UnderlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: BorderSide.none,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: button,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        // Style của nút tự tô màu chữ.
        textStyle: label,
        shape: rounded(20),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: button,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        textStyle: label,
        backgroundColor: x.badge,
        foregroundColor: x.onBadge,
        side: BorderSide.none,
        shape: rounded(20),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(64, 48),
        textStyle: body,
        foregroundColor: c.onSurface,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: light ? _ink : x.badge,
      contentTextStyle: body.copyWith(color: Colors.white),
      actionTextColor: const Color(0xFFA5E3D0),
      behavior: SnackBarBehavior.floating,
      shape: rounded(20),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.surface,
      titleTextStyle: title,
      contentTextStyle: body,
      shape: rounded(_radius),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
    ),
    dividerTheme: DividerThemeData(
      color: c.outlineVariant,
      space: 1,
      thickness: 1,
    ),
  );
}

/// Trang của app. Trang con có thanh tiêu đề với nút quay lại; trang gốc không
/// có [title], nội dung tự mở đầu bằng [Headline].
class AppPage extends StatelessWidget {
  const AppPage({
    super.key,
    this.title,
    this.action,
    required this.body,
    this.bottomBar,
  });

  final String? title;

  /// Nút ở góc phải thanh tiêu đề.
  final Widget? action;
  final Widget body;
  final Widget? bottomBar;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final title = this.title;
    return AnnotatedRegion(
      value: _overlay(t.brightness),
      child: Scaffold(
        extendBody: true,
        appBar: title == null
            ? null
            : AppBar(
                automaticallyImplyLeading: false,
                actions: [?action, const SizedBox(width: 8)],
                toolbarHeight: 64,
                centerTitle: false,
                titleSpacing: 4,
                leadingWidth: 60,
                leading: Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: IconButton(
                    tooltip: MaterialLocalizations.of(context)
                        .backButtonTooltip,
                    color: t.colorScheme.onSurface,
                    icon: const Icon(Icons.arrow_back),
                    onPressed: () => Navigator.maybePop(context),
                  ),
                ),
                title: Text(title, style: t.textTheme.titleLarge),
              ),
        // Trang gốc: nội dung cuộn không chui xuống dưới giờ và pin.
        body: title == null ? SafeArea(bottom: false, child: body) : body,
        bottomNavigationBar: bottomBar,
      ),
    );
  }
}

/// Tiêu đề hai dòng: dòng đầu nét vừa, dòng sau nét mảnh.
class Headline extends StatelessWidget {
  const Headline(
    this.strong,
    this.light, {
    super.key,
    this.center = false,
    this.trailing,
  });
  final String strong, light;
  final bool center;

  /// Nằm cuối dòng đầu.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.displaySmall!;
    final align = center ? TextAlign.center : TextAlign.start;
    final trailing = this.trailing;
    final first = Text(strong, style: style, textAlign: align);
    return Semantics(
      header: trailing == null,
      // Chữ đã rất lớn, phóng thêm nữa thì mỗi dòng còn một từ.
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.2,
        child: Column(
          crossAxisAlignment: center
              ? CrossAxisAlignment.center
              : CrossAxisAlignment.start,
          children: [
            if (trailing == null)
              first
            else
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: Semantics(header: true, child: first)),
                  const SizedBox(width: 12),
                  trailing,
                ],
              ),
            Text(
              light,
              style: style.copyWith(fontWeight: FontWeight.w300),
              textAlign: align,
            ),
          ],
        ),
      ),
    );
  }
}

/// Thẻ màu. Chữ bên trong tự lấy màu của [tone].
class ToneCard extends StatelessWidget {
  const ToneCard({
    super.key,
    required this.tone,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(18),
  });
  final CardTone tone;
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Card(
    child: Ink(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [tone.from, tone.to],
        ),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: padding,
          child: DefaultTextStyle.merge(
            style: TextStyle(color: tone.ink),
            child: child,
          ),
        ),
      ),
    ),
  );
}

/// Hai lựa chọn cạnh nhau trong một khung.
class Segments extends StatelessWidget {
  const Segments(
    this.labels, {
    super.key,
    required this.selected,
    required this.onSelected,
  });
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    Widget segment(int i) {
      final on = i == selected;
      return MergeSemantics(
        child: Semantics(
          button: true,
          selected: on,
          child: Material(
            color: on ? t.colorScheme.surface : Colors.transparent,
            elevation: on ? 3 : 0,
            shadowColor: const Color(0x33033236),
            borderRadius: BorderRadius.circular(18),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => onSelected(i),
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                // Chữ phóng to thì thu lại cho vừa nửa màn hình.
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    labels[i],
                    softWrap: false,
                    style: t.textTheme.labelLarge!.copyWith(
                      color: on ? null : t.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.colors.field,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          children: [
            for (var i = 0; i < labels.length; i++) Expanded(child: segment(i)),
          ],
        ),
      ),
    );
  }
}

/// Nút phụ và nút chính cạnh nhau; chữ phóng to hoặc màn hẹp thì xếp dọc, nút
/// chính ở trên.
class ButtonPair extends StatelessWidget {
  const ButtonPair({super.key, required this.secondary, required this.primary});
  final Widget secondary, primary;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
      return box.maxWidth / scale < 300
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [primary, secondary],
            )
          : Row(
              spacing: 12,
              children: [
                Expanded(child: secondary),
                Expanded(child: primary),
              ],
            );
    },
  );
}

/// Nút chính nằm cố định ở đáy trang.
class BottomActions extends StatelessWidget {
  const BottomActions(this.children, {super.key});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    minimum: const EdgeInsets.only(bottom: 16),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 4,
        children: children,
      ),
    ),
  );
}

/// Kết luận chính: biểu tượng khối, một dòng lớn và phần giải thích.
class Verdict extends StatelessWidget {
  const Verdict({
    super.key,
    required this.icon,
    required this.title,
    this.body = '',
    this.warning = false,
  });

  /// Tên biểu tượng, xem [SolidIcon].
  final String icon;
  final String title, body;

  /// Tô đỏ. Chỉ dành cho cảnh báo.
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Row(
      children: [
        SolidIcon(icon, size: 68),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: t.textTheme.titleLarge!.copyWith(
                  color: warning ? t.colorScheme.error : null,
                ),
              ),
              if (body.isNotEmpty) Text(body, style: t.textTheme.bodySmall),
            ],
          ),
        ),
      ],
    );
  }
}

/// Một ý có biểu tượng nhỏ phía trước.
class NoteRow extends StatelessWidget {
  const NoteRow(this.icon, this.text, {super.key, this.color});
  final IconData icon;
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 20, color: color ?? context.colors.bar),
        ),
        const SizedBox(width: 12),
        Expanded(child: Text(text)),
      ],
    ),
  );
}

/// Lề chung, chừa chỗ cho thanh điều hướng nổi. [context] phải nằm trong body.
EdgeInsets pagePadding(BuildContext context, {double bottom = 24}) =>
    EdgeInsets.fromLTRB(
      20,
      12,
      20,
      bottom + MediaQuery.paddingOf(context).bottom,
    );

class IconBadge extends StatelessWidget {
  const IconBadge(this.icon, {super.key, this.size = 42});
  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: context.colors.badge,
      borderRadius: BorderRadius.circular(size / 3),
    ),
    child: Icon(icon, size: size / 2, color: context.colors.onBadge),
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: 26, bottom: trailing == null ? 12 : 4),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(text, style: Theme.of(context).textTheme.titleMedium),
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

/// Thẻ gồm nhiều dòng.
class TileGroup extends StatelessWidget {
  const TileGroup(this.children, {super.key});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(children: children),
    ),
  );
}

/// Thanh điều hướng dưới cùng.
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
    final color = on ? t.colorScheme.primary : t.colorScheme.onSurfaceVariant;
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
                        fontWeight: on ? FontWeight.w500 : null,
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
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.colors.page,
        boxShadow: const [
          BoxShadow(
            color: Color(0x14033236),
            blurRadius: 24,
            offset: Offset(0, -8),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 8),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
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
            color: last ? c.onSurface : null,
            fontWeight: last ? FontWeight.w500 : null,
          ),
        ),
        const SizedBox(height: 4),
        Expanded(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: FractionallySizedBox(
              heightFactor: n / max,
              child: Container(
                width: 14,
                constraints: const BoxConstraints(minHeight: 3),
                decoration: BoxDecoration(
                  color: last ? c.primary : context.colors.barMuted,
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        fit(label, t.textTheme.labelSmall!),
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
