import 'package:material_ui/material_ui.dart';

/// Brand from the website (bukuresipi-astro global.css): a notebook page. Paper, ink, pale-blue rules, a red margin
/// line, pandan green, kunyit yellow. Familjen Grotesk for text; Caveat (handwriting) only for what a person would
/// write by hand: page titles, section headings, step numbers and the user's own notes.
abstract final class AppTheme {
  static const pandan = Color(0xFF2F6B3B);

  static ThemeData light() => _build(Notebook.light, Brightness.light);
  static ThemeData dark() => _build(Notebook.dark, Brightness.dark);

  static ThemeData _build(Notebook nb, Brightness brightness) {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: pandan,
          brightness: brightness,
        ).copyWith(
          primary: nb.pandan,
          onPrimary: nb.paper,
          secondary: nb.kunyit,
          onSecondary: const Color(0xFF17231B),
          surface: nb.paper,
          onSurface: nb.ink,
          onSurfaceVariant: nb.inkSoft,
          outline: nb.edge,
          outlineVariant: nb.line,
          error: nb.errorInk,
          onError: nb.paper,
          surfaceContainerLowest: nb.paper,
          surfaceContainerLow: nb.mist,
          surfaceContainer: nb.mist,
        );
    final base = ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      fontFamily: 'FamiljenGrotesk',
      scaffoldBackgroundColor: nb.paper,
    );
    final text = base.textTheme.apply(bodyColor: nb.ink, displayColor: nb.ink);
    return base.copyWith(
      textTheme: text,
      extensions: [
        nb.copyWith(
          hand: TextStyle(
            fontFamily: 'Caveat',
            color: nb.pandanDeep,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
      appBarTheme: AppBarTheme(
        backgroundColor: nb.paper,
        surfaceTintColor: Colors.transparent,
        foregroundColor: nb.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: nb.paper,
        surfaceTintColor: Colors.transparent,
        indicatorColor: nb.mist,
        height: 64,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => text.labelMedium?.copyWith(
            fontWeight: s.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
            color: s.contains(WidgetState.selected)
                ? nb.pandanDeep
                : nb.inkSoft,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(
            color: s.contains(WidgetState.selected)
                ? nb.pandanDeep
                : nb.inkSoft,
          ),
        ),
      ),
      dividerTheme: DividerThemeData(color: nb.rule, thickness: 1, space: 1),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: nb.edge),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: nb.edge),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: nb.pandan, width: 2),
        ),
        filled: true,
        fillColor: nb.paper,
        errorMaxLines: 2,
        helperMaxLines: 3, // a field's rule ("1-40 letters, …") is read whole, never cut to one line
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
          textStyle: text.labelLarge?.copyWith(
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      // Pandan, pill-shaped like the filled buttons: the book's one "new" action (Recipes > New recipe).
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: nb.pandan,
        foregroundColor: scheme.onPrimary,
        shape: const StadiumBorder(),
        extendedSizeConstraints: const BoxConstraints.tightFor(
          height: kMinInteractiveDimension,
        ),
        extendedPadding: const EdgeInsets.symmetric(horizontal: 16),
        extendedIconLabelSpacing: 8,
        iconSize: 20,
        extendedTextStyle: text.labelLarge?.copyWith(
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
      ),
      // Off reads as the notebook's paper and pencil, not Material's grey: a mist track with a pencil-line edge
      // and a soft ink thumb. On: pandan with a paper thumb. Disabled: the same, faded.
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) {
          final on = s.contains(WidgetState.selected);
          final c = on ? nb.paper : nb.inkSoft.withValues(alpha: 0.75);
          return s.contains(WidgetState.disabled)
              ? c.withValues(alpha: 0.4)
              : c;
        }),
        trackColor: WidgetStateProperty.resolveWith((s) {
          final on = s.contains(WidgetState.selected);
          final c = on ? nb.pandan : nb.mist;
          return s.contains(WidgetState.disabled)
              ? c.withValues(alpha: 0.4)
              : c;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((s) {
          if (s.contains(WidgetState.selected)) return Colors.transparent;
          final c = nb.inkSoft.withValues(alpha: 0.35);
          return s.contains(WidgetState.disabled)
              ? c.withValues(alpha: 0.15)
              : c;
        }),
        trackOutlineWidth: const WidgetStatePropertyAll(1.5),
        overlayColor: WidgetStateProperty.resolveWith(
          (s) =>
              s.contains(WidgetState.pressed) || s.contains(WidgetState.focused)
              ? nb.pandan.withValues(alpha: 0.12)
              : null,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: nb.paper,
        surfaceTintColor: Colors.transparent,
        // Every sheet shows it can be pulled down, including a plain showModalBottomSheet.
        showDragHandle: true,
        dragHandleColor: nb.inkSoft.withValues(alpha: 0.4),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: nb.paper,
        surfaceTintColor: Colors.transparent,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: nb.ink,
      ),
      // Every page opens with Android's standard fade-forwards; only the sign-in pages turn like a book
      // (`book: true` in app_router.dart).
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.macOS: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.fuchsia: FadeForwardsPageTransitionsBuilder(),
        },
      ),
    );
  }
}

