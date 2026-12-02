import 'package:flutter/material.dart';

import 'theme.dart';

/// Product photo widget.
/// - `imageUrl` khaali / fail ho to default placeholder dikhta hai
/// - baad me real photo aane par sirf backend ka `image_url` bhar dena hai
class ProductImage extends StatelessWidget {
  const ProductImage({
    super.key,
    this.imageUrl,
    this.width = 44,
    this.height = 44,
    this.radius = 10,
  });

  final String? imageUrl;
  final double width;
  final double height;
  final double radius;

  static const String defaultAsset = 'assets/products/default_product.png';

  Widget _fallback() => Image.asset(defaultAsset, width: width, height: height, fit: BoxFit.cover);

  @override
  Widget build(BuildContext context) {
    final url = (imageUrl ?? '').trim();
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Container(
        width: width,
        height: height,
        color: Rgt.primarySoft,
        child: url.isEmpty
            ? _fallback()
            : Image.network(
                url,
                width: width,
                height: height,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => _fallback(),
                loadingBuilder: (context, child, progress) => progress == null
                    ? child
                    : const Center(
                        child: SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
              ),
      ),
    );
  }
}
