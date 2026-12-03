import 'package:bukuresipi_flutter/features/places/presentation/location.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';

void main() {
  test('why no location: the phone\'s switch first, then the app\'s permission, else no fix in time', () {
    expect(
      issueOf(serviceOn: false, permission: LocationPermission.whileInUse),
      LocationIssue.serviceOff,
    );
    expect(
      issueOf(serviceOn: true, permission: LocationPermission.deniedForever),
      LocationIssue.blocked,
    );
    expect(
      issueOf(serviceOn: true, permission: LocationPermission.denied),
      LocationIssue.refused,
    );
    expect(
      issueOf(serviceOn: true, permission: LocationPermission.whileInUse),
      LocationIssue.noFix,
    );
  });
}
