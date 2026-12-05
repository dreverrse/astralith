import 'dart:math';
import 'package:flutter/material.dart';
import '../utils/wallet_brand_registry.dart';

/// Crisp custom-drawn vector brand logo badge for E-Wallets, Crypto Wallets & Digital Banks.
/// Zero external network dependency, sharp at 4x DPI, 120 FPS Repaint-friendly.
class WalletBrandBadge extends StatelessWidget {
  const WalletBrandBadge({
    super.key,
    required this.brand,
    this.size = 34,
    this.onColoredSurface = true,
  });

  final WalletBrand brand;
  final double size;
  final bool onColoredSurface;

  @override
  Widget build(BuildContext context) {
    final bgColor = onColoredSurface
        ? Colors.white.withOpacity(0.20)
        : brand.primary.withOpacity(0.20);
    final fgColor = onColoredSurface ? brand.foreground : brand.primary;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(size * 0.30),
        border: Border.all(
          color: fgColor.withOpacity(0.32),
          width: 0.9,
        ),
      ),
      alignment: Alignment.center,
      child: _buildGlyph(fgColor),
    );
  }

  Widget _buildGlyph(Color color) {
    final iconSize = size * 0.56;
    switch (brand.id) {
      case 'gopay':
        return CustomPaint(
          size: Size.square(iconSize),
          painter: _GoPayPainter(color),
        );
      case 'paypal':
        return CustomPaint(
          size: Size.square(iconSize),
          painter: _PayPalPainter(color),
        );
      case 'shopeepay':
        return CustomPaint(
          size: Size.square(iconSize),
          painter: _ShopeePayPainter(color),
        );
      case 'ovo':
        return CustomPaint(
          size: Size.square(iconSize),
          painter: _OvoPainter(color),
        );
      case 'dana':
        return CustomPaint(
          size: Size.square(iconSize),
          painter: _DanaPainter(color),
        );
      case 'ethereum':
        return CustomPaint(
          size: Size.square(iconSize),
          painter: _EthereumPainter(color),
        );
      case 'solana':
        return CustomPaint(
          size: Size.square(iconSize),
          painter: _SolanaPainter(color),
        );
      case 'binance':
        return CustomPaint(
          size: Size.square(iconSize),
          painter: _BinancePainter(color),
        );
      case 'metamask':
        return CustomPaint(
          size: Size.square(iconSize),
          painter: _MetaMaskPainter(color),
        );
      case 'trustwallet':
        return CustomPaint(
          size: Size.square(iconSize),
          painter: _ShieldPainter(color),
        );
      case 'phantom':
        return CustomPaint(
          size: Size.square(iconSize),
          painter: _PhantomPainter(color),
        );
      case 'tonkeeper':
        return CustomPaint(
          size: Size.square(iconSize),
          painter: _TonPainter(color),
        );
      case 'okx':
        return CustomPaint(
          size: Size.square(iconSize),
          painter: _OkxPainter(color),
        );
      case 'bitcoin':
      case 'usdt':
      case 'usdc':
      case 'cashapp':
        return Text(
          brand.monogram,
          style: TextStyle(
            color: color,
            fontSize: size * 0.48,
            fontWeight: FontWeight.w900,
            height: 1.0,
          ),
        );
      default:
        final len = brand.monogram.length;
        return Text(
          brand.monogram,
          maxLines: 1,
          style: TextStyle(
            color: color,
            fontSize: len >= 3 ? size * 0.27 : (len == 2 ? size * 0.34 : size * 0.44),
            fontWeight: FontWeight.w900,
            letterSpacing: -0.4,
            height: 1.0,
          ),
        );
    }
  }
}

class _GoPayPainter extends CustomPainter {
  const _GoPayPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width * 0.44;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.16
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(Rect.fromCircle(center: c, radius: r), 0.35, 5.1, false, stroke);
    canvas.drawCircle(c, size.width * 0.15, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _GoPayPainter old) => old.color != color;
}

class _PayPalPainter extends CustomPainter {
  const _PayPalPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final back = Paint()
      ..color = color.withOpacity(0.55)
      ..style = PaintingStyle.fill;
    final front = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    // Back P
    final p2 = Path()
      ..moveTo(size.width * 0.36, size.height * 0.24)
      ..lineTo(size.width * 0.72, size.height * 0.24)
      ..quadraticBezierTo(size.width * 0.94, size.height * 0.24, size.width * 0.88, size.height * 0.48)
      ..quadraticBezierTo(size.width * 0.82, size.height * 0.68, size.width * 0.56, size.height * 0.68)
      ..lineTo(size.width * 0.46, size.height * 0.68)
      ..lineTo(size.width * 0.40, size.height * 0.92)
      ..lineTo(size.width * 0.24, size.height * 0.92)
      ..close();
    canvas.drawPath(p2, back);

