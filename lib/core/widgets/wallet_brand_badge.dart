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
      child: _buildFallbackMonogram(fgColor),
    );
  }

  /// SVGs whose outer shape is a filled box/circle around a white inner glyph
  /// (removing the outer box makes the pure logo sit directly on the card).
  static const _stripBoxBrands = {'flip', 'doku', 'krom', 'neobank'};

  /// SVGs that have white cutout details inside colored icons + wordmark text
  /// (mapping white -> card surfaceColor preserves crisp inner details with ZERO blobs).
  static const _layeredCutoutBrands = {
    'gopay',
    'dana',
    'shopeepay',
    'cimb',
    'dbs',
    'hsbc',
  };

  /// Multi-color vector marks rendered in their full authentic brand colors on cards.
  static const _fullColorBareBrands = {'metamask'};

  /// Square/emblem-only SVGs that don't include a readable horizontal wordmark,
  /// so cards and chips should show the brand label right next to the bare icon.
  static const _iconOnlySvgBrands = {
    'isaku',
    'krom',
    'neobank',
    'cimb',
    'ocbc',
    'linebank',
    'revolut',
    'cashapp',
    'venmo',
    'payoneer',
    'bitcoin',
    'ethereum',
    'solana',
    'usdt',
    'usdc',
    'metamask',
    'phantom',
    'trustwallet',
    'binance',
    'coinbase',
    'tonkeeper',
    'okx',
    'bybit',
    'ledger',
    'pintu',
    'indodax',
    'tokocrypto',
  };

  static bool isIconOnlySvg(String brandId) =>
      _iconOnlySvgBrands.contains(brandId);

  /// Renders the brand logo directly onto the card surface without any box/background.
  Widget _buildBareCardLogo(String? svgPath) {
    final fg = tintColor ?? brand.foreground;
    final cutout = (surfaceColor ?? brand.primary).withOpacity(1.0);
    final logoHeight = size.clamp(16.0, 34.0);
    final logoMaxWidth = (logoHeight * 3.5).clamp(58.0, 122.0);

    // 1. Official Mastercard overlapping red/amber circles directly on physical cards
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

    // 2. Global card networks & payment plates with dedicated bare transparent official SVGs
    final barePath = brand.bareSvgAsset;
    if (barePath != null) {
      return ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: logoMaxWidth,
          maxHeight: logoHeight,
        ),
        child: SvgPicture.asset(
          barePath,
          height: logoHeight,
          fit: BoxFit.contain,
          alignment: Alignment.centerLeft,
          colorFilter: ColorFilter.mode(fg, BlendMode.srcIn),
        ),
      );
    }

    // 3. Transparent vector wordmarks & official icons (BCA, BRI, Mandiri, BNI, BTN,
    // GoPay, DANA, OVO, ShopeePay, Jago, SeaBank, Superbank, Bitcoin, Ethereum, MetaMask, etc.)
    if (svgPath != null && !brand.isCardPlateSvg) {
      if (_fullColorBareBrands.contains(brand.id)) {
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
          ),
        );
      }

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

    // 4. Card-plate fallback (e.g. UnionPay full color rounded pill)
    if (svgPath != null && brand.isCardPlateSvg) {
      final plateW = (logoHeight * 1.54).clamp(30.0, 56.0);
      return ClipRRect(
        borderRadius: BorderRadius.circular(logoHeight * 0.22),
        child: SvgPicture.asset(
          svgPath,
          width: plateW,
          height: logoHeight,
          fit: BoxFit.cover,
        ),
      );
    }

    // 5. Cash transparent mark directly on the card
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
        child: _buildFallbackMonogram(fg),
      ),
    );
  }

  Widget _buildFallbackMonogram(Color color) {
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
      if (_isNearWhite(color)) return foreground;
      if (brandId == 'neobank' && _isNearBlack(color)) return cutoutColor;
      return Colors.transparent;
    }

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
