import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../utils/wallet_brand_registry.dart';
import 'astralith_icon.dart';

/// Official Payment & Indonesian Financial SVG Logo Badge powered by:
/// - https://github.com/datatrans/payment-logos (Global wallets & card networks)
/// - https://github.com/hafidznoor/idn-finlogos (Indonesian E-Wallets & Banks)
/// - Crisp vector emblems for Crypto Wallets (Bitcoin, Ethereum, Solana, MetaMask, etc.)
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
    final svgPath = brand.svgAsset;

    // 1. Official SVG logo from datatrans/payment-logos or hafidznoor/idn-finlogos
    if (svgPath != null) {
      // 3:2 sleek pill/card plate so horizontal wordmarks (GoPay, DANA, ShopeePay, BCA,
      // Mandiri, PayPal, Visa, Mastercard) stay razor-sharp & readable on any card color!
      final plateWidth = (size * 1.54).clamp(36.0, 66.0);
      final plateHeight = size;

      if (brand.isCardPlateSvg) {
        // datatrans/payment-logos SVGs are 120x80 (3:2) with their own crisp card border
        return Container(
          width: plateWidth,
          height: plateHeight,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(size * 0.24),
            boxShadow: const [
              BoxShadow(
                color: Color(0x24000000),
                blurRadius: 6,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(size * 0.24),
            child: SvgPicture.asset(
              svgPath,
              width: plateWidth,
              height: plateHeight,
              fit: BoxFit.cover,
            ),
          ),
        );
      }

      // Indonesian full-color vector wordmarks (hafidznoor/idn-finlogos) mounted on
      // a clean white porcelain plate so colors contrast cleanly on every card gradient.
      return Container(
        width: plateWidth,
        height: plateHeight,
        padding: EdgeInsets.symmetric(
          horizontal: size * 0.19,
          vertical: size * 0.16,
        ),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(size * 0.26),
          border: Border.all(
            color: Colors.black.withOpacity(0.08),
            width: 0.7,
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x22000000),
              blurRadius: 6,
              offset: Offset(0, 2),
            ),
          ],
        ),
        alignment: Alignment.center,
        child: SvgPicture.asset(
          svgPath,
          fit: BoxFit.contain,
        ),
      );
    }

    // 2. Crisp custom vector emblems for Cash, Crypto Wallets & additional E-Wallets
    final bgColor = onColoredSurface
        ? Colors.white.withOpacity(0.20)
        : brand.primary.withOpacity(0.18);
    final fgColor = onColoredSurface ? brand.foreground : brand.primary;

    if (brand.category == WalletBrandCategory.cash) {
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
        child: AstralithIcon(
          AwesomeIcon.money,
          size: size * 0.56,
          color: fgColor,
        ),
      );
    }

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
      child: _buildCryptoGlyph(fgColor),
    );
  }

  Widget _buildCryptoGlyph(Color color) {
    final iconSize = size * 0.56;
    switch (brand.id) {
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
            fontSize: len >= 3
                ? size * 0.27
                : (len == 2 ? size * 0.34 : size * 0.44),
            fontWeight: FontWeight.w900,
            letterSpacing: -0.4,
            height: 1.0,
          ),
        );
    }
  }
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
      ..quadraticBezierTo(
        size.width * 0.84,
        size.height * 0.72,
        size.width * 0.50,
        size.height * 0.92,
      )
      ..quadraticBezierTo(
        size.width * 0.16,
        size.height * 0.72,
        size.width * 0.14,
        size.height * 0.24,
      )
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
      ..quadraticBezierTo(
        size.width * 0.18,
        size.height * 0.12,
        size.width * 0.50,
        size.height * 0.12,
      )
      ..quadraticBezierTo(
        size.width * 0.82,
        size.height * 0.12,
        size.width * 0.82,
        size.height * 0.48,
      )
      ..lineTo(size.width * 0.82, size.height * 0.82)
      ..quadraticBezierTo(
        size.width * 0.66,
        size.height * 0.70,
        size.width * 0.50,
        size.height * 0.84,
      )
      ..quadraticBezierTo(
        size.width * 0.34,
        size.height * 0.70,
        size.width * 0.18,
        size.height * 0.82,
      )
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
