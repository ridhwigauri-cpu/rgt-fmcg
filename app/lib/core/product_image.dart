import 'dart:convert';

import 'package:flutter/material.dart';

import 'theme.dart';

/// Product / customer photo.
/// - `imageUrl` khaali ho ya load fail ho to default placeholder
/// - `data:image/...;base64,...` (DB me stored photo) aur `http(s)` dono support
class ProductImage extends StatelessWidget {
  const ProductImage({
    super.key,
    this.imageUrl,
    this.width = 44,
    this.height = 44,
    this.radius = 10,
    this.circle = false,
  });

  final String? imageUrl;
  final double width;
  final double height;
  final double radius;
  final bool circle;

  static const String defaultAsset = 'assets/products/default_product.png';

  Widget _fallback() => Image.asset(defaultAsset, width: width, height: height, fit: BoxFit.cover);

  Widget _build(String url) {
    if (url.startsWith('data:')) {
      try {
        final comma = url.indexOf(',');
        final bytes = base64Decode(url.substring(comma + 1));
        return Image.memory(bytes, width: width, height: height, fit: BoxFit.cover);
      } catch (_) {
        return _fallback();
      }
    }
    return Image.network(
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
    );
  }

  @override
  Widget build(BuildContext context) {
    final url = (imageUrl ?? '').trim();
    final child = url.isEmpty ? _fallback() : _build(url);
    return Container(
      width: width,
      height: height,
      color: Rgt.primarySoft,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(circle ? height / 2 : radius),
        child: child,
      ),
    );
  }
}
