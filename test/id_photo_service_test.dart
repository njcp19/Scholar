import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:scholar_wallet/services/id_photo_service.dart';

void main() {
  test('ID JPEG is resized to a 1600px long edge and stays below 2MB',
      () async {
    final source = img.Image(width: 2200, height: 1200);
    final input = Uint8List.fromList(img.encodePng(source));

    final compressed = await IdPhotoService().compressBytes(input);
    final decoded = img.decodeImage(compressed)!;

    expect(decoded.width, 1600);
    expect(decoded.height, 873);
    expect(compressed.length, lessThanOrEqualTo(2 * 1024 * 1024));
  });
}