    // Front P
    final p1 = Path()
      ..moveTo(size.width * 0.20, size.height * 0.08)
      ..lineTo(size.width * 0.58, size.height * 0.08)
      ..quadraticBezierTo(size.width * 0.82, size.height * 0.08, size.width * 0.76, size.height * 0.34)
      ..quadraticBezierTo(size.width * 0.70, size.height * 0.54, size.width * 0.44, size.height * 0.54)
      ..lineTo(size.width * 0.32, size.height * 0.54)
      ..lineTo(size.width * 0.26, size.height * 0.80)
      ..lineTo(size.width * 0.10, size.height * 0.80)
      ..close();
    canvas.drawPath(p1, front);
  }

  @override
  bool shouldRepaint(covariant _PayPalPainter old) => old.color != color;
}

class _ShopeePayPainter extends CustomPainter {
  const _ShopeePayPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.12
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Bag handle arch
    canvas.drawArc(
      Rect.fromLTWH(size.width * 0.30, size.height * 0.08, size.width * 0.40, size.height * 0.34),
      pi,
      pi,
      false,
      p,
    );
    // Bag body
    final body = RRect.fromRectAndRadius(
      Rect.fromLTWH(size.width * 0.14, size.height * 0.30, size.width * 0.72, size.height * 0.62),
      Radius.circular(size.width * 0.14),
    );
    canvas.drawRRect(body, p);
  }

  @override
  bool shouldRepaint(covariant _ShopeePayPainter old) => old.color != color;
}

class _OvoPainter extends CustomPainter {
  const _OvoPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    canvas.drawCircle(
      c,
      size.width * 0.38,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * 0.18,
    );
  }

  @override
  bool shouldRepaint(covariant _OvoPainter old) => old.color != color;
}

class _DanaPainter extends CustomPainter {
  const _DanaPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.14
      ..strokeCap = StrokeCap.round;

    for (final yOff in [0.34, 0.64]) {
      final path = Path()
        ..moveTo(size.width * 0.10, size.height * yOff)
        ..quadraticBezierTo(
          size.width * 0.35,
          size.height * (yOff - 0.14),
          size.width * 0.50,
          size.height * yOff,
        )
        ..quadraticBezierTo(
          size.width * 0.65,
          size.height * (yOff + 0.14),
          size.width * 0.90,
          size.height * yOff,
        );
      canvas.drawPath(path, p);
    }
  }

  @override
  bool shouldRepaint(covariant _DanaPainter old) => old.color != color;
}

class _EthereumPainter extends CustomPainter {
  const _EthereumPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final top = Path()
      ..moveTo(cx, size.height * 0.04)
      ..lineTo(size.width * 0.84, size.height * 0.50)
      ..lineTo(cx, size.height * 0.66)
      ..lineTo(size.width * 0.16, size.height * 0.50)
      ..close();
    canvas.drawPath(top, Paint()..color = color);

    final bottom = Path()
      ..moveTo(size.width * 0.18, size.height * 0.58)
      ..lineTo(cx, size.height * 0.74)
      ..lineTo(size.width * 0.82, size.height * 0.58)
      ..lineTo(cx, size.height * 0.96)
      ..close();
    canvas.drawPath(bottom, Paint()..color = color.withOpacity(0.76));
  }

  @override
  bool shouldRepaint(covariant _EthereumPainter old) => old.color != color;
}

class _SolanaPainter extends CustomPainter {
  const _SolanaPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final h = size.height * 0.17;

    void drawBar(double y, bool slantRight) {
      final path = Path();
      if (slantRight) {
        path
          ..moveTo(size.width * 0.22, y)
          ..lineTo(size.width * 0.92, y)
          ..lineTo(size.width * 0.78, y + h)
          ..lineTo(size.width * 0.08, y + h)
          ..close();
      } else {
        path
          ..moveTo(size.width * 0.08, y)
          ..lineTo(size.width * 0.78, y)
          ..lineTo(size.width * 0.92, y + h)
          ..lineTo(size.width * 0.22, y + h)
          ..close();
      }
      canvas.drawPath(path, paint);
    }

