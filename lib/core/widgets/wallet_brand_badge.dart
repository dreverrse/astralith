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
    this.bareOnCard = false,
    this.tintColor,
    this.surfaceColor,
  });

  final WalletBrand brand;
  final double size;
  final bool onColoredSurface;

  /// When true, stamps the logo DIRECTLY onto the physical card surface
  /// with ZERO background plate/box — matching real-world debit/credit cards.
  final bool bareOnCard;

  /// Optional foreground tint color used when [bareOnCard] is true.
  final Color? tintColor;

  /// Underlying card/chip surface color used for transparent inner cutouts
  /// on multi-layer SVGs (e.g. GoPay wallet icon, DANA ribbon, ShopeePay S).
  final Color? surfaceColor;

  @override
  Widget build(BuildContext context) {
    final svgPath = brand.svgAsset;

    if (bareOnCard) {
      return _buildBareCardLogo(svgPath);
    }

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

  /// SVGs whose outer shape is a filled box/circle around a white inner glyph
  /// (removing the outer box makes the pure logo sit directly on the card).
  static const _stripBoxBrands = {'seabank', 'flip', 'doku', 'krom', 'neobank'};

  /// SVGs that have white cutout details inside colored icons + wordmark text
  /// (mapping white -> card surfaceColor preserves crisp inner details with ZERO blobs).
  static const _layeredCutoutBrands = {'gopay', 'dana', 'shopeepay', 'cimb'};

  /// Square/emblem-only SVGs that don't include a readable horizontal wordmark,
  /// so cards and chips should show the brand label right next to the bare icon.
  static const _iconOnlySvgBrands = {'ovo', 'isaku', 'krom', 'neobank', 'cimb'};

  static bool isIconOnlySvg(String brandId) =>
      _iconOnlySvgBrands.contains(brandId);

  /// Renders the brand logo directly onto the card surface without any box/background.
  Widget _buildBareCardLogo(String? svgPath) {
    final fg = tintColor ?? brand.foreground;
    final cutout = (surfaceColor ?? brand.primary).withOpacity(1.0);

    // 1. Transparent vector wordmarks & icons (BCA, Mandiri, BRI, BNI, GoPay, DANA,
    // OVO, ShopeePay, Jago, SeaBank, Blu, Jenius, Wise, etc.) stamped cleanly on card!
    if (svgPath != null && !brand.isCardPlateSvg) {
      final logoHeight = size.clamp(16.0, 34.0);
      final logoMaxWidth = (logoHeight * 3.4).clamp(58.0, 118.0);

      if (_stripBoxBrands.contains(brand.id) ||
          _layeredCutoutBrands.contains(brand.id)) {
        return ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: logoMaxWidth,
            maxHeight: logoHeight,
          ),
          child: SvgPicture.asset(
            svgPath,
            height: logoHeight,
            fit: BoxFit.contain,
            alignment: Alignment.centerLeft,
            colorMapper: _BareCardLogoColorMapper(
              brandId: brand.id,
              foreground: fg,
              cutoutColor: cutout,
              stripOuterBox: _stripBoxBrands.contains(brand.id),
            ),
          ),
        );
      }

      return ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: logoMaxWidth,
          maxHeight: logoHeight,
        ),
        child: SvgPicture.asset(
          svgPath,
          height: logoHeight,
          fit: BoxFit.contain,
          alignment: Alignment.centerLeft,
          colorFilter: ColorFilter.mode(fg, BlendMode.srcIn),
        ),
      );
    }

    // 2. Global card networks & payment plates (datatrans SVGs have baked white rects,
    // so render authentic transparent marks directly on the physical card!)
    if (brand.id == 'mastercard') {
      final circleD = (size * 0.88).clamp(16.0, 32.0);
      return SizedBox(
        width: circleD * 1.62,
        height: circleD,
        child: Stack(
          children: [
            Positioned(
              left: 0,
              child: Container(
                width: circleD,
                height: circleD,
                decoration: const BoxDecoration(
                  color: Color(0xFFEB001B),
                  shape: BoxShape.circle,
                ),
              ),
            ),
            Positioned(
              left: circleD * 0.58,
              child: Container(
                width: circleD,
                height: circleD,
                decoration: BoxDecoration(
                  color: const Color(0xFFF79E1B).withOpacity(0.92),
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (brand.id == 'visa') {
      return Text(
        'VISA',
        style: TextStyle(
          color: fg,
          fontSize: (size * 0.78).clamp(16.0, 26.0),
          fontWeight: FontWeight.w900,
          fontStyle: FontStyle.italic,
          letterSpacing: 1.2,
          height: 1.0,
        ),
      );
    }

    if (brand.isCardPlateSvg) {
      return Text(
        brand.displayName.toUpperCase(),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: fg,
          fontSize: (size * 0.62).clamp(13.0, 20.0),
          fontWeight: FontWeight.w900,
          letterSpacing: 0.8,
          height: 1.0,
        ),
      );
    }

    // 3. Cash & Crypto transparent marks directly on the card
    if (brand.category == WalletBrandCategory.cash) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AstralithIcon(
            AwesomeIcon.money,
            size: (size * 0.82).clamp(16.0, 26.0),
            color: fg,
          ),
          const SizedBox(width: 6),
          Text(
            brand.monogram,
            style: TextStyle(
              color: fg,
              fontSize: (size * 0.58).clamp(12.0, 18.0),
              fontWeight: FontWeight.w900,
              letterSpacing: 1.1,
            ),
          ),
        ],
      );
    }

    return SizedBox(
      height: size,
      child: Center(
        widthFactor: 1.0,
        child: _buildCryptoGlyph(fg),
      ),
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

class _BareCardLogoColorMapper extends ColorMapper {
  const _BareCardLogoColorMapper({
    required this.brandId,
    required this.foreground,
    required this.cutoutColor,
    required this.stripOuterBox,
  });

  final String brandId;
  final Color foreground;
  final Color cutoutColor;
  final bool stripOuterBox;

  static bool _isNearWhite(Color c) {
    return c.alpha > 200 && c.red >= 245 && c.green >= 245 && c.blue >= 245;
  }

  static bool _isNearBlack(Color c) {
    return c.alpha > 200 && c.red <= 25 && c.green <= 25 && c.blue <= 25;
  }

  @override
  Color substitute(
    String? id,
    String elementName,
    String attributeName,
    Color color,
  ) {
    if (color.alpha == 0) return color;

    if (stripOuterBox) {
      // SVGs like SeaBank, Flip, DOKU, Krom, Neobank have a colored outer box
      // behind a white inner logo: erase the box and stamp the inner logo in `foreground`!
      if (_isNearWhite(color)) return foreground;
      if (brandId == 'neobank' && _isNearBlack(color)) return cutoutColor;
      return Colors.transparent;
    }

    // Layered cutout SVGs (GoPay, DANA, ShopeePay, CIMB):
    // Keep inner white cutouts punched cleanly in `cutoutColor`, stamp everything else in `foreground`!
    if (_isNearWhite(color)) return cutoutColor;
    return foreground;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is _BareCardLogoColorMapper &&
        other.brandId == brandId &&
        other.foreground == foreground &&
        other.cutoutColor == cutoutColor &&
        other.stripOuterBox == stripOuterBox;
  }

  @override
  int get hashCode =>
      Object.hash(brandId, foreground, cutoutColor, stripOuterBox);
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
