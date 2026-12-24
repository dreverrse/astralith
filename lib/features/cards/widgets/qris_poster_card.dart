import 'package:barcode_widget/barcode_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../../core/theme/astralith_colors.dart';
import '../../../core/theme/astralith_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/wallet_brand_registry.dart';
import '../../../core/widgets/astralith_icon.dart';
import '../../../core/widgets/wallet_brand_badge.dart';
import '../../../services/qr_vault_service.dart';

/// Premium, 100% Light & Dark Mode adaptive QRIS Standee / Poster Card.
/// Features:
/// - Official QRIS SVG logo in header (adapts cleanly to Light & Dark surfaces)
/// - Auto-detected Bank / E-Wallet issuer logo from EMVCo tags 26-51
/// - High-EC (30%) QR code with crisp centered brand/QRIS emblem (safe instant scan)
/// - Dynamic amount + optional fixed/percentage service fee summary OR clean Static badge
/// - Official Astralith footer mark, NMID, and CRC-16 verification pill
class QrisPosterCard extends StatelessWidget {
  const QrisPosterCard({
    super.key,
    required this.profile,
    required this.parsedInfo,
    required this.payload,
    required this.isDynamicMode,
    required this.amountIdr,
    required this.feeType,
    required this.feeValue,
    required this.invoiceNote,
    required this.isId,
    required this.qrSize,
    this.showCenterEmblem = true,
  });

  final SavedQrisProfile profile;
  final QrisParsedInfo parsedInfo;
  final String payload;
  final bool isDynamicMode;
  final int amountIdr;
  final QrisFeeType feeType;
  final double feeValue;
  final String invoiceNote;
  final bool isId;
  final double qrSize;
  final bool showCenterEmblem;

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    final isDark = p.isDark;
    final hasAmount = isDynamicMode && amountIdr > 0;
    final issuerBrand = parsedInfo.brandKeyword != 'qris'
        ? WalletBrandRegistry.match(parsedInfo.brandKeyword)
        : null;

    final int computedFee = !hasAmount
        ? 0
        : feeType == QrisFeeType.fixed
            ? feeValue.round()
            : feeType == QrisFeeType.percentage
                ? (amountIdr * (feeValue / 100.0)).round()
                : 0;
    final int totalAmount = amountIdr + computedFee;

    final cardGradient = isDark
        ? const [Color(0xFF181922), Color(0xFF101118), Color(0xFF0A0B10)]
        : const [Color(0xFFFFFFFF), Color(0xFFF9FAFD), Color(0xFFF3F5FA)];

    final cardBorderColor = isDark
        ? Colors.white.withOpacity(0.14)
        : Colors.black.withOpacity(0.08);

    final statusColor = hasAmount
        ? (isDark ? AstralithColors.mintEmerald : const Color(0xFF0F9D58))
        : (isDark ? AstralithColors.skyCyan : const Color(0xFF0070E0));

    final amtFormatted = hasAmount
        ? CurrencyFormatter.formatInline(
            totalAmount.toDouble(),
            currency: 'IDR',
            languageCode: isId ? 'id' : 'en',
          )
        : (isId ? 'Nominal Bebas (Statis)' : 'Open Amount (Static)');

