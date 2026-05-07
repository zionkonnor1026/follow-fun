import 'dart:async';
// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;
import 'dart:typed_data';

import 'picked_image_data.dart';

Future<List<PickedImageData>?> pickImages({required bool allowMultiple}) async {
  final html.FileUploadInputElement input = html.FileUploadInputElement()
    ..accept = 'image/jpeg,image/png'
    ..multiple = allowMultiple;
  final Completer<List<PickedImageData>?> completer =
      Completer<List<PickedImageData>?>();

  input.onChange.first.then((_) async {
    final List<html.File> files = input.files ?? <html.File>[];
    if (files.isEmpty) {
      completer.complete(null);
      return;
    }
    try {
      final List<PickedImageData> picked = <PickedImageData>[];
      for (final html.File file in files) {
        final html.FileReader reader = html.FileReader();
        final Future<html.ProgressEvent> loaded = reader.onLoad.first;
        final Future<Object?> failed = reader.onError.first.then<Object?>((_) {
          throw StateError('浏览器读取图片失败');
        });
        reader.readAsArrayBuffer(file);
        await Future.any<Object?>(<Future<Object?>>[
          loaded,
          failed,
        ]);
        final Object? result = reader.result;
        final Uint8List bytes = result is ByteBuffer
            ? Uint8List.view(result)
            : result is Uint8List
            ? result
            : throw StateError('浏览器未返回图片二进制内容');
        picked.add(PickedImageData(bytes: bytes, name: file.name));
      }
      completer.complete(picked);
    } catch (error, stackTrace) {
      completer.completeError(error, stackTrace);
    }
  });

  input.click();
  return completer.future;
}
