import 'package:material_ui/material_ui.dart';

const background = Color(0xff140123);
const panel = Color(0xff2a103d);
const muted = Color(0xffb5abc9);
const accent = Color(0xffef9bff);
const brand = LinearGradient(
  colors: [Color(0xff7746ff), Color(0xffc037e9), Color(0xfff431ff)],
);

// styleFrom(foregroundColor: ...) also creates its own hover overlay.
// Reuse this property on those local styles as well as the theme defaults.
const phoneOverlay = WidgetStateProperty<Color?>.fromMap({
  WidgetState.pressed: null,
  WidgetState.focused: null,
  WidgetState.hovered: Colors.transparent,
});
const _phoneButton = ButtonStyle(overlayColor: phoneOverlay);

// Keep the hit target larger than the icon. Press feedback belongs to the
// icon itself, so it cannot touch an adjacent avatar or action.
Widget _iconFeedback(
  BuildContext context,
  Set<WidgetState> states,
  Widget? child,
) {
  // With TooltipVisibility off, Material omits the RawTooltip that normally
  // supplies the button's accessible name.
  final label = TooltipVisibility.of(context)
      ? null
      : context.findAncestorWidgetOfExactType<IconButton>()?.tooltip;
  final icon = Opacity(
    opacity: states.contains(WidgetState.pressed) ? .6 : 1,
    child: child,
  );
  return label == null ? icon : Semantics(label: label, child: icon);
}

final voiceTheme = ThemeData(
  brightness: Brightness.dark,
  scaffoldBackgroundColor: background,
  hoverColor: Colors.transparent,
  iconButtonTheme: const IconButtonThemeData(
    style: ButtonStyle(
      overlayColor: WidgetStateProperty<Color?>.fromMap({
        WidgetState.pressed: Colors.transparent,
        WidgetState.hovered: Colors.transparent,
      }),
      foregroundBuilder: _iconFeedback,
    ),
  ),
  textButtonTheme: const TextButtonThemeData(style: _phoneButton),
  filledButtonTheme: const FilledButtonThemeData(style: _phoneButton),
  outlinedButtonTheme: const OutlinedButtonThemeData(style: _phoneButton),
  tabBarTheme: const TabBarThemeData(overlayColor: phoneOverlay),
  colorScheme: ColorScheme.fromSeed(
    seedColor: accent,
    brightness: Brightness.dark,
    surface: panel,
    primary: accent,
  ),
  appBarTheme: const AppBarTheme(
    backgroundColor: background,
    centerTitle: false,
    scrolledUnderElevation: 0,
  ),
  inputDecorationTheme: InputDecorationTheme(
    // Desktop compact density otherwise subtracts vertical space from the editor.
    visualDensity: VisualDensity.standard,
    hoverColor: Colors.transparent,
    filled: true,
    fillColor: panel,
    hintStyle: const TextStyle(color: muted),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: BorderSide.none,
    ),
  ),
  chipTheme: const ChipThemeData(
    side: BorderSide.none,
    selectedColor: Color(0xff744ac5),
  ),
);