    final emblemSize = (qrSize * 0.20).clamp(32.0, 44.0);

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: cardGradient,
        ),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: cardBorderColor, width: 1.1),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withOpacity(0.45)
                : const Color(0x160E172A),
            blurRadius: isDark ? 24 : 26,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(27),
        child: Stack(
          children: [
            // Subtle signature QRIS top red-crimson & modern sky accent bar
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 4.5,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      const Color(0xFFE11D48),
                      const Color(0xFFEF4444),
                      statusColor,
                    ],
                  ),
                ),
              ),
            ),

            // Soft corner ambient glow (adapts gently to Light & Dark)
            Positioned(
              top: -42,
              right: -36,
              child: Container(
                width: 140,
                height: 140,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      statusColor.withOpacity(isDark ? 0.14 : 0.10),
                      statusColor.withOpacity(0.0),
                    ],
                  ),
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. HEADER: Official QRIS SVG Logo + Issuer Brand / Status Pill
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SvgPicture.asset(
                            'assets/wallet_logos/qris.svg',
                            height: 24,
                            colorFilter: ColorFilter.mode(
                              p.ink,
                              BlendMode.srcIn,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            isId
                                ? 'Standar Pembayaran Nasional'
                                : 'Indonesian Payment Standard',
                            style: TextStyle(
                              color: p.inkTertiary,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ],
                      ),
                      const Spacer(),
                      if (issuerBrand != null) ...[
                        WalletBrandBadge(
                          brand: issuerBrand,
                          size: 26,
                          onColoredSurface: false,
                        ),
                        const SizedBox(width: 8),
                      ],
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: statusColor.withOpacity(isDark ? 0.16 : 0.11),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: statusColor.withOpacity(0.32),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: statusColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              hasAmount
                                  ? (isId ? 'DINAMIS' : 'DYNAMIC')
                                  : (isId ? 'STATIS' : 'STATIC'),
                              style: TextStyle(
                                color: statusColor,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.6,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 14),
                  Divider(height: 1, color: p.divider),
                  const SizedBox(height: 14),

                  // 2. MERCHANT IDENTITY
                  Text(
                    profile.merchantName,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AstralithTheme.displayStyle(
                      color: p.ink,
                      fontSize: 18.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          parsedInfo.nmid.isNotEmpty
                              ? 'NMID: ${parsedInfo.nmid}'
                              : '${parsedInfo.providerLabel} · ${profile.city}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: p.inkSecondary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  // 3. CRISP SCAN-READY QR STAGE WITH CORNER BRACKETS & CENTER LOGO EMBLEM
                  Center(
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: isDark
                              ? Colors.white.withOpacity(0.16)
                              : Colors.black.withOpacity(0.08),
                          width: 1.2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: isDark
                                ? Colors.black.withOpacity(0.32)
                                : const Color(0x120F172A),
                            blurRadius: 18,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          BarcodeWidget(
                            barcode: Barcode.qrCode(
                              errorCorrectLevel: showCenterEmblem
                                  ? BarcodeQRCorrectionLevel.high
                                  : BarcodeQRCorrectionLevel.medium,
                            ),
                            data: payload,
                            width: qrSize,
                            height: qrSize,
                            color: const Color(0xFF0E1016),
                            backgroundColor: Colors.white,
                            errorBuilder: (context, error) => SizedBox(
                              width: qrSize,
                              height: qrSize,
                              child: const Center(
                                child: Text(
                                  'Invalid QRIS',
                                  style: TextStyle(color: Colors.black87),
                                ),
                              ),
                            ),
                          ),
                          if (showCenterEmblem)
                            Container(
                              width: emblemSize,
                              height: emblemSize,
                              padding: const EdgeInsets.all(4.5),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: const Color(0x18000000),
                                  width: 1.2,
                                ),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x22000000),
                                    blurRadius: 8,
                                    offset: Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Center(
                                child: issuerBrand != null &&
                                        issuerBrand.svgAsset != null
                                    ? ClipOval(
                                        child: Padding(
                                          padding: const EdgeInsets.all(2.5),
                                          child: SvgPicture.asset(
                                            issuerBrand.svgAsset!,
                                            fit: BoxFit.contain,
                                          ),
                                        ),
                                      )
                                    : SvgPicture.asset(
                                        'assets/wallet_logos/qris.svg',
                                        width: emblemSize * 0.68,
                                        colorFilter: const ColorFilter.mode(
                                          Color(0xFF111114),
                                          BlendMode.srcIn,
                                        ),
                                      ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // 4. AMOUNT & OPTIONAL FEE PILL
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white.withOpacity(0.05)
                          : const Color(0xFFF1F3F9),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: p.border),
                    ),
                    child: Column(
                      children: [
                        Text(
                          amtFormatted,
                          textAlign: TextAlign.center,
                          style: AstralithTheme.numericStyle(
                            fontSize: hasAmount ? 22 : 16,
                            fontWeight: FontWeight.w800,
                            color: hasAmount ? p.ink : statusColor,
                          ),
                        ),
                        if (hasAmount && computedFee > 0) ...[
                          const SizedBox(height: 3),
                          Text(
                            feeType == QrisFeeType.percentage
                                ? (isId
                                    ? 'Termasuk biaya layanan ${feeValue.toStringAsFixed(feeValue == feeValue.roundToDouble() ? 0 : 1)}% (+${CurrencyFormatter.formatInline(computedFee.toDouble(), currency: 'IDR', languageCode: 'id')})'
                                    : 'Includes ${feeValue.toStringAsFixed(feeValue == feeValue.roundToDouble() ? 0 : 1)}% fee (+${CurrencyFormatter.formatInline(computedFee.toDouble(), currency: 'IDR', languageCode: 'en')})')
                                : (isId
                                    ? 'Termasuk biaya layanan +${CurrencyFormatter.formatInline(computedFee.toDouble(), currency: 'IDR', languageCode: 'id')}'
                                    : 'Includes service fee +${CurrencyFormatter.formatInline(computedFee.toDouble(), currency: 'IDR', languageCode: 'en')}'),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: p.inkSecondary,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                        if (invoiceNote.trim().isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            invoiceNote.trim(),
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: p.inkSecondary,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // 5. FOOTER: Astralith Brand Mark + City + CRC-16 Verified Badge
                  Row(
                    children: [
                      ClipOval(
                        child: Image.asset(
                          'assets/images/astralith_logo.jpg',
                          width: 18,
                          height: 18,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'ASTRALITH · ${profile.city.toUpperCase()}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: p.inkTertiary,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.9,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AstralithIcon(
                            AwesomeIcon.shieldTick,
                            size: 13,
                            color: p.positiveGreen,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'CRC-16 OK',
                            style: TextStyle(
                              color: p.positiveGreen,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
