// KitchenOwlPlus: bullet for the recipe page's prep list.
import 'package:material_ui/material_ui.dart';

/// A solid chef's knife. Drawn here because Material has none and the knife in
/// the item icon font is a thin table knife that disappears at bullet size.
class ChefKnifeIcon extends StatelessWidget {
  final double? size;
  final Color? color;

  const ChefKnifeIcon({super.key, this.size, this.color});

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    return CustomPaint(
      size: Size.square(size ?? theme.size ?? 24),
      painter: _ChefKnifePainter(color ?? theme.color ?? Colors.black),
    );
  }
}

class _ChefKnifePainter extends CustomPainter {
  final Color color;

  const _ChefKnifePainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    // Drawn lying flat on a 24 x 24 grid, then tilted like a knife in use.
    canvas.scale(size.width / 24, size.height / 24);
    canvas.translate(12, 12);
    canvas.rotate(-0.6);
    canvas.translate(-12, -12);
    final paint = Paint()..color = color;

    // Blade: straight spine, deep heel, belly curving up to the tip.
    canvas.drawPath(
      Path()
        ..moveTo(9.6, 8.6)
        ..lineTo(20, 8.6)
        ..quadraticBezierTo(23.4, 8.8, 24.6, 10.2)
        ..quadraticBezierTo(20.5, 14.4, 13, 14.8)
        ..lineTo(9.6, 14.8)
        ..close(),
      paint,
    );
    // Handle, with a small gap so the two parts read separately.
    canvas.drawRRect(
      RRect.fromLTRBR(-0.6, 8.6, 8.4, 11.9, const Radius.circular(1.5)),
      paint,
    );
  }

  @override
  bool shouldRepaint(_ChefKnifePainter old) => old.color != color;
}
