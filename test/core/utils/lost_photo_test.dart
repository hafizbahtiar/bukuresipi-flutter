import 'package:bukuresipi_flutter/core/utils/lost_photo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The camera, and what Android hands back after it closed the app meanwhile.
class _Picker extends ImagePicker {
  _Picker({this.lost});

  final XFile? lost;
  String? noteWhileOpen; // what was noted while "the camera" was open
  var asked = 0;

  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) async {
    noteWhileOpen = (await SharedPreferences.getInstance()).getString(
      cameraForKey,
    );
    return XFile('/tmp/taken.jpg');
  }

  @override
  Future<LostDataResponse> retrieveLostData() async {
    asked++;
    return lost == null
        ? LostDataResponse.empty()
        : LostDataResponse(file: lost, type: RetrieveType.image);
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'the camera notes what the photo is for while it is open, then forgets it',
    () async {
      final picker = _Picker();
      final photo = await takePhoto('meal', picker: picker);
      expect(photo?.path, '/tmp/taken.jpg');
      expect(picker.noteWhileOpen, 'meal');
      expect(
        (await SharedPreferences.getInstance()).getString(cameraForKey),
        isNull,
      );
    },
  );

  test('Android closed the app while the camera was open: the photo comes back with its purpose, once', () async {
    SharedPreferences.setMockInitialValues({cameraForKey: 'receipt'});
    final picker = _Picker(lost: XFile('/data/lost.jpg'));
    expect(await lostPhoto(picker: picker), (
      purpose: 'receipt',
      path: '/data/lost.jpg',
    ));
    expect(await lostPhoto(picker: picker), isNull); // not a second time
  });

  test('a normal start (no camera was open) never asks Android, and nothing noted but no photo is null', () async {
    final picker = _Picker(lost: XFile('/data/old.jpg'));
    expect(await lostPhoto(picker: picker), isNull);
    expect(picker.asked, 0);
    SharedPreferences.setMockInitialValues({cameraForKey: 'meal'});
    expect(await lostPhoto(picker: _Picker()), isNull);
  });
}
