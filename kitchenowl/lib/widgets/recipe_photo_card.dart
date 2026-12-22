// KitchenOwlPlus: recipe photo shown as a card instead of a stretched banner.
import 'package:flutter_blurhash/flutter_blurhash.dart';
import 'package:material_ui/material_ui.dart';
import 'package:kitchenowl/pages/photo_view_page.dart';
import 'package:kitchenowl/widgets/image_provider.dart';
import 'package:transparent_image/transparent_image.dart';

/// The recipe photo at a natural 4:3 shape, like the recipe grid card but
/// larger. Upstream's full-width banner crops photos heavily on wide screens.
/// Tap to open the full photo.
class RecipePhotoCard extends StatelessWidget {
  final String title;
  final String image;
  final String? imageHash;

  /// Caps the card on wide screens so the photo isn't blown up.
  static const double maxWidth = 560;

  const RecipePhotoCard({
    super.key,
    required this.title,
    required this.image,
    this.imageHash,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: maxWidth),
          child: AspectRatio(
            aspectRatio: 4 / 3,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: GestureDetector(
                onTap: () => Navigator.of(context, rootNavigator: true).push(
                  MaterialPageRoute(
                    builder: (context) => PhotoViewPage(
                      title: title,
                      imageProvider: getImageProvider(context, image),
                    ),
                  ),
                ),
                child: FadeInImage(
                  fit: BoxFit.cover,
                  placeholder: imageHash != null
                      ? BlurHashImage(imageHash!)
                      : MemoryImage(kTransparentImage) as ImageProvider,
                  image: getImageProvider(context, image, maxWidth: 1024),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
