import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

class ProfileImageService {
  ProfileImageService({ImagePicker? picker})
    : _picker = picker ?? ImagePicker();
  final ImagePicker _picker;

  Future<String?> pickAndCrop({
    required ImageSource source,
    required String userId,
  }) async {
    final picked = await _picker.pickImage(
      source: source,
      imageQuality: 82,
      maxWidth: 800,
      maxHeight: 800,
    );
    if (picked == null) return null;

    if (kIsWeb) {
      final bytes = await picked.readAsBytes();
      final isPng = picked.name.toLowerCase().endsWith('.png');
      final mime = isPng ? 'png' : 'jpeg';
      return 'data:image/$mime;base64,${base64Encode(bytes)}';
    }

    String finalSourcePath = picked.path;
    final supportsNativeCropper = Platform.isAndroid || Platform.isIOS;
    if (supportsNativeCropper) {
      final cropped = await ImageCropper().cropImage(
        sourcePath: picked.path,
        compressQuality: 84,
        uiSettings: [
          AndroidUiSettings(
            toolbarTitle: 'Crop profile photo',
            lockAspectRatio: true,
            aspectRatioPresets: [CropAspectRatioPreset.square],
          ),
          IOSUiSettings(
            title: 'Crop profile photo',
            aspectRatioLockEnabled: true,
          ),
        ],
      );
      if (cropped == null) return null;
      finalSourcePath = cropped.path;
    }

    final root = await getApplicationSupportDirectory();
    final directory = Directory('${root.path}/profiles');
    await directory.create(recursive: true);
    final extension = finalSourcePath.toLowerCase().endsWith('.png')
        ? 'png'
        : 'jpg';
    final destination = File(
      '${directory.path}/${userId}_${DateTime.now().microsecondsSinceEpoch}.$extension',
    );
    await File(finalSourcePath).copy(destination.path);
    return destination.path;
  }

  /// Encodes a stored local file (or passes through an existing data/http URI)
  /// as a compact data URI suitable for syncing with the backend database.
  static Future<String?> toUploadableDataUri(String? path) async {
    if (path == null || path.isEmpty) return null;
    if (path.startsWith('data:image/') ||
        path.startsWith('http://') ||
        path.startsWith('https://')) {
      return path;
    }
    if (kIsWeb) return null;
    final file = File(path);
    if (!await file.exists()) return null;
    final bytes = await file.readAsBytes();
    if (bytes.lengthInBytes > 400 * 1024) return null;
    final isPng = path.toLowerCase().endsWith('.png');
    final mime = isPng ? 'png' : 'jpeg';
    return 'data:image/$mime;base64,${base64Encode(bytes)}';
  }

  Future<void> remove(String? path) async {
    if (kIsWeb ||
        path == null ||
        path.isEmpty ||
        path.startsWith('data:') ||
        path.startsWith('http://') ||
        path.startsWith('https://') ||
        path.startsWith('blob:')) {
      return;
    }
    final file = File(path);
    if (await file.exists()) await file.delete();
  }
}
