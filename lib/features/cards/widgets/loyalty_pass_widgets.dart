import 'dart:math' as math;
import 'package:barcode_widget/barcode_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/theme/astralith_colors.dart';
import '../../../core/theme/astralith_theme.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/astralith_icon.dart';
import '../../../core/widgets/open_ui_motion.dart';
import '../../../services/qr_vault_service.dart';

/// Resolves rich multi-stop pass gradients & high-contrast foreground ink
/// from a loyalty card's accent color.
({List<Color> gradient, Color fg, Color fgMuted}) _resolvePassPalette(
  Color accent,
) {
  final hsl = HSLColor.fromColor(accent);
  final darker = hsl
      .withLightness((hsl.lightness - 0.16).clamp(0.10, 0.55))
      .withSaturation((hsl.saturation + 0.06).clamp(0.20, 1.0))
      .toColor();
  final deeper = hsl
      .withLightness((hsl.lightness - 0.26).clamp(0.06, 0.42))
      .toColor();
  final brighter = hsl
      .withLightness((hsl.lightness + 0.08).clamp(0.24, 0.72))
      .toColor();

  final lum = accent.computeLuminance();
  final fg = lum > 0.62 ? const Color(0xFF111318) : Colors.white;
  final fgMuted = fg.withOpacity(0.74);
  return (gradient: [brighter, darker, deeper], fg: fg, fgMuted: fgMuted);
}

String _formatDisplayCode(String code) {
  final clean = code.trim();
  if (clean.length <= 6 || clean.contains(' ') || clean.contains('-')) {
    return clean;
  }
  final buf = StringBuffer();
  for (int i = 0; i < clean.length; i++) {
    if (i > 0 && i % 4 == 0) buf.write(' ');
    buf.write(clean[i]);
  }
  return buf.toString();
}

String _initialsFor(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .toList();
  if (parts.isEmpty) return 'M';
  if (parts.length == 1) {
    return parts.first
        .substring(0, math.min(2, parts.first.length))
        .toUpperCase();
  }
  return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
}

AwesomeIcon _iconForLoyaltyName(String name) {
  final l = name.toLowerCase();
  if (l.contains('starbucks') ||
      l.contains('fore') ||
      l.contains('kopi') ||
      l.contains('coffee') ||
      l.contains('janji')) {
    return AwesomeIcon.coffee;
  }
  if (l.contains('shell') ||
      l.contains('pertamina') ||
      l.contains('bp') ||
      l.contains('vivo')) {
    return AwesomeIcon.car;
  }
  if (l.contains('alfa') ||
      l.contains('indomaret') ||
      l.contains('map') ||
      l.contains('super') ||
      l.contains('hypermart') ||
      l.contains('ikea')) {
    return AwesomeIcon.bag;
  }
  if (l.contains('garuda') ||
      l.contains('air') ||
      l.contains('flight') ||
      l.contains('travel')) {
    return AwesomeIcon.airplane;
  }
  return AwesomeIcon.cards;
}

/// Subtle organic geometric arc & micro-shimmer backdrop for digital loyalty passes.
class _LoyaltyPassPatternPainter extends CustomPainter {
  const _LoyaltyPassPatternPainter({
    required this.ink,
    required this.seed,
  });

  final Color ink;
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    final ringPaint = Paint()
      ..color = ink.withOpacity(0.08)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    final offset = (seed.abs() % 28).toDouble();
    final center = Offset(size.width * 0.90, size.height * 0.14 + offset * 0.4);
    for (int i = 1; i <= 4; i++) {
      canvas.drawCircle(center, 26.0 * i, ringPaint);
    }

    // Subtle specular sheen band across top-left
    final sheen = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withOpacity(0.16),
          Colors.white.withOpacity(0.0),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width * 0.65, size.height * 0.55));
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width * 0.58, 0)
      ..quadraticBezierTo(
        size.width * 0.28,
        size.height * 0.46,
        0,
        size.height * 0.58,
      )
      ..close();
    canvas.drawPath(path, sheen);
  }

  @override
  bool shouldRepaint(covariant _LoyaltyPassPatternPainter oldDelegate) =>
      oldDelegate.ink != ink || oldDelegate.seed != seed;
}

/// Apple Wallet-inspired digital loyalty pass card shown inside the Loyalty Vault tab.
class LoyaltyPassCard extends StatefulWidget {
  const LoyaltyPassCard({
    super.key,
    required this.card,
    required this.isId,
    required this.onTap,
    this.compactPreview = false,
  });

  final VaultLoyaltyCard card;
  final bool isId;
  final VoidCallback? onTap;
  final bool compactPreview;

  @override
  State<LoyaltyPassCard> createState() => _LoyaltyPassCardState();
}

