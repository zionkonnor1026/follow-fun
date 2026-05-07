import 'dart:typed_data';

class PickedImageData {
  const PickedImageData({this.path, required this.bytes, required this.name});

  final String? path;
  final Uint8List bytes;
  final String name;
}
