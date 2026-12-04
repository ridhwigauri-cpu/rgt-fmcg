import 'package:flutter/material.dart';

import '../services/field_service.dart';
import 'product_image.dart';
import 'session.dart';
import 'theme.dart';
import 'widgets.dart';

/// Profile photo - teeno login (customer, executive, admin) me.
/// Avatar par tap karke camera/gallery se nayi photo lag jati hai.
class ProfilePhotoButton extends StatelessWidget {
  const ProfilePhotoButton({super.key, this.size = 42});
  final double size;

  Future<void> _pick(BuildContext context) async {
    try {
      final data = await FieldService.instance.pickPhoto(maxWidth: 600, quality: 55);
      if (data == null) return;
      await AppSession.instance.updatePhoto(data);
      if (context.mounted) showSnack(context, 'Profile photo update ho gayi');
    } catch (e) {
      if (context.mounted) showSnack(context, '$e', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: AppSession.instance,
      builder: (context, _) {
        final photo = '${AppSession.instance.user?['photo_url'] ?? ''}';
        return GestureDetector(
          onTap: () => _pick(context),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              ProductImage(imageUrl: photo, width: size, height: size, circle: true),
              Positioned(
                right: -2,
                bottom: -2,
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: Rgt.accent,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 1.6),
                  ),
                  child: Icon(Icons.photo_camera,
                      size: size * 0.26, color: Colors.white),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
