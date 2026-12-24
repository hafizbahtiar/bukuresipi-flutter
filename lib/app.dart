import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'core/theme/theme_reveal.dart';
import 'core/utils/time_format.dart';
import 'core/network/update_gate.dart';
import 'core/router/app_router.dart';
import 'core/settings/locale_controller.dart';
import 'core/settings/theme_controller.dart';
import 'core/theme/app_theme.dart';
import 'features/family/presentation/family_controller.dart';
import 'features/auth/presentation/auth_controller.dart';
import 'features/places/presentation/places_controller.dart';
import 'features/push/push_controller.dart';
import 'features/push/push_messaging.dart';
import 'features/recipes/presentation/recipes_controller.dart';
import 'core/widgets/system_pages.dart';
import 'features/notifications/presentation/widgets/inbox_bell.dart';
import 'features/push/push_routes.dart';
import 'features/shares/domain/share_repository.dart';
import 'features/shares/presentation/recent_shares.dart';
import 'features/shares/presentation/share_intake.dart';
import 'features/shopping/presentation/shopping_controller.dart';
import 'l10n/gen/app_localizations.dart';

class BukuresipiApp extends StatefulWidget {
  const BukuresipiApp({super.key, this.navigatorObservers = const []});

  /// Screen tracking for the router: Firebase Analytics' observer, on Android.
  final List<NavigatorObserver> navigatorObservers;

  @override
  State<BukuresipiApp> createState() => _BukuresipiAppState();
}

class _BukuresipiAppState extends State<BukuresipiApp> {
  late final GoRouter _router = buildRouter(
    context.read<AuthController>(),
    context.read<UpdateGate>(),
    observers: widget.navigatorObservers,
  );

  @override
  void initState() {
    super.initState();
    // Shares can arrive before the first frame (app opened from the share sheet): start once the router exists.
    final shares = context.read<ShareIntake>();
    shares.onShow = () => _openOver('/share');
    shares.start();
    final push = context.read<PushController?>();
    if (push != null) {
      push
        ..onForeground = _foreground
        ..onTap = _openShare
        // A new sign-in opens the device list (sign that one out); a family change opens the family; a badge, Badges;
        // an e-invoice reminder, its receipt; a market open tonight, its place.
        ..onTypeTap = (type, data) {
          // The owner's "new version" message: Play's update, as Home's chip.
          if (type == 'update') return _updateApp();
          if (pushPath(type, data) case final path?) _router.push(path);
        }
        ..start();
    }
  }

  final _messenger = GlobalKey<ScaffoldMessengerState>();

  /// Android shows no system notification while the app is open, so the app says it itself.
  void _foreground(ForegroundPush push) {
    inboxChanged.value++; // it is in the inbox now: the bell's dot
    // Only a share read or a family change changes the lists; a badge or a reminder doesn't.
    if (push.data['shareId'] != null) _reload();
    if (push.data['type'] == 'family') {
      // Joined, removed or made owner: the family, its shared list, places and recipes.
      this.context.read<FamilyController?>()?.load();
      this.context.read<ShoppingController>().load();
      _reload();
    }
    final title = push.title;
    final context = _messenger.currentContext;
    if (title == null || context == null) return;
    final shareId = push.data['shareId'];
    _messenger.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 5),
          content: Text(push.body == null ? title : '$title\n${push.body}'),
          action: switch ((
            shareId,
            pushPath(push.data['type'] ?? '', push.data),
          )) {
            (final String id, _) => SnackBarAction(
              label: AppLocalizations.of(context).openPlace,
              onPressed: () => _openShare(id),
            ),
            _ when push.data['type'] == 'update' => SnackBarAction(
              label: AppLocalizations.of(context).updateAvailable,
              onPressed: _updateApp,
            ),
            (_, final String path) => SnackBarAction(
              label: AppLocalizations.of(context).openPlace,
              onPressed: () => _router.push(path),
            ),
            _ => null,
          },
        ),
      );
  }

  /// Play's update from a push or its banner. The page's context, under the ScaffoldMessenger: the messenger's own
  /// context has none above it, so the store-page fallback (openLink's snackbar) threw.
  void _updateApp() {
    final page = _router.routerDelegate.navigatorKey.currentContext;
    if (page != null) updateApp(page);
  }

  /// Signed out: go(), so the redirect replaces the page with the sign-in page.
  void _openOver(String path) =>
      context.read<AuthController>().status == AuthStatus.signedIn
      ? openOver(_router, path)
      : _router.go(path);

  void _reload() {
    context.read<RecentShares>().load();
    context.read<PlacesController>().load();
    context.read<RecipesController>().load();
  }

  /// A tapped "share ready" push: the recipe or place it saved, else Simpanan (it shows failed shares).
  Future<void> _openShare(String shareId) async {
    final places = context.read<PlacesController>();
    final shares = context.read<ShareRepository>();
    context.read<RecentShares>().load();
    context.read<RecipesController>().load(); // places load below, awaited
    try {
      final share = await shares.get(shareId);
      if (share.recipeId case final id?) return _openOver('/recipes/$id');
      if (share.placeId case final placeId?) {
        await places.load();
        final place = places.places
            .where((p) => p.restaurant.id == placeId)
            .firstOrNull;
        if (place != null) return _openOver('/places/${place.id}');
      }
    } catch (_) {
      // Signed out, offline or gone: the book is the right place anyway.
    }
    // Couldn't read (or nothing found): Simpanan's inbox has Try again and Send a screenshot.
    _openOver('/saved');
  }

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    title: 'Bukuresipi',
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light(),
    darkTheme: AppTheme.dark(),
    themeMode: context.watch<ThemeController>().mode,
    // One rebuild per theme change, not 200 ms of the whole app blending colours: the circle (ThemeReveal) is the
    // animation, and a blend under it would only cost frames.
    themeAnimationDuration: Duration.zero,
    locale: context.watch<LocaleController>().locale,
    supportedLocales: LocaleController.supported,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      MalayTimeDelegate(), // before Flutter's: AM/PM in Malay too
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    routerConfig: _router,
    scaffoldMessengerKey: _messenger,
    // Settings' theme switch spreads the new theme as a circle from the tap.
    // extended_image (photo viewer, crop editor, its spinner) still reads package:flutter/material's Theme; the
    // bridge hands it this theme's colours. Drop it once extended_image moves to material_ui.
    builder: (context, child) => ThemeReveal(
      // ignore: deprecated_member_use
      child: MaterialUiCompatibilityBridge(child: child ?? const SizedBox()),
    ),
  );
}
