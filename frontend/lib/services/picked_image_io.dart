import 'package:file_picker/file_picker.dart';

import 'picked_image_data.dart';

Future<List<PickedImageData>?> pickImages({required bool allowMultiple}) async {
  final FilePickerResult? result = await FilePicker.platform.pickFiles(
    type: FileType.custom,
    allowedExtensions: <String>['jpg', 'jpeg', 'png'],
    allowMultiple: allowMultiple,
    withData: true,
  );
  final List<PlatformFile> files = result?.files ?? <PlatformFile>[];
  if (files.isEmpty) return null;
  return files
      .where((PlatformFile file) => file.bytes != null)
      .map(
        (PlatformFile file) => PickedImageData(
          path: file.path,
          bytes: file.bytes!,
          name: file.name,
        ),
      )
      .toList();
}
