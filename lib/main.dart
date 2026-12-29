// Composition root: the only place that builds concrete classes. Everything below depends on interfaces
// (AuthRepository, TokenStore) handed down through Provider, so tests swap them for fakes.
import 'dart:async';
import 'dart:io';

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/ads/ads.dart';
import 'core/env/env.dart';
import 'core/network/api_client.dart';
import 'core/network/photo_cache.dart';
import 'core/network/update_gate.dart';
import 'core/settings/locale_controller.dart';
import 'core/settings/theme_controller.dart';
import 'core/storage/token_store.dart';
import 'features/auth/data/auth_api.dart';
import 'features/auth/data/google_auth.dart';
import 'features/auth/data/passkey_auth.dart';
import 'features/auth/data/auth_repository_impl.dart';
import 'features/auth/domain/auth_repository.dart';
import 'features/auth/presentation/auth_controller.dart';
import 'features/family/data/family_repository_impl.dart';
import 'features/family/presentation/family_controller.dart';
import 'features/owner/data/owner_repository_impl.dart';
import 'features/owner/domain/owner_repository.dart';
import 'features/places/data/places_repository_impl.dart';
import 'features/places/presentation/places_controller.dart';
import 'features/places/presentation/save_prefs.dart';
import 'features/push/push_controller.dart';
import 'features/push/push_messaging.dart';
import 'features/recipes/data/recipes_repository_impl.dart';
import 'features/recipes/presentation/pages/pantry_page.dart' show clearPantry;
import 'features/recipes/presentation/recipes_controller.dart';
import 'features/shopping/data/shopping_repository_impl.dart';
import 'features/shopping/presentation/shopping_controller.dart';
import 'features/receipts/data/secure_einvoice_details.dart';
import 'features/receipts/domain/einvoice_details.dart';
import 'features/receipts/data/receipts_repository_impl.dart';
import 'features/receipts/domain/receipts_repository.dart';
import 'features/shares/data/plugin_incoming_shares.dart';
import 'features/shares/data/webview_caption_reader.dart';
import 'features/shares/data/share_repository_impl.dart';
import 'features/shares/domain/share_repository.dart';
import 'features/shares/presentation/recent_shares.dart';
import 'features/shares/presentation/share_intake.dart';

/// Android only until iOS has its Firebase file: pushes, Analytics and crash reports share the one Firebase app.
/// null = did not start; the app runs without them.
Future<FirebasePushMessaging?> _startFirebase() async {
  try {
    final messaging = await FirebasePushMessaging.start();
    // Crash reports: a Flutter error (a red screen, a failed build) and any async error nothing caught, so a bug
    // on someone's phone reaches the Crashlytics dashboard. Not from debug builds (`flutter run`, tests).
    final crashes = FirebaseCrashlytics.instance;
    await crashes.setCrashlyticsCollectionEnabled(!kDebugMode);
    FlutterError.onError = crashes.recordFlutterFatalError;
    PlatformDispatcher.instance.onError = (error, stack) {
      crashes.recordError(error, stack, fatal: true);
      return true;
    };
    return messaging;
  } catch (e) {
    // The log names why (e.g. google-services.json).
    debugPrint('firebase: did not start: $e');
    return null;
  }
}