/// The notebook's colours and handwriting. Read with `Notebook.of(context)`.
class Notebook extends ThemeExtension<Notebook> {
  const Notebook({
    required this.paper,
    required this.ink,
    required this.inkSoft,
    required this.rule,
    required this.margin,
    required this.pandan,
    required this.pandanDeep,
    required this.mist,
    required this.kunyit,
    required this.line,
    this.hand = const TextStyle(fontStyle: FontStyle.italic),
  });

  final Color paper,
      ink,
      inkSoft,
      rule,
      margin,
      pandan,
      pandanDeep,
      mist,
      kunyit,
      line;

  /// Handwriting (Caveat); plain italic until the theme sets it (tests).
  final TextStyle hand;

  static const light = Notebook(
    paper: Color(0xFFFFFFFF),
    ink: Color(0xFF17231B),
    inkSoft: Color(0xFF4A5A4F),
    rule: Color(0xFFCFE0F1),
    margin: Color(0xFFD23C35),
    pandan: Color(0xFF2F6B3B),
    pandanDeep: Color(0xFF1F4A29),
    mist: Color(0xFFEDF4EC),
    kunyit: Color(0xFFF6C945),
    line: Color(0xFFDFE7DD),
  );

  static const dark = Notebook(
    paper: Color(0xFF131A15),
    ink: Color(0xFFE6EDE7),
    inkSoft: Color(0xFFA3B2A7),
    rule: Color(0xFF26364A),
    margin: Color(0xFFB4504A),
    pandan: Color(0xFF7FBF8A),
    pandanDeep: Color(0xFFA6D7AE),
    mist: Color(0xFF1C2820),
    kunyit: Color(0xFFF6C945),
    line: Color(0xFF2A362D),
  );

  // Keep the printed margin muted and the text readable on dark paper.
  Color get errorInk => paper.computeLuminance() < 0.5
      ? const Color(0xFFFFA39B)
      : const Color(0xFFB52D28);

  /// The edge of a field or an outlined button: at least 3:1 on [paper]. [line] is only for cards and dividers.
  Color get edge => paper.computeLuminance() < 0.5
      ? const Color(0xFF647367)
      : const Color(0xFF7F8D84);

  /// [kunyit] for an icon on [paper]: the brand yellow is 1.6:1 on white, this is 3.6:1.
  Color get kunyitInk =>
      paper.computeLuminance() < 0.5 ? kunyit : const Color(0xFFB27C00);

  static Notebook of(BuildContext context) {
    final t = Theme.of(context);
    return t.extension<Notebook>() ??
        (t.brightness == Brightness.dark ? dark : light);
  }

  @override
  Notebook copyWith({TextStyle? hand}) => Notebook(
    paper: paper,
    ink: ink,
    inkSoft: inkSoft,
    rule: rule,
    margin: margin,
    pandan: pandan,
    pandanDeep: pandanDeep,
    mist: mist,
    kunyit: kunyit,
    line: line,
    hand: hand ?? this.hand,
  );

  @override
  // Blends every colour, so a light/dark switch fades the whole notebook (MaterialApp animates the theme).
  Notebook lerp(Notebook? other, double t) => other == null
      ? this
      : Notebook(
          paper: Color.lerp(paper, other.paper, t)!,
          ink: Color.lerp(ink, other.ink, t)!,
          inkSoft: Color.lerp(inkSoft, other.inkSoft, t)!,
          rule: Color.lerp(rule, other.rule, t)!,
          margin: Color.lerp(margin, other.margin, t)!,
          pandan: Color.lerp(pandan, other.pandan, t)!,
          pandanDeep: Color.lerp(pandanDeep, other.pandanDeep, t)!,
          mist: Color.lerp(mist, other.mist, t)!,
          kunyit: Color.lerp(kunyit, other.kunyit, t)!,
          line: Color.lerp(line, other.line, t)!,
          hand: TextStyle.lerp(hand, other.hand, t)!,
        );
}
