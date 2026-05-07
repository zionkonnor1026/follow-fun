import 'picked_image_io.dart'
    if (dart.library.html) 'picked_image_web.dart' as picker;
import 'picked_image_data.dart';

export 'picked_image_data.dart';

Future<List<PickedImageData>?> pickImages({required bool allowMultiple}) {
  return picker.pickImages(allowMultiple: allowMultiple);
}
