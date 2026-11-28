import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What the open camera's photo is for ('meal', 'receipt'); set only while the camera is open.
const cameraForKey = 'camera.for';

/// The phone's camera, noting first what the photo is for: a phone short of memory may close this app while the
/// camera is open, and the photo then comes back to a fresh start ([lostPhoto]) instead of to the screen that asked.
Future<XFile?> takePhoto(
  String purpose, {
  double? maxSide,
  int? quality,
  ImagePicker? picker,
}) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(cameraForKey, purpose);
  try {
    return await (picker ?? ImagePicker()).pickImage(
      source: ImageSource.camera,
      maxWidth: maxSide,
      maxHeight: maxSide,
      imageQuality: quality,
    );
  } finally {
    await prefs.remove(cameraForKey);
  }
}

/// At start: the photo [takePhoto] took for [purpose] when Android closed the app meanwhile, once; else null.
Future<({String purpose, String path})?> lostPhoto({
  ImagePicker? picker,
}) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final purpose = prefs.getString(cameraForKey);
    if (purpose == null) return null;
    await prefs.remove(cameraForKey);
    final lost = await (picker ?? ImagePicker()).retrieveLostData();
    final file = lost.file ?? lost.files?.firstOrNull;
    return file == null ? null : (purpose: purpose, path: file.path);
  } catch (_) {
    return null; // Android only (other phones never lose it this way); a start must never fail on it
  }
}
