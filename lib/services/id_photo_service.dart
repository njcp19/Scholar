import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class IdPhotoService {
  static const maxUploadBytes = 2 * 1024 * 1024;

  Future<XFile?> pick() => ImagePicker().pickImage(
        source: ImageSource.camera,
        preferredCameraDevice: CameraDevice.rear,
      );

  Future<Uint8List> compress(File file) async {
    final input = await file.readAsBytes();
    return compressBytes(input);
  }

  Future<Uint8List> compressBytes(Uint8List input) =>
      compute(_compressJpeg, input);

  Future<String> upload(File file) async {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final bytes = await compress(file);
    final path = '$uid/id/${DateTime.now().microsecondsSinceEpoch}.jpg';
    await Supabase.instance.client.storage.from('selfies').uploadBinary(
          path,
          bytes,
          fileOptions:
              const FileOptions(contentType: 'image/jpeg', upsert: false),
        );
    return path;
  }

  Future<String> signedUrl(String path) => Supabase.instance.client.storage
      .from('selfies')
      .createSignedUrl(path, 60);
}

Uint8List _compressJpeg(Uint8List input) {
  final decoded = img.decodeImage(input);
  if (decoded == null) {
    throw const FormatException('Could not decode the ID photo.');
  }

  final oriented = img.bakeOrientation(decoded);
  final longestEdge =
      oriented.width > oriented.height ? oriented.width : oriented.height;
  final resized = longestEdge > 1600
      ? img.copyResize(
          oriented,
          width: oriented.width >= oriented.height
              ? 1600
              : (oriented.width * 1600 / oriented.height).round(),
          height: oriented.height > oriented.width
              ? 1600
              : (oriented.height * 1600 / oriented.width).round(),
        )
      : oriented;

  for (var quality = 80; quality >= 10; quality -= 10) {
    final bytes = Uint8List.fromList(img.encodeJpg(resized, quality: quality));
    if (bytes.length <= IdPhotoService.maxUploadBytes) return bytes;
  }
  throw StateError('The ID photo is too large to upload.');
}