class _LoyaltyPassCardState extends State<LoyaltyPassCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    final accent = Color(widget.card.accentColorValue);
    final pal = _resolvePassPalette(accent);
    final formatLabel = switch (widget.card.format) {
      'qr' => 'QR PASS',
      'ean13' => 'EAN-13',
      _ => 'CODE 128',
    };

    return GestureDetector(
      onTapDown: widget.onTap == null ? null : (_) => setState(() => _pressed = true),
      onTapUp: widget.onTap == null ? null : (_) => setState(() => _pressed = false),
      onTapCancel: widget.onTap == null ? null : () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? 0.975 : 1.0,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutCubic,
        child: Container(
          height: widget.compactPreview ? 142 : 168,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: pal.gradient,
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: p.isDark
                  ? Colors.white.withOpacity(0.18)
                  : Colors.black.withOpacity(0.08),
              width: 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: accent.withOpacity(p.isDark ? 0.24 : 0.22),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(23),
            child: CustomPaint(
              painter: _LoyaltyPassPatternPainter(
                ink: pal.fg,
                seed: widget.card.id.hashCode ^ widget.card.name.hashCode,
              ),
              child: Padding(
                padding: EdgeInsets.all(widget.compactPreview ? 15 : 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Top Row: Brand Emblem + Name + Tier + Format Pill
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Container(
                          width: widget.compactPreview ? 36 : 42,
                          height: widget.compactPreview ? 36 : 42,
                          decoration: BoxDecoration(
                            color: pal.fg.withOpacity(0.16),
                            borderRadius: BorderRadius.circular(13),
                            border: Border.all(
                              color: pal.fg.withOpacity(0.24),
                            ),
                          ),
                          alignment: Alignment.center,
                          child: AstralithIcon(
                            _iconForLoyaltyName(widget.card.name),
                            size: widget.compactPreview ? 18 : 20,
                            color: pal.fg,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.card.name.isEmpty
                                    ? (widget.isId
                                        ? 'Kartu Member'
                                        : 'Member Pass')
                                    : widget.card.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AstralithTheme.displayStyle(
                                  color: pal.fg,
                                  fontSize: widget.compactPreview ? 15.5 : 17,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.3,
                                ),
                              ),
                              if (widget.card.note.trim().isNotEmpty)
                                Text(
                                  widget.card.note.trim(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: pal.fgMuted,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                )
                              else
                                Text(
                                  widget.isId ? 'Kartu Member' : 'Member Pass',
                                  style: TextStyle(
                                    color: pal.fgMuted,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4.5,
                          ),
                          decoration: BoxDecoration(
                            color: pal.fg.withOpacity(0.16),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: pal.fg.withOpacity(0.22),
                            ),
                          ),
                          child: Text(
                            formatLabel,
                            style: TextStyle(
                              color: pal.fg,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const Spacer(),

                    // Bottom Row: Member Code + Tap to Scan Mini Barcode Pill
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.isId ? 'NOMOR MEMBER' : 'MEMBER ID',
                                style: TextStyle(
                                  color: pal.fgMuted,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.0,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                widget.card.memberCode.isEmpty
                                    ? '•••• •••• ••••'
                                    : _formatDisplayCode(
                                        widget.card.memberCode,
                                      ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AstralithTheme.numericStyle(
                                  fontSize: widget.compactPreview ? 14 : 16,
                                  fontWeight: FontWeight.w800,
                                  color: pal.fg,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (!widget.compactPreview) ...[
                          const SizedBox(width: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.94),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                AstralithIcon(
                                  AwesomeIcon.qrCode,
                                  size: 13,
                                  color: const Color(0xFF111318),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  widget.isId ? 'Scan' : 'Scan',
                                  style: const TextStyle(
                                    color: Color(0xFF111318),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Ticket-notched perforated divider between the branded pass header and white scanner stage.
class _TicketDivider extends StatelessWidget {
  const _TicketDivider({
    required this.notchColor,
    required this.dashColor,
  });

  final Color notchColor;
  final Color dashColor;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 24,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: LayoutBuilder(
              builder: (_, c) {
                final count = (c.maxWidth / 10).floor().clamp(8, 40);
                return Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: List.generate(
                    count,
                    (_) => Container(
                      width: 5,
                      height: 1.5,
                      decoration: BoxDecoration(
                        color: dashColor,
                        borderRadius: BorderRadius.circular(1),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          Positioned(
            left: -12,
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: notchColor,
                shape: BoxShape.circle,
              ),
            ),
          ),
          Positioned(
            right: -12,
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: notchColor,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Interactive Apple Wallet-style ticket pass modal for scanning loyalty cards at checkout.
class LoyaltyPassTicketSheet extends StatelessWidget {
  const LoyaltyPassTicketSheet({
    super.key,
    required this.card,
    required this.isId,
    required this.barcode,
    required this.onEdit,
    required this.onDelete,
  });

  final VaultLoyaltyCard card;
  final bool isId;
  final Barcode barcode;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    final accent = Color(card.accentColorValue);
    final pal = _resolvePassPalette(accent);

    return Container(
      decoration: BoxDecoration(
        color: p.bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        border: Border(top: BorderSide(color: p.borderStrong)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: p.borderStrong,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Authentic Ticket Pass Card with Instagram (1155571812) / Threads (1681754380) 3D flip
              OpenUiFlipCard3D(
                front: Container(
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(color: p.borderStrong),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(p.isDark ? 0.42 : 0.10),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(25),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Branded Top Section
                      Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: pal.gradient,
                          ),
                        ),
                        child: CustomPaint(
                          painter: _LoyaltyPassPatternPainter(
                            ink: pal.fg,
                            seed: card.id.hashCode,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
                            child: Row(
                              children: [
                                Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: pal.fg.withOpacity(0.18),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: pal.fg.withOpacity(0.28),
                                    ),
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    _initialsFor(card.name),
                                    style: AstralithTheme.displayStyle(
                                      color: pal.fg,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        card.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AstralithTheme.displayStyle(
                                          color: pal.fg,
                                          fontSize: 18.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      if (card.note.trim().isNotEmpty)
                                        Text(
                                          card.note.trim(),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: pal.fgMuted,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                Material(
                                  color: pal.fg.withOpacity(0.16),
                                  shape: const CircleBorder(),
                                  child: InkWell(
                                    customBorder: const CircleBorder(),
                                    onTap: onEdit,
                                    child: SizedBox(
                                      width: 36,
                                      height: 36,
                                      child: Center(
                                        child: AstralithIcon(
                                          AwesomeIcon.edit,
                                          size: 16,
                                          color: pal.fg,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                      // Ticket Perforation Divider
                      Container(
                        color: p.surface,
                        child: _TicketDivider(
                          notchColor: p.bg,
                          dashColor: p.borderStrong,
                        ),
                      ),

                      // White High-Contrast Checkout Scanner Stage
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 6, 18, 20),
                        child: Column(
                          children: [
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 20,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: Colors.black.withOpacity(0.08),
                                ),
                              ),
                              child: Column(
                                children: [
                                  BarcodeWidget(
                                    barcode: barcode,
                                    data: card.memberCode,
                                    width: card.format == 'qr'
                                        ? 196
                                        : double.infinity,
                                    height: card.format == 'qr' ? 196 : 92,
                                    drawText: false,
                                    color: const Color(0xFF0E1016),
                                    backgroundColor: Colors.white,
                                    errorBuilder: (context, error) => Center(
                                      child: Text(
                                        card.memberCode,
                                        style: const TextStyle(
                                          color: Colors.black87,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  SelectableText(
                                    _formatDisplayCode(card.memberCode),
                                    textAlign: TextAlign.center,
                                    style: AstralithTheme.numericStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      color: const Color(0xFF111318),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              isId
                                  ? 'Tunjukkan ke kasir · Ketuk/geser kartu untuk balik'
                                  : 'Show at checkout · Tap or swipe pass to flip',
                              style: TextStyle(
                                color: p.inkSecondary,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
                back: Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: pal.gradient,
                    ),
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(color: pal.fg.withOpacity(0.24)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        card.name,
                        style: AstralithTheme.displayStyle(
                          color: pal.fg,
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        isId ? 'Detail Kartu Member' : 'Member Pass Details',
                        style: TextStyle(
                          color: pal.fgMuted,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        isId ? 'NOMOR MEMBER' : 'MEMBER ID',
                        style: TextStyle(
                          color: pal.fgMuted,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.0,
                        ),
                      ),
                      const SizedBox(height: 4),
                      SelectableText(
                        _formatDisplayCode(card.memberCode),
                        style: AstralithTheme.numericStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: pal.fg,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        '${isId ? 'Format' : 'Format'}: ${card.format.toUpperCase()}',
                        style: TextStyle(
                          color: pal.fg.withOpacity(0.88),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (card.note.trim().isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          '${isId ? 'Catatan' : 'Note'}: ${card.note.trim()}',
                          style: TextStyle(
                            color: pal.fg.withOpacity(0.88),
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      Text(
                        isId
                            ? 'Ketuk atau geser kartu untuk kembali ke barcode'
                            : 'Tap or swipe card to flip back to barcode',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: pal.fgMuted,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 14),

              // Bottom Action Row
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Clipboard.setData(
                          ClipboardData(text: card.memberCode),
                        );
                        AstralithHaptics.light();
                        Navigator.of(context).pop();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            behavior: SnackBarBehavior.floating,
                            duration: const Duration(seconds: 2),
                            content: Text(
                              isId
                                  ? 'Nomor member disalin'
                                  : 'Member code copied',
                            ),
                          ),
                        );
                      },
                      icon: AstralithIcon(
                        AwesomeIcon.copyText,
                        size: 16,
                        color: p.ink,
                      ),
                      label: Text(isId ? 'Salin Kode' : 'Copy Code'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: p.ink,
                        side: BorderSide(color: p.borderStrong),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  OutlinedButton.icon(
                    onPressed: onDelete,
                    icon: const AstralithIcon(
                      AwesomeIcon.trash,
                      size: 16,
                      color: AstralithColors.novaCoral,
                    ),
                    label: Text(isId ? 'Hapus' : 'Delete'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AstralithColors.novaCoral,
                      side: BorderSide(
                        color: AstralithColors.novaCoral.withOpacity(0.45),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 13,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
