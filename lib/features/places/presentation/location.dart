import 'package:material_ui/material_ui.dart';
import 'package:geolocator/geolocator.dart';

import '../../../l10n/gen/app_localizations.dart';

/// Foreground position updates (50 m filter). Callers stop listening when the map is not visible;
/// there is no background tracking.
Stream<({double lat, double lng})> positionUpdates() =>
    Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 50,
      ),
    ).map((p) => (lat: p.latitude, lng: p.longitude));

/// One location ask: permission if needed, then one high-accuracy fix. Null = refused or unavailable, or no fix
/// within [timeLimit] (the permission dialog does not count against it; indoors, or a phone without Play services,
/// a fix can take minutes: a button must not spin that long). [ask] false: no permission dialog, not allowed yet = null.
Future<Position?> currentPosition({
  Duration timeLimit = const Duration(seconds: 15),
  bool ask = true,
}) async {
  try {
    var permission = await Geolocator.checkPermission();
    if (ask && permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return null;
    }
    return await Geolocator.getCurrentPosition(
      locationSettings: LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: timeLimit,
      ),
    );
  } catch (_) {
    return null;
  }
}

/// Where to open a map when nothing better is known: the phone's last fix (instant, no GPS wait), else one fresh
/// fix of at most 5 s. Null = refused or unavailable.
Future<({double lat, double lng})?> startPosition() async {
  try {
    if (await Geolocator.getLastKnownPosition() case final p?) {
      return (lat: p.latitude, lng: p.longitude);
    }
  } catch (_) {} // no permission yet: currentPosition asks
  final p = await currentPosition(timeLimit: const Duration(seconds: 5));
  return p == null ? null : (lat: p.latitude, lng: p.longitude);
}

/// The phone's last known position, or null: never asks for permission, never waits for a fix.
Future<({double lat, double lng})?> lastKnownPosition() async {
  try {
    final p = await Geolocator.getLastKnownPosition();
    return p == null ? null : (lat: p.latitude, lng: p.longitude);
  } catch (_) {
    return null; // no permission (yet) or no location service
  }
}

/// Why [currentPosition] gave nothing: what the user can do about it differs.
enum LocationIssue { serviceOff, blocked, refused, noFix }

LocationIssue issueOf({
  required bool serviceOn,
  required LocationPermission permission,
}) => !serviceOn
    ? LocationIssue.serviceOff
    : switch (permission) {
        LocationPermission.deniedForever => LocationIssue.blocked,
        LocationPermission.denied => LocationIssue.refused,
        _ => LocationIssue.noFix,
      };

Future<LocationIssue> locationIssue() async {
  try {
    return issueOf(
      serviceOn: await Geolocator.isLocationServiceEnabled(),
      permission: await Geolocator.checkPermission(),
    );
  } catch (_) {
    return LocationIssue.refused;
  }
}

/// The location button found nothing: says why, with the phone's settings when they are the way out.
Future<void> showLocationIssue(
  ScaffoldMessengerState messenger,
  AppLocalizations l,
) async {
  final issue = await locationIssue();
  messenger.showSnackBar(
    SnackBar(
      content: Text(switch (issue) {
        LocationIssue.serviceOff => l.locationServiceOff,
        LocationIssue.blocked => l.locationBlocked,
        LocationIssue.refused => l.locationDenied,
        LocationIssue.noFix => l.locationNoFix,
      }),
      action: switch (issue) {
        LocationIssue.serviceOff => SnackBarAction(
          label: l.settingsTitle,
          onPressed: Geolocator.openLocationSettings,
        ),
        LocationIssue.blocked => SnackBarAction(
          label: l.settingsTitle,
          onPressed: Geolocator.openAppSettings,
        ),
        _ => null,
      },
    ),
  );
}