    drawBar(size.height * 0.16, true);
    drawBar(size.height * 0.42, false);
    drawBar(size.height * 0.68, true);
  }

  @override
  bool shouldRepaint(covariant _SolanaPainter old) => old.color != color;
}

class _BinancePainter extends CustomPainter {
  const _BinancePainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final p = Paint()..color = color;

    void diamond(double x, double y, double r) {
      final path = Path()
        ..moveTo(x, y - r)
        ..lineTo(x + r, y)
        ..lineTo(x, y + r)
        ..lineTo(x - r, y)
        ..close();
      canvas.drawPath(path, p);
    }

    diamond(cx, cy, size.width * 0.15);
    diamond(cx, size.height * 0.18, size.width * 0.14);
    diamond(cx, size.height * 0.82, size.width * 0.14);
    diamond(size.width * 0.18, cy, size.width * 0.14);
    diamond(size.width * 0.82, cy, size.width * 0.14);
  }

  @override
  bool shouldRepaint(covariant _BinancePainter old) => old.color != color;
}

class _MetaMaskPainter extends CustomPainter {
  const _MetaMaskPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // Stylized geometric fox head
    final head = Path()
      ..moveTo(size.width * 0.14, size.height * 0.12)
      ..lineTo(size.width * 0.42, size.height * 0.34)
      ..lineTo(size.width * 0.58, size.height * 0.34)
      ..lineTo(size.width * 0.86, size.height * 0.12)
      ..lineTo(size.width * 0.90, size.height * 0.58)
      ..lineTo(size.width * 0.50, size.height * 0.90)
      ..lineTo(size.width * 0.10, size.height * 0.58)
      ..close();
    canvas.drawPath(head, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _MetaMaskPainter old) => old.color != color;
}

class _ShieldPainter extends CustomPainter {
  const _ShieldPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width * 0.50, size.height * 0.08)
      ..lineTo(size.width * 0.86, size.height * 0.24)
      ..quadraticBezierTo(size.width * 0.84, size.height * 0.72, size.width * 0.50, size.height * 0.92)
      ..quadraticBezierTo(size.width * 0.16, size.height * 0.72, size.width * 0.14, size.height * 0.24)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * 0.14
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _ShieldPainter old) => old.color != color;
}

class _PhantomPainter extends CustomPainter {
  const _PhantomPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final body = Path()
      ..moveTo(size.width * 0.18, size.height * 0.82)
      ..lineTo(size.width * 0.18, size.height * 0.48)
      ..quadraticBezierTo(size.width * 0.18, size.height * 0.12, size.width * 0.50, size.height * 0.12)
      ..quadraticBezierTo(size.width * 0.82, size.height * 0.12, size.width * 0.82, size.height * 0.48)
      ..lineTo(size.width * 0.82, size.height * 0.82)
      ..quadraticBezierTo(size.width * 0.66, size.height * 0.70, size.width * 0.50, size.height * 0.84)
      ..quadraticBezierTo(size.width * 0.34, size.height * 0.70, size.width * 0.18, size.height * 0.82)
      ..close();
    canvas.drawPath(body, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _PhantomPainter old) => old.color != color;
}

class _TonPainter extends CustomPainter {
  const _TonPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width * 0.16, size.height * 0.22)
      ..lineTo(size.width * 0.84, size.height * 0.22)
      ..lineTo(size.width * 0.50, size.height * 0.88)
      ..close();
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.13
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, p);
    canvas.drawLine(
      Offset(size.width * 0.50, size.height * 0.22),
      Offset(size.width * 0.50, size.height * 0.86),
      p,
    );
  }

  @override
  bool shouldRepaint(covariant _TonPainter old) => old.color != color;
}

class _OkxPainter extends CustomPainter {
  const _OkxPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = color;
    final sq = size.width * 0.26;
    final r = Radius.circular(size.width * 0.05);
    final pts = [
      Offset(size.width * 0.10, size.height * 0.10),
      Offset(size.width * 0.64, size.height * 0.10),
      Offset(size.width * 0.37, size.height * 0.37),
      Offset(size.width * 0.10, size.height * 0.64),
      Offset(size.width * 0.64, size.height * 0.64),
    ];
    for (final pt in pts) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(pt.dx, pt.dy, sq, sq), r),
        p,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _OkxPainter old) => old.color != color;
}