/// However the session ends (sign-out, expired, ended from another phone, account deleted), what this account left in
/// memory and on this phone goes, so the next one starts clean.
void bindSignOut(
  AuthController auth,
  SharedPreferences prefs,
  PlacesController places,
  RecipesController recipes,
  ShoppingController shopping,
  FamilyController family,
) {
  void clear() {
    if (auth.status != AuthStatus.signedOut) return;
    places.clear();
    recipes.clear();
    shopping.clear();
    family.clear();
    clearSavePrefs(prefs);
    clearPantry(prefs);
  }

  auth.addListener(clear);
  clear(); // a launch with no session was signed out before this listened
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // The bundled fonts' licence asks to be carried with them (Credits > licences).
  LicenseRegistry.addLicense(() async* {
    for (final font in ['Caveat', 'FamiljenGrotesk']) {
      yield LicenseEntryWithLineBreaks([
        font,
      ], await rootBundle.loadString('assets/fonts/OFL-$font.txt'));
    }
  });
  // None of these needs another: started together, so the first screen waits for the slowest, not for the sum.
  // The two awaited further down never throw.
  final firebase = Platform.isAndroid ? _startFirebase() : null;
  final passkeysAvailable = Platform.isAndroid
      ? ChannelPasskeyAuth.available()
      : null;
  final tokens = SecureTokenStore();
  final (prefs, info, _) = await (
    SharedPreferences.getInstance(),
    PackageInfo.fromPlatform(),
    tokens.load(),
  ).wait;
  final einvoiceDetails = SecureEinvoiceDetails();

  final api = ApiClient(
    baseUrl: Env.apiBaseUrl,
    tokens: tokens,
    appVersion: info.version,
  );
  final AuthRepository authRepo = AuthRepositoryImpl(
    AuthApi(api.dio),
    tokens,
    prefs,
  );
  final auth = AuthController(
    authRepo,
    onAccountDeleted: einvoiceDetails.clearForAccountDeletion,
  );
  final update = UpdateGate();
  api
    ..onSessionEnded = auth.sessionEnded
    ..onUpdateRequired = update.markRequired;
  final photos = PhotoMemoryObserver()..accountChanged(auth.user?.id);
  WidgetsBinding.instance.addObserver(photos);
  auth.addListener(() => photos.accountChanged(auth.user?.id));
  auth.restore();
  unawaited(update.check());
  final places = PlacesController(PlacesRepositoryImpl(api.dio));
  final recipes = RecipesController(RecipesRepositoryImpl(api.dio));
  final shopping = ShoppingController(ShoppingRepositoryImpl(api.dio, prefs));
  // Joining or leaving changes the book, the recipes and which lists exist.
  final family = FamilyController(
    FamilyRepositoryImpl(api.dio),
    onChanged: () async {
      await Future.wait([places.load(), recipes.load(), shopping.load()]);
    },
  );
  family.addListener(() {
    // Read, and in none (left or removed): the family's list goes from this phone.
    if (family.loaded && !family.inFamily && family.error == null) {
      shopping.forgetFamily();
    }
  });
  bindSignOut(auth, prefs, places, recipes, shopping, family);
  final ShareRepository shareRepo = ShareRepositoryImpl(api.dio);
  final ReceiptsRepository receiptsRepo = ReceiptsRepositoryImpl(api.dio);
  final captions = WebViewCaptionReader();
  final recent = RecentShares(
    shareRepo,
    captions: captions,
    onFinished: () async {
      await places.load();
      await recipes.load();
    },
  );
  bindShareSession(
    auth,
    captions,
    clearRecent: recent.clear,
    clearBrowser: captions.clearSession,
  );
  final shares = ShareIntake(
    PluginIncomingShares(),
    shareRepo,
    auth,
    captions,
    prefs,
  ); // started by the app, once the router exists

  PushController? push;
  NavigatorObserver? analytics;
  if (await firebase case final messaging?) {
    analytics = FirebaseAnalyticsObserver(
      analytics: FirebaseAnalytics.instance,
    );
    push = PushController(messaging, api.dio, prefs, auth);
  }

  // Android only (iOS needs Sign in with Apple first, App Store 4.8), and only once the client id is in .env.
  final googleId = Env.googleServerClientId ?? '';
  final GoogleAuth? google = Platform.isAndroid && googleId.isNotEmpty
      ? PluginGoogleAuth(googleId)
      : null;
  // Android 9+ (iOS needs Associated Domains first). The API may still have passkeys off: the button then says so.
  final PasskeyAuth? passkeys = await passkeysAvailable ?? false
      ? ChannelPasskeyAuth()
      : null;
  auth.addListener(() {
    if (auth.status == AuthStatus.signedOut) {
      google?.signOut().catchError(
        (_) {},
      ); // next time: the account sheet, not the last account
    }
  });

  // Home ads: consent, then the SDK, after the first frame (the consent form needs the app on screen).
  WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(Ads.start()));
  runApp(
    MultiProvider(
      providers: [
        Provider<GoogleAuth?>.value(value: google),
        Provider<PasskeyAuth?>.value(value: passkeys),
        if (push != null)
          ChangeNotifierProvider<PushController>.value(value: push),
        Provider<ApiClient>.value(value: api),
        ChangeNotifierProvider.value(value: auth),
        ChangeNotifierProvider.value(value: update),
        Provider<ShareRepository>.value(value: shareRepo),
        Provider<ReceiptsRepository>.value(value: receiptsRepo),
        Provider<EinvoiceDetailsStore>.value(value: einvoiceDetails),
        ChangeNotifierProvider.value(value: shares),
        ChangeNotifierProvider.value(value: places),
        ChangeNotifierProvider.value(value: recipes),
        ChangeNotifierProvider.value(value: shopping),
        ChangeNotifierProvider.value(value: family),
        ChangeNotifierProvider.value(value: recent),
        Provider<OwnerRepository>.value(value: OwnerRepositoryImpl(api.dio)),
        ChangeNotifierProvider(create: (_) => LocaleController(prefs)),
        ChangeNotifierProvider(create: (_) => ThemeController(prefs)),
      ],
      child: BukuresipiApp(navigatorObservers: [?analytics]),
    ),
  );
}
