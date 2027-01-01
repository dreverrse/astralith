import 'dart:io';
import 'dart:ui' as ui;
import 'package:barcode_widget/barcode_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/theme/astralith_colors.dart';
import '../../core/theme/astralith_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/haptics.dart';
import '../../core/utils/thousands_input_formatter.dart';
import '../../core/utils/wallet_brand_registry.dart';
import '../../core/widgets/ambient_aurora_backdrop.dart';
import '../../core/widgets/astralith_icon.dart';
import '../../core/widgets/open_ui_motion.dart';
import '../../core/widgets/smooth_segmented_control.dart';
import '../../core/widgets/wallet_brand_badge.dart';
import '../../services/qr_image_decoder_service.dart';
import '../../services/qr_vault_service.dart';
import '../../state/astralith_providers.dart';
import 'widgets/loyalty_pass_widgets.dart';
import 'widgets/qris_poster_card.dart';

/// Glass Wallet QR & Barcode Vault:
/// - Tab 0: QRIS Studio — Upload QRIS image from gallery, parse & validate EMVCo CRC-16,
///   convert 2-way (Static <-> Dynamic with amount & optional fixed/percentage service fee),
///   display Light/Dark adaptive standee poster with official QRIS + issuer logos, share PNG.
/// - Tab 1: Kartu Member (Loyalty Pass Vault) — Apple Wallet-style digital membership passes
///   with gallery barcode/QR import, custom colors, ticket-notch checkout scanner, & editing.
class QrVaultScreen extends ConsumerStatefulWidget {
  const QrVaultScreen({super.key});

  @override
  ConsumerState<QrVaultScreen> createState() => _QrVaultScreenState();
}

class _QrVaultScreenState extends ConsumerState<QrVaultScreen> {
  int _tabIndex = 0; // 0 = QRIS, 1 = Kartu Member
  int _qrisModeIndex = 0; // 0 = Dinamis, 1 = Statis
  QrisFeeType _feeType = QrisFeeType.none;

  List<SavedQrisProfile> _qrisProfiles = const [];
  List<VaultLoyaltyCard> _loyaltyCards = const [];
  String? _selectedQrisId;

  final _amountCtrl = TextEditingController();
  final _feeCtrl = TextEditingController();
  final _invoiceNoteCtrl = TextEditingController();
  final GlobalKey _qrisPosterKey = GlobalKey();

  bool _loading = true;
  bool _sharingPoster = false;
  bool _showEmvDetails = false;

  static const _quickAmounts = [10000, 25000, 50000, 100000, 250000];

  static const _passColorSwatches = <Color>[
    Color(0xFF00704A), // Starbucks Forest
    Color(0xFF1565C0), // Cobalt Royal
    Color(0xFFE53935), // Crimson Red
    Color(0xFF7C3AED), // Electric Violet
    Color(0xFF0F766E), // Deep Emerald Teal
    Color(0xFFD97706), // Amber Gold
    Color(0xFFEC4899), // Neon Rose
    Color(0xFF0284C7), // Ocean Sky
    Color(0xFF1E293B), // Obsidian Slate
    Color(0xFF4F46E5), // Indigo Spark
  ];

  @override
  void initState() {
    super.initState();
    ref.read(securityServiceProvider).setScreenSecure(true);
    _loadVault();
  }

  @override
  void dispose() {
    final privacyOn = ref.read(privacyModeProvider);
    if (!privacyOn) {
      ref.read(securityServiceProvider).setScreenSecure(false);
    }
    _amountCtrl.dispose();
    _feeCtrl.dispose();
    _invoiceNoteCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadVault() async {
    final qris = await QrVaultService.instance.loadQrisProfiles();
    final loyalty = await QrVaultService.instance.loadLoyaltyCards();
    if (!mounted) return;
    setState(() {
      _qrisProfiles = qris;
      _loyaltyCards = loyalty;
      _selectedQrisId = qris.isNotEmpty ? qris.first.id : null;
      _loading = false;
    });
  }

  SavedQrisProfile? get _activeQris {
    if (_qrisProfiles.isEmpty) return null;
    for (final p in _qrisProfiles) {
      if (p.id == _selectedQrisId) return p;
    }
    return _qrisProfiles.first;
  }

  double _parseFeeValue() {
    if (_feeType == QrisFeeType.none) return 0;
    final raw = _feeCtrl.text.trim();
    if (raw.isEmpty) return 0;
    if (_feeType == QrisFeeType.fixed) {
      return (ThousandsSeparatorInputFormatter.parse(raw) ?? 0).toDouble();
    }
    final normalized = raw.replaceAll(',', '.');
    return (double.tryParse(normalized) ?? 0).clamp(0.0, 99.9);
  }

  Future<void> _shareQrisInvoicePng(
    SavedQrisProfile profile,
    int amountIdr,
    bool isDynamicMode,
    bool isId,
  ) async {
    if (_sharingPoster) return;
    AstralithHaptics.medium();
    setState(() => _sharingPoster = true);
    try {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      final boundary = _qrisPosterKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) return;
      final img = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return;
      final dir = await getTemporaryDirectory();
      final file = File(
        '${dir.path}/astralith_qris_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await file.writeAsBytes(byteData.buffer.asUint8List(), flush: true);

      final hasAmt = isDynamicMode && amountIdr > 0;
      final amtText = hasAmt
          ? CurrencyFormatter.formatInline(
              amountIdr.toDouble(),
              currency: 'IDR',
              languageCode: isId ? 'id' : 'en',
            )
          : '';
      final caption = hasAmt
          ? (isId
              ? 'QRIS Pembayaran untuk ${profile.merchantName} · Nominal $amtText'
              : 'Dynamic QRIS Invoice for ${profile.merchantName} · Amount $amtText')
          : 'QRIS Statis ${profile.merchantName}';

      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'image/png')],
        text: caption,
      );
    } catch (_) {
      // Ignore share cancellation
    } finally {
      if (mounted) setState(() => _sharingPoster = false);
    }
  }

  void _openFullscreenQrisScanModal({
    required SavedQrisProfile profile,
    required QrisParsedInfo parsedInfo,
    required String payload,
    required bool isDynamicMode,
    required int amountIdr,
    required double feeValue,
    required bool isId,
  }) {
    AstralithHaptics.light();
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withOpacity(0.84),
      builder: (dialogCtx) {
        final media = MediaQuery.of(dialogCtx);
        final qrSize = (media.size.width * 0.66).clamp(210.0, 290.0);
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 18,
            vertical: 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Instagram (1155571812) & Threads (1681754380) interactive 3D flip QRIS standee
                OpenUiFlipCard3D(
                  front: QrisPosterCard(
                    profile: profile,
                    parsedInfo: parsedInfo,
                    payload: payload,
                    isDynamicMode: isDynamicMode,
                    amountIdr: amountIdr,
                    feeType: _feeType,
                    feeValue: feeValue,
                    invoiceNote: _invoiceNoteCtrl.text,
                    isId: isId,
                    qrSize: qrSize,
                  ),
                  back: Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFF1A1E2E), Color(0xFF0E1019)],
                      ),
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(
                        color: Colors.white.withOpacity(0.18),
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            const AstralithIcon(
                              AwesomeIcon.shieldTick,
                              size: 20,
                              color: AstralithColors.mintEmerald,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                isId
                                    ? 'Detail QRIS Terverifikasi'
                                    : 'Verified QRIS Details',
                                style: AstralithTheme.displayStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        _qrisBackMetaRow('Merchant', parsedInfo.merchantName),
                        _qrisBackMetaRow(
                          isId ? 'Kota' : 'City',
                          parsedInfo.city,
                        ),
                        _qrisBackMetaRow(
                          isId ? 'Penyedia' : 'Issuer',
                          parsedInfo.providerLabel,
                        ),
                        _qrisBackMetaRow(
                          'NMID',
                          parsedInfo.nmid.isNotEmpty ? parsedInfo.nmid : '—',
                        ),
                        _qrisBackMetaRow(
                          'CRC-16',
                          '${parsedInfo.crcDeclared} (${parsedInfo.isCrcValid ? 'VALID' : 'CHECK'})',
                        ),
                        const SizedBox(height: 14),
                        Text(
                          isId
                              ? 'Ketuk atau geser kartu untuk kembali ke kode QR'
                              : 'Tap or swipe card to flip back to QR code',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.55),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  isId
                      ? 'Ketuk atau geser kartu QRIS untuk lihat detail NMID'
                      : 'Tap or swipe QRIS card to flip for NMID details',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.60),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 14),
                Material(
                  color: Colors.white.withOpacity(0.16),
                  borderRadius: BorderRadius.circular(24),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(24),
                    onTap: () => Navigator.of(dialogCtx).pop(),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 22,
                        vertical: 11,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.close_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            isId ? 'Tutup Layar Scan' : 'Close Scan View',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _qrisBackMetaRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 82,
            child: Text(
              label,
              style: TextStyle(
                color: Colors.white.withOpacity(0.55),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: SelectableText(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openAddQrisSheet(
    bool isId, {
    bool triggerGalleryImmediately = false,
  }) async {
    final labelCtrl = TextEditingController();
    final payloadCtrl = TextEditingController();
    String? errorMsg;
    bool decodingImage = false;
    bool convertToStaticOnSave = true;
    bool autoTriggered = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final p = AstralithPalette.of(ctx);
          final media = MediaQuery.of(ctx);
          final isCompact = media.size.width < 365;
          final rawPayload = payloadCtrl.text.trim();
          final isValidLive = QrisDynamicConverter.isValidQrisPayload(rawPayload);
          final parsedLive = isValidLive
              ? QrisDynamicConverter.parseQrisInfo(rawPayload)
              : null;
          final issuerBrand = parsedLive != null &&
                  parsedLive.brandKeyword != 'qris'
              ? WalletBrandRegistry.match(parsedLive.brandKeyword)
              : null;

          void applyPayload(String raw) {
            final clean = raw.trim();
            payloadCtrl.text = clean;
            payloadCtrl.selection = TextSelection.collapsed(
              offset: clean.length,
            );
            if (QrisDynamicConverter.isValidQrisPayload(clean)) {
              final info = QrisDynamicConverter.parseQrisInfo(clean);
              if (labelCtrl.text.trim().isEmpty) {
                labelCtrl.text = info.merchantName;
              }
              errorMsg = null;
            } else if (clean.isNotEmpty) {
              errorMsg = isId
                  ? 'Kode terbaca, tetapi bukan format QRIS EMVCo (harus diawali 000201).'
                  : 'Code detected, but not a valid EMVCo QRIS string (must start with 000201).';
            }
            setSheetState(() {});
          }

          Future<void> handleGalleryUpload() async {
            if (decodingImage) return;
            AstralithHaptics.light();
            setSheetState(() {
              decodingImage = true;
              errorMsg = null;
            });
            try {
              final res = await QrImageDecoderService.instance
                  .pickAndDecodeFromGallery(qrisOnly: true);
              if (!ctx.mounted) return;
              if (res.cancelled) {
                setSheetState(() => decodingImage = false);
                return;
              }
              if (res.result == null || res.result!.rawValue.isEmpty) {
                AstralithHaptics.error();
                setSheetState(() {
                  decodingImage = false;
                  errorMsg = isId
                      ? 'Tidak ditemukan kode QRIS pada gambar. Pastikan gambar jelas & tidak terpotong.'
                      : 'No QRIS code found in image. Make sure the QR code is sharp and uncropped.';
                });
                return;
              }
              AstralithHaptics.success();
              decodingImage = false;
              applyPayload(res.result!.rawValue);
            } catch (_) {
              if (!ctx.mounted) return;
              setSheetState(() {
                decodingImage = false;
                errorMsg = isId
                    ? 'Gagal membaca gambar QRIS. Coba pilih foto lain.'
                    : 'Failed to decode QRIS image. Try another photo.';
              });
            }
          }

          if (triggerGalleryImmediately && !autoTriggered) {
            autoTriggered = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (ctx.mounted) handleGalleryUpload();
            });
          }

          return Align(
            alignment: Alignment.bottomCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 520,
                maxHeight: media.size.height * 0.92,
              ),
              child: Container(
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(28)),
                  border: Border(top: BorderSide(color: p.borderStrong)),
                ),
                child: SafeArea(
                  top: false,
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      isCompact ? 16 : 20,
                      12,
                      isCompact ? 16 : 20,
                      media.viewInsets.bottom + 24,
                    ),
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
                        const SizedBox(height: 14),

                        // Header
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isId ? 'Tambah QRIS' : 'Add QRIS',
                                    style: AstralithTheme.displayStyle(
                                      color: p.ink,
                                      fontSize: 19,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    isId
                                        ? 'Upload foto/screenshot QRIS atau tempel string EMVCo.'
                                        : 'Upload a QRIS photo/screenshot or paste EMVCo string.',
                                    style: TextStyle(
                                      color: p.inkSecondary,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Material(
                              color: p.surfaceElevated,
                              shape: const CircleBorder(),
                              child: InkWell(
                                customBorder: const CircleBorder(),
                                onTap: () {
                                  AstralithHaptics.light();
                                  Navigator.of(ctx).pop();
                                },
                                child: SizedBox(
                                  width: 34,
                                  height: 34,
                                  child: Center(
                                    child: AstralithIcon(
                                      AwesomeIcon.closeCircle,
                                      size: 18,
                                      color: p.inkSecondary,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        // HERO UPLOAD QRIS IMAGE DROPZONE
                        Material(
                          color: p.isDark
                              ? AstralithColors.skyCyan.withOpacity(0.10)
                              : const Color(0xFFF0F6FF),
                          borderRadius: BorderRadius.circular(20),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(20),
                            onTap: decodingImage ? null : handleGalleryUpload,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 16,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: AstralithColors.skyCyan
                                      .withOpacity(p.isDark ? 0.40 : 0.35),
                                  width: 1.2,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 46,
                                    height: 46,
                                    decoration: BoxDecoration(
                                      color: AstralithColors.skyCyan
                                          .withOpacity(0.16),
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    alignment: Alignment.center,
                                    child: decodingImage
                                        ? const SizedBox(
                                            width: 22,
                                            height: 22,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2.3,
                                              color: AstralithColors.skyCyan,
                                            ),
                                          )
                                        : const AstralithIcon(
                                            AwesomeIcon.gallery,
                                            size: 22,
                                            color: AstralithColors.skyCyan,
                                          ),
                                  ),
                                  const SizedBox(width: 13),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          decodingImage
                                              ? (isId
                                                  ? 'Membaca kode QRIS...'
                                                  : 'Decoding QRIS image...')
                                              : (isId
                                                  ? 'Upload Gambar QRIS dari Galeri'
                                                  : 'Upload QRIS Image from Gallery'),
                                          style: TextStyle(
                                            color: p.ink,
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          isId
                                              ? 'Otomatis decode merchant, logo bank/e-wallet & ubah Statis/Dinamis'
                                              : 'Auto-decodes merchant, issuer logo & converts Static/Dynamic',
                                          style: TextStyle(
                                            color: p.inkSecondary,
                                            fontSize: 11.2,
                                            height: 1.3,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Icon(
                                    Icons.upload_rounded,
                                    size: 20,
                                    color: AstralithColors.skyCyan,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Inline Label + Paste Action
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                isId
                                    ? 'Atau Tempel Kode String QRIS'
                                    : 'Or Paste QRIS String',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: p.inkSecondary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (rawPayload.isNotEmpty) ...[
                              Material(
                                color: p.surfaceElevated,
                                borderRadius: BorderRadius.circular(12),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(12),
                                  onTap: () {
                                    AstralithHaptics.light();
                                    payloadCtrl.clear();
                                    errorMsg = null;
                                    setSheetState(() {});
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 5,
                                    ),
                                    child: Text(
                                      isId ? 'Hapus' : 'Clear',
                                      style: TextStyle(
                                        color: p.inkSecondary,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                            ],
                            Material(
                              color: p.surfaceElevated,
                              borderRadius: BorderRadius.circular(12),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () async {
                                  AstralithHaptics.light();
                                  final clip =
                                      await Clipboard.getData('text/plain');
                                  final txt = clip?.text?.trim() ?? '';
                                  if (txt.isNotEmpty) {
                                    applyPayload(txt);
                                  }
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 11,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: p.borderStrong),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      AstralithIcon(
                                        AwesomeIcon.copyText,
                                        size: 13,
                                        color: p.ink,
                                      ),
                                      const SizedBox(width: 5),
                                      Text(
                                        isId ? 'Tempel' : 'Paste',
                                        style: TextStyle(
                                          color: p.ink,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),

                        TextField(
                          controller: payloadCtrl,
                          maxLines: 3,
                          minLines: 2,
                          onChanged: (_) {
                            if (QrisDynamicConverter.isValidQrisPayload(
                              payloadCtrl.text.trim(),
                            )) {
                              final info = QrisDynamicConverter.parseQrisInfo(
                                payloadCtrl.text.trim(),
                              );
                              if (labelCtrl.text.trim().isEmpty) {
                                labelCtrl.text = info.merchantName;
                              }
                              errorMsg = null;
                            }
                            setSheetState(() {});
                          },
                          style: TextStyle(
                            color: p.ink,
                            fontSize: 12,
                            height: 1.4,
                          ),
                          decoration: InputDecoration(
                            hintText: '00020101021126...',
                            hintStyle: TextStyle(color: p.inkTertiary),
                            filled: true,
                            fillColor: p.surfaceElevated,
                            contentPadding: const EdgeInsets.all(13),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: BorderSide(
                                color: isValidLive
                                    ? p.positiveGreen.withOpacity(0.55)
                                    : p.border,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: BorderSide(
                                color: isValidLive
                                    ? p.positiveGreen
                                    : AstralithColors.skyCyan,
                                width: 1.3,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),

                        // LIVE PARSED MERCHANT + PROVIDER + STATIC/DYNAMIC BANNER
                        if (parsedLive != null) ...[
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: p.positiveGreen.withOpacity(0.10),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: p.positiveGreen.withOpacity(0.32),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    if (issuerBrand != null) ...[
                                      WalletBrandBadge(
                                        brand: issuerBrand,
                                        size: 26,
                                        onColoredSurface: false,
                                      ),
                                      const SizedBox(width: 9),
                                    ] else ...[
                                      AstralithIcon(
                                        AwesomeIcon.tickCircle,
                                        size: 18,
                                        color: p.positiveGreen,
                                      ),
                                      const SizedBox(width: 8),
                                    ],
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            parsedLive.merchantName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: p.ink,
                                              fontSize: 13,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                          Text(
                                            '${parsedLive.providerLabel} · ${parsedLive.city} · ${parsedLive.isDynamic ? (isId ? "Asal: Dinamis" : "Source: Dynamic") : (isId ? "Asal: Statis" : "Source: Static")}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: p.inkSecondary,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                if (parsedLive.isDynamic) ...[
                                  const SizedBox(height: 8),
                                  GestureDetector(
                                    onTap: () => setSheetState(
                                      () => convertToStaticOnSave =
                                          !convertToStaticOnSave,
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          convertToStaticOnSave
                                              ? Icons.check_box_rounded
                                              : Icons
                                                  .check_box_outline_blank_rounded,
                                          size: 18,
                                          color: p.positiveGreen,
                                        ),
                                        const SizedBox(width: 7),
                                        Expanded(
                                          child: Text(
                                            isId
                                                ? 'Otomatis bersihkan nominal & ubah ke QRIS Statis (Tag 01 → 11)'
                                                : 'Auto-strip amount & convert to Static QRIS (Tag 01 → 11)',
                                            style: TextStyle(
                                              color: p.ink,
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ] else if (errorMsg != null) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 9,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  AstralithColors.novaCoral.withOpacity(0.10),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color:
                                    AstralithColors.novaCoral.withOpacity(0.32),
                              ),
                            ),
                            child: Text(
                              errorMsg!,
                              style: const TextStyle(
                                color: AstralithColors.novaCoral,
                                fontSize: 11.8,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],

                        const SizedBox(height: 12),

                        // Optional Custom Label
                        Text(
                          isId ? 'Nama / Label QRIS' : 'QRIS Profile Label',
                          style: TextStyle(
                            color: p.inkSecondary,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: labelCtrl,
                          style: TextStyle(
                            color: p.ink,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                          decoration: InputDecoration(
                            hintText: isId
                                ? 'Mis. QRIS Toko / Freelance'
                                : 'e.g. Shop / Freelance QRIS',
                            hintStyle: TextStyle(color: p.inkTertiary),
                            filled: true,
                            fillColor: p.surfaceElevated,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 13,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: BorderSide(color: p.border),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: BorderSide(color: p.border),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        ElevatedButton(
                          onPressed: () async {
                            final raw = payloadCtrl.text.trim();
                            if (!QrisDynamicConverter.isValidQrisPayload(raw)) {
                              AstralithHaptics.error();
                              setSheetState(() {
                                errorMsg = isId
                                    ? 'Format QRIS tidak valid. Upload gambar QRIS atau tempel kode 000201...'
                                    : 'Invalid EMVCo QRIS. Upload a QRIS image or paste a 000201... string.';
                              });
                              return;
                            }
                            final info = QrisDynamicConverter.parseQrisInfo(raw);
                            final storedPayload = convertToStaticOnSave
                                ? QrisDynamicConverter.toStaticQris(raw)
                                : raw;
                            final item = SavedQrisProfile(
                              id: 'qris_${DateTime.now().millisecondsSinceEpoch}',
                              label: labelCtrl.text.trim().isEmpty
                                  ? info.merchantName
                                  : labelCtrl.text.trim(),
                              merchantName: info.merchantName,
                              city: info.city,
                              rawStaticPayload: storedPayload,
                            );
                            final updated = [item, ..._qrisProfiles];
                            await QrVaultService.instance
                                .saveQrisProfiles(updated);
                            if (!mounted) return;
                            setState(() {
                              _qrisProfiles = updated;
                              _selectedQrisId = item.id;
                              // If user uploaded a dynamic QRIS and converted it to Static,
                              // show Static tab right away so they immediately see the converted static QR!
                              if (info.isDynamic && convertToStaticOnSave) {
                                _qrisModeIndex = 1;
                              }
                            });
                            AstralithHaptics.success();
                            if (ctx.mounted) Navigator.of(ctx).pop();
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: p.pillActiveBg,
                            foregroundColor: p.pillActiveInk,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                          ),
                          child: Text(
                            isId ? 'Simpan ke Vault' : 'Save to Vault',
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextButton(
                          onPressed: () {
                            AstralithHaptics.light();
                            applyPayload(
                              '00020101021126570011ID.DANA.WWW011893600915300000000102090000000010303UMI51440014ID.CO.QRIS.WWW0215ID10200000000010303UMI5204549953033605802ID5914ASTRALITH STUDIO6007JAKARTA6105121906304B1A2',
                            );
                            labelCtrl.text = 'Demo QRIS Studio';
                            setSheetState(() {});
                          },
                          child: Text(
                            isId
                                ? 'Coba pakai contoh QRIS demo'
                                : 'Try with a sample demo QRIS',
                            style: TextStyle(
                              color: p.inkSecondary,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
    labelCtrl.dispose();
    payloadCtrl.dispose();
  }

  Future<void> _openAddOrEditLoyaltySheet(
    bool isId, {
    VaultLoyaltyCard? existing,
  }) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final codeCtrl = TextEditingController(text: existing?.memberCode ?? '');
    final noteCtrl = TextEditingController(text: existing?.note ?? '');
    String selectedFormat = existing?.format ?? 'code128';
    Color selectedAccent = existing != null
        ? Color(existing.accentColorValue)
        : _passColorSwatches.first;
    bool decodingImage = false;
    String? scanHint;

    const presets = [
      (name: 'Starbucks Rewards', color: Color(0xFF00704A), fmt: 'qr'),
      (name: 'Alfagift Member', color: Color(0xFFE53935), fmt: 'code128'),
      (name: 'Indomaret Poinku', color: Color(0xFF1565C0), fmt: 'code128'),
      (name: 'Fore Coffee', color: Color(0xFF0F766E), fmt: 'qr'),
      (name: 'Kopi Kenangan', color: Color(0xFF1E293B), fmt: 'qr'),
      (name: 'Shell Go+', color: Color(0xFFD97706), fmt: 'qr'),
      (name: 'MyPertamina', color: Color(0xFF0284C7), fmt: 'qr'),
      (name: 'MAPClub', color: Color(0xFF7C3AED), fmt: 'code128'),
      (name: 'XXI M-Tix', color: Color(0xFF4F46E5), fmt: 'qr'),
    ];

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final p = AstralithPalette.of(ctx);
          final previewCard = VaultLoyaltyCard(
            id: existing?.id ?? 'preview',
            name: nameCtrl.text.trim().isEmpty
                ? (isId ? 'Nama Kartu Member' : 'Member Pass Name')
                : nameCtrl.text.trim(),
            memberCode: codeCtrl.text.trim(),
            format: selectedFormat,
            accentColorValue: selectedAccent.value,
            note: noteCtrl.text.trim(),
          );

          Future<void> handleScanLoyaltyFromGallery() async {
            if (decodingImage) return;
            AstralithHaptics.light();
            setSheetState(() {
              decodingImage = true;
              scanHint = null;
            });
            try {
              final res = await QrImageDecoderService.instance
                  .pickAndDecodeFromGallery(qrisOnly: false);
              if (!ctx.mounted) return;
              if (res.cancelled) {
                setSheetState(() => decodingImage = false);
                return;
              }
              if (res.result == null || res.result!.rawValue.isEmpty) {
                AstralithHaptics.error();
                setSheetState(() {
                  decodingImage = false;
                  scanHint = isId
                      ? 'Barcode/QR tidak terdeteksi di gambar. Pastikan foto tajam.'
                      : 'No barcode/QR detected in image.';
                });
                return;
              }
              AstralithHaptics.success();
              setSheetState(() {
                decodingImage = false;
                codeCtrl.text = res.result!.rawValue;
                selectedFormat = res.result!.detectedFormat;
                scanHint = isId
                    ? 'Berhasil membaca kode (${selectedFormat.toUpperCase()})!'
                    : 'Decoded (${selectedFormat.toUpperCase()})!';
              });
            } catch (_) {
              if (!ctx.mounted) return;
              setSheetState(() {
                decodingImage = false;
                scanHint = isId
                    ? 'Gagal membaca gambar barcode.'
                    : 'Failed to decode barcode image.';
              });
            }
          }

          return Container(
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(28)),
              border: Border(top: BorderSide(color: p.borderStrong)),
            ),
            padding: EdgeInsets.fromLTRB(
              20,
              12,
              20,
              MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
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
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            existing != null
                                ? (isId
                                    ? 'Edit Kartu Member'
                                    : 'Edit Member Pass')
                                : (isId
                                    ? 'Tambah Kartu Member'
                                    : 'Add Member Pass'),
                            style: AstralithTheme.displayStyle(
                              color: p.ink,
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Material(
                          color: p.surfaceElevated,
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () => Navigator.of(ctx).pop(),
                            child: SizedBox(
                              width: 34,
                              height: 34,
                              child: Center(
                                child: AstralithIcon(
                                  AwesomeIcon.closeCircle,
                                  size: 18,
                                  color: p.inkSecondary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // LIVE MINI PASS PREVIEW
                    LoyaltyPassCard(
                      card: previewCard,
                      isId: isId,
                      compactPreview: true,
                      onTap: null,
                    ),
                    const SizedBox(height: 14),

                    // UPLOAD BARCODE/QR IMAGE BUTTON
                    Material(
                      color: p.surfaceElevated,
                      borderRadius: BorderRadius.circular(16),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: decodingImage
                            ? null
                            : handleScanLoyaltyFromGallery,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: p.borderStrong),
                          ),
                          child: Row(
                            children: [
                              if (decodingImage)
                                const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              else
                                AstralithIcon(
                                  AwesomeIcon.gallery,
                                  size: 18,
                                  color: AstralithColors.skyCyan,
                                ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  decodingImage
                                      ? (isId
                                          ? 'Membaca barcode/QR...'
                                          : 'Scanning image...')
                                      : (isId
                                          ? 'Upload Gambar Barcode / QR dari Galeri'
                                          : 'Upload Barcode / QR Image from Gallery'),
                                  style: TextStyle(
                                    color: p.ink,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              Icon(
                                Icons.chevron_right_rounded,
                                size: 18,
                                color: p.inkSecondary,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (scanHint != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        scanHint!,
                        style: TextStyle(
                          color: codeCtrl.text.isNotEmpty
                              ? p.positiveGreen
                              : AstralithColors.novaCoral,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),

                    // Brand Presets
                    SizedBox(
                      height: 34,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: presets.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 7),
                        itemBuilder: (_, idx) {
                          final preset = presets[idx];
                          return GestureDetector(
                            onTap: () {
                              AstralithHaptics.light();
                              setSheetState(() {
                                nameCtrl.text = preset.name;
                                selectedAccent = preset.color;
                                selectedFormat = preset.fmt;
                              });
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                              ),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: preset.color.withOpacity(
                                  p.isDark ? 0.22 : 0.12,
                                ),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: preset.color.withOpacity(0.45),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 7,
                                    height: 7,
                                    decoration: BoxDecoration(
                                      color: preset.color,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    preset.name,
                                    style: TextStyle(
                                      color: p.ink,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Color Swatch Picker
                    SizedBox(
                      height: 34,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _passColorSwatches.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 9),
                        itemBuilder: (_, idx) {
                          final swatch = _passColorSwatches[idx];
                          final isSelected =
                              selectedAccent.value == swatch.value;
                          return GestureDetector(
                            onTap: () {
                              AstralithHaptics.light();
                              setSheetState(() => selectedAccent = swatch);
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: swatch,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: isSelected
                                      ? p.ink
                                      : Colors.transparent,
                                  width: 2.2,
                                ),
                              ),
                              child: isSelected
                                  ? const Icon(
                                      Icons.check_rounded,
                                      size: 16,
                                      color: Colors.white,
                                    )
                                  : null,
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 12),

                    TextField(
                      controller: nameCtrl,
                      onChanged: (_) => setSheetState(() {}),
                      style: TextStyle(
                        color: p.ink,
                        fontWeight: FontWeight.w600,
                      ),
                      decoration: InputDecoration(
                        hintText: isId ? 'Nama Kartu / Merchant' : 'Card Name',
                        hintStyle: TextStyle(color: p.inkTertiary),
                        filled: true,
                        fillColor: p.surfaceElevated,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(color: p.border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(color: p.border),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: codeCtrl,
                      onChanged: (_) => setSheetState(() {}),
                      style: AstralithTheme.numericStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: p.ink,
                      ),
                      decoration: InputDecoration(
                        hintText: isId
                            ? 'Nomor Member / Isi Barcode'
                            : 'Member Number / Barcode Value',
                        hintStyle: TextStyle(color: p.inkTertiary),
                        filled: true,
                        fillColor: p.surfaceElevated,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(color: p.border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(color: p.border),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        for (final fmt in const [
                          ('qr', 'QR Code'),
                          ('code128', 'Code 128'),
                          ('ean13', 'EAN-13'),
                        ])
                          Expanded(
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 3),
                              child: GestureDetector(
                                onTap: () {
                                  AstralithHaptics.light();
                                  setSheetState(() => selectedFormat = fmt.$1);
                                },
                                child: Container(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 9),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: selectedFormat == fmt.$1
                                        ? p.pillActiveBg
                                        : p.surfaceElevated,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: selectedFormat == fmt.$1
                                          ? Colors.transparent
                                          : p.border,
                                    ),
                                  ),
                                  child: Text(
                                    fmt.$2,
                                    style: TextStyle(
                                      color: selectedFormat == fmt.$1
                                          ? p.pillActiveInk
                                          : p.ink,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: noteCtrl,
                      onChanged: (_) => setSheetState(() {}),
                      style: TextStyle(
                        color: p.ink,
                        fontSize: 13,
                      ),
                      decoration: InputDecoration(
                        hintText: isId
                            ? 'Tier / Catatan opsional (mis. Gold Member)'
                            : 'Optional tier / note (e.g. Gold Member)',
                        hintStyle: TextStyle(color: p.inkTertiary),
                        filled: true,
                        fillColor: p.surfaceElevated,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(color: p.border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(color: p.border),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () async {
                        final name = nameCtrl.text.trim();
                        final code = codeCtrl.text.trim();
                        if (name.isEmpty || code.isEmpty) {
                          AstralithHaptics.error();
                          return;
                        }
                        final card = VaultLoyaltyCard(
                          id: existing?.id ??
                              'loy_${DateTime.now().millisecondsSinceEpoch}',
                          name: name,
                          memberCode: code,
                          format: selectedFormat,
                          accentColorValue: selectedAccent.value,
                          note: noteCtrl.text.trim(),
                        );
                        final List<VaultLoyaltyCard> updated;
                        if (existing != null) {
                          updated = _loyaltyCards
                              .map((e) => e.id == existing.id ? card : e)
                              .toList();
                        } else {
                          updated = [card, ..._loyaltyCards];
                        }
                        await QrVaultService.instance.saveLoyaltyCards(updated);
                        if (!mounted) return;
                        setState(() => _loyaltyCards = updated);
                        AstralithHaptics.success();
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: p.pillActiveBg,
                        foregroundColor: p.pillActiveInk,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                      child: Text(
                        existing != null
                            ? (isId ? 'Simpan Perubahan' : 'Save Changes')
                            : (isId
                                ? 'Simpan Kartu Member'
                                : 'Save Member Pass'),
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
    nameCtrl.dispose();
    codeCtrl.dispose();
    noteCtrl.dispose();
  }

  Barcode _barcodeForFormat(String format, String value) {
    if (format == 'qr') return Barcode.qrCode();
    if (format == 'ean13') {
      final digitsOnly = value.replaceAll(RegExp(r'[^0-9]'), '');
      if (digitsOnly.length == 12 || digitsOnly.length == 13) {
        return Barcode.ean13();
      }
    }
    return Barcode.code128();
  }

  void _openLoyaltyScannerModal(VaultLoyaltyCard card, bool isId) {
    AstralithHaptics.light();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => LoyaltyPassTicketSheet(
        card: card,
        isId: isId,
        barcode: _barcodeForFormat(card.format, card.memberCode),
        onEdit: () {
          Navigator.of(ctx).pop();
          _openAddOrEditLoyaltySheet(isId, existing: card);
        },
        onDelete: () async {
          final updated =
              _loyaltyCards.where((e) => e.id != card.id).toList();
          await QrVaultService.instance.saveLoyaltyCards(updated);
          if (!mounted) return;
          setState(() => _loyaltyCards = updated);
          AstralithHaptics.medium();
          if (ctx.mounted) Navigator.of(ctx).pop();
        },
      ),
    );
  }

  Future<void> _confirmDeleteQris(SavedQrisProfile target, bool isId) async {
    final p = AstralithPalette.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: p.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: p.borderStrong),
        ),
        title: Text(
          isId ? 'Hapus QRIS?' : 'Delete QRIS?',
          style: TextStyle(color: p.ink, fontWeight: FontWeight.w800),
        ),
        content: Text(
          isId
              ? 'QRIS "${target.label}" akan dihapus dari Vault lokal kamu.'
              : '"${target.label}" will be removed from your local vault.',
          style: TextStyle(color: p.inkSecondary, fontSize: 13.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: Text(
              isId ? 'Batal' : 'Cancel',
              style: TextStyle(color: p.inkSecondary),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: Text(
              isId ? 'Hapus' : 'Delete',
              style: const TextStyle(
                color: AstralithColors.novaCoral,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final updated =
        _qrisProfiles.where((e) => e.id != target.id).toList();
    await QrVaultService.instance.saveQrisProfiles(updated);
    if (!mounted) return;
    AstralithHaptics.medium();
    setState(() {
      _qrisProfiles = updated;
      _selectedQrisId = updated.isNotEmpty ? updated.first.id : null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    final appState = ref.watch(astralithProvider).valueOrNull;
    final isId = appState?.user.languageCode == 'id';
    final activeQris = _activeQris;
    final isDynamicMode = _qrisModeIndex == 0;
    final amountIdr =
        (ThousandsSeparatorInputFormatter.parse(_amountCtrl.text) ?? 0).round();
    final feeValue = _parseFeeValue();

    final String activePayload;
    if (activeQris == null) {
      activePayload = '';
    } else if (!isDynamicMode) {
      activePayload = QrisDynamicConverter.toStaticQris(
        activeQris.rawStaticPayload,
      );
    } else {
      activePayload = QrisDynamicConverter.toDynamicQris(
        staticPayload: activeQris.rawStaticPayload,
        amountIdr: amountIdr,
        feeType: _feeType,
        feeValue: feeValue,
      );
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: p.isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: p.bg,
        body: Stack(
          children: [
            if (p.isDark)
              const Positioned.fill(
                child: AmbientAuroraBackdrop(
                  primaryGlow: AstralithColors.skyCyan,
                  secondaryGlow: AstralithColors.mintEmerald,
                  intensity: 0.08,
                ),
              ),
            SafeArea(
              child: Column(
                children: [
                  // Top Bar
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                    child: Row(
                      children: [
                        Material(
                          color: p.surface,
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () {
                              AstralithHaptics.light();
                              Navigator.of(context).pop();
                            },
                            child: Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: p.border),
                              ),
                              child: Center(
                                child: AstralithIcon(
                                  AwesomeIcon.arrowLeft,
                                  size: 18,
                                  color: p.ink,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'QRIS & Vault',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AstralithTheme.displayStyle(
                                  color: p.ink,
                                  fontSize: 19,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                isId
                                    ? 'Konverter QRIS & Kartu Member Digital'
                                    : 'QRIS Studio & Digital Member Passes',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: p.inkSecondary,
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Material(
                          color: p.pillActiveBg,
                          borderRadius: BorderRadius.circular(20),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(20),
                            onTap: () => _tabIndex == 0
                                ? _openAddQrisSheet(isId)
                                : _openAddOrEditLoyaltySheet(isId),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 13,
                                vertical: 8,
                              ),
                              child: Text(
                                isId ? '+ Tambah' : '+ Add',
                                style: TextStyle(
                                  color: p.pillActiveInk,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Main Tab Switcher (QRIS | Kartu Member)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: SmoothSegmentedControl(
                      isLightSurface: !p.isDark,
                      labels: [
                        isId ? 'QRIS Studio' : 'QRIS Studio',
                        isId ? 'Kartu Member' : 'Member Passes',
                      ],
                      selectedIndex: _tabIndex,
                      onChanged: (idx) {
                        AstralithHaptics.light();
                        setState(() => _tabIndex = idx);
                      },
                    ),
                  ),
                  const SizedBox(height: 14),

                  Expanded(
                    child: _loading
                        ? Center(
                            child: CircularProgressIndicator(
                              color: p.pillActiveBg,
                            ),
                          )
                        : AnimatedSwitcher(
                            duration: const Duration(milliseconds: 240),
                            switchInCurve: Curves.easeOutCubic,
                            switchOutCurve: Curves.easeInCubic,
                            child: _tabIndex == 0
                                ? KeyedSubtree(
                                    key: const ValueKey('qris_tab'),
                                    child: _buildQrisTab(
                                      isId: isId,
                                      activeQris: activeQris,
                                      isDynamicMode: isDynamicMode,
                                      amountIdr: amountIdr,
                                      feeValue: feeValue,
                                      activePayload: activePayload,
                                    ),
                                  )
                                : KeyedSubtree(
                                    key: const ValueKey('loyalty_tab'),
                                    child: _buildLoyaltyTab(isId: isId),
                                  ),
                          ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQrisTab({
    required bool isId,
    required SavedQrisProfile? activeQris,
    required bool isDynamicMode,
    required int amountIdr,
    required double feeValue,
    required String activePayload,
  }) {
    final p = AstralithPalette.of(context);
    if (activeQris == null) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Container(
              padding: const EdgeInsets.fromLTRB(22, 26, 22, 24),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: p.border),
                boxShadow: p.cardShadow,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: p.surfaceElevated,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: p.border),
                    ),
                    child: SvgPicture.asset(
                      'assets/wallet_logos/qris.svg',
                      height: 28,
                      colorFilter: ColorFilter.mode(
                        p.ink,
                        BlendMode.srcIn,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    isId
                        ? 'Upload QRIS & Ubah Statis ↔ Dinamis'
                        : 'Upload QRIS · Convert Static ↔ Dynamic',
                    textAlign: TextAlign.center,
                    style: AstralithTheme.displayStyle(
                      color: p.ink,
                      fontSize: 18.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    isId
                        ? 'Upload foto/screenshot QRIS dari galeri HP — otomatis terdeteksi nama merchant, logo bank/e-wallet, dan langsung bisa dijadikan QRIS Statis maupun Dinamis lengkap dengan nominal & biaya layanan.'
                        : 'Upload any QRIS image from your gallery — automatically extracts merchant, issuer logo, and converts seamlessly between Static and Dynamic QRIS with valid CRC-16.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: p.inkSecondary,
                      fontSize: 12.8,
                      height: 1.48,
                    ),
                  ),
                  const SizedBox(height: 22),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () => _openAddQrisSheet(
                        isId,
                        triggerGalleryImmediately: true,
                      ),
                      icon: AstralithIcon(
                        AwesomeIcon.gallery,
                        size: 18,
                        color: p.pillActiveInk,
                      ),
                      label: Text(
                        isId
                            ? 'Upload Gambar QRIS'
                            : 'Upload QRIS Image',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: p.pillActiveBg,
                        foregroundColor: p.pillActiveInk,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: () => _openAddQrisSheet(isId),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: p.ink,
                        side: BorderSide(color: p.borderStrong),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                      child: Text(
                        isId
                            ? 'Tempel Kode String QRIS'
                            : 'Paste QRIS Payload String',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final parsedInfo = QrisDynamicConverter.parseQrisInfo(activePayload);

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 30),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final qrSize = (constraints.maxWidth * 0.54).clamp(168.0, 218.0);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Saved QRIS Profile Switcher
                  if (_qrisProfiles.length > 1) ...[
                    SizedBox(
                      height: 36,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _qrisProfiles.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (_, idx) {
                          final prof = _qrisProfiles[idx];
                          final selected = prof.id == activeQris.id;
                          return GestureDetector(
                            onTap: () {
                              AstralithHaptics.light();
                              setState(() => _selectedQrisId = prof.id);
                            },
                            child: Container(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 13),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: selected ? p.pillActiveBg : p.surface,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: selected
                                      ? Colors.transparent
                                      : p.border,
                                ),
                              ),
                              child: Text(
                                prof.label,
                                style: TextStyle(
                                  color: selected ? p.pillActiveInk : p.ink,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  // 2-WAY CONVERTER CONTROLS CARD (DINAMIS <-> STATIS)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: p.surface,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: p.border),
                      boxShadow: p.cardShadow,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Mode Pills: Dinamis vs Statis
                        Row(
                          children: [
                            Expanded(
                              child: _ModePillButton(
                                label: isId
                                    ? 'QRIS Dinamis (Isi Nominal)'
                                    : 'Dynamic (Exact Amount)',
                                selected: isDynamicMode,
                                palette: p,
                                onTap: () {
                                  AstralithHaptics.light();
                                  setState(() => _qrisModeIndex = 0);
                                },
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _ModePillButton(
                                label: isId
                                    ? 'QRIS Statis (Bebas)'
                                    : 'Static (Open Amount)',
                                selected: !isDynamicMode,
                                palette: p,
                                onTap: () {
                                  AstralithHaptics.light();
                                  setState(() => _qrisModeIndex = 1);
                                },
                              ),
                            ),
                          ],
                        ),

                        AnimatedCrossFade(
                          duration: const Duration(milliseconds: 220),
                          sizeCurve: Curves.easeOutCubic,
                          crossFadeState: isDynamicMode
                              ? CrossFadeState.showFirst
                              : CrossFadeState.showSecond,
                          firstChild: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 12),
                              TextField(
                                controller: _amountCtrl,
                                keyboardType: TextInputType.number,
                                inputFormatters: const [
                                  ThousandsSeparatorInputFormatter(
                                    allowDecimal: false,
                                  ),
                                ],
                                onChanged: (_) => setState(() {}),
                                style: AstralithTheme.numericStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  color: p.ink,
                                ),
                                decoration: InputDecoration(
                                  prefixText: 'Rp ',
                                  prefixStyle: TextStyle(
                                    color: p.inkSecondary,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  suffixIcon: _amountCtrl.text.isNotEmpty
                                      ? IconButton(
                                          onPressed: () {
                                            AstralithHaptics.light();
                                            _amountCtrl.clear();
                                            setState(() {});
                                          },
                                          icon: Icon(
                                            Icons.close_rounded,
                                            size: 18,
                                            color: p.inkSecondary,
                                          ),
                                        )
                                      : null,
                                  hintText: '0',
                                  hintStyle: TextStyle(color: p.inkTertiary),
                                  filled: true,
                                  fillColor: p.surfaceElevated,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 12,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14),
                                    borderSide: BorderSide(color: p.border),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14),
                                    borderSide: BorderSide(color: p.border),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),

                              // Quick Nominal Chips
                              SizedBox(
                                height: 30,
                                child: ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: _quickAmounts.length,
                                  separatorBuilder: (_, __) =>
                                      const SizedBox(width: 6),
                                  itemBuilder: (_, idx) {
                                    final val = _quickAmounts[idx];
                                    final active = amountIdr == val;
                                    final lbl = val >= 1000
                                        ? '${val ~/ 1000}rb'
                                        : '$val';
                                    return GestureDetector(
                                      onTap: () {
                                        AstralithHaptics.light();
                                        final formatted =
                                            ThousandsSeparatorInputFormatter
                                                .addDotsToInteger(
                                          val.toString(),
                                        );
                                        _amountCtrl.text = formatted;
                                        _amountCtrl.selection =
                                            TextSelection.collapsed(
                                          offset: formatted.length,
                                        );
                                        setState(() {});
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 11,
                                        ),
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          color: active
                                              ? p.pillActiveBg
                                              : p.surfaceElevated,
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          border: Border.all(
                                            color: active
                                                ? Colors.transparent
                                                : p.border,
                                          ),
                                        ),
                                        child: Text(
                                          lbl,
                                          style: TextStyle(
                                            color: active
                                                ? p.pillActiveInk
                                                : p.inkSecondary,
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                              const SizedBox(height: 10),

                              // Service Fee / Tip Selector (verssache/qris-dinamis Tag 55/56/57)
                              Row(
                                children: [
                                  Text(
                                    isId ? 'Biaya Layanan:' : 'Service Fee:',
                                    style: TextStyle(
                                      color: p.inkSecondary,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Row(
                                      children: [
                                        for (final opt in [
                                          (
                                            QrisFeeType.none,
                                            isId ? 'Tanpa' : 'None'
                                          ),
                                          (
                                            QrisFeeType.fixed,
                                            isId ? 'Tetap Rp' : 'Fixed Rp'
                                          ),
                                          (
                                            QrisFeeType.percentage,
                                            isId ? 'Persen %' : 'Percent %'
                                          ),
                                        ])
                                          Expanded(
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 2.5,
                                              ),
                                              child: GestureDetector(
                                                onTap: () {
                                                  AstralithHaptics.light();
                                                  setState(() {
                                                    _feeType = opt.$1;
                                                    if (_feeType ==
                                                        QrisFeeType.none) {
                                                      _feeCtrl.clear();
                                                    }
                                                  });
                                                },
                                                child: Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    vertical: 6,
                                                  ),
                                                  alignment: Alignment.center,
                                                  decoration: BoxDecoration(
                                                    color: _feeType == opt.$1
                                                        ? p.pillActiveBg
                                                        : p.surfaceElevated,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                      10,
                                                    ),
                                                    border: Border.all(
                                                      color: _feeType == opt.$1
                                                          ? Colors.transparent
                                                          : p.border,
                                                    ),
                                                  ),
                                                  child: Text(
                                                    opt.$2,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      color: _feeType == opt.$1
                                                          ? p.pillActiveInk
                                                          : p.inkSecondary,
                                                      fontSize: 10.5,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),

                              if (_feeType != QrisFeeType.none) ...[
                                const SizedBox(height: 8),
                                TextField(
                                  controller: _feeCtrl,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  inputFormatters: _feeType == QrisFeeType.fixed
                                      ? const [
                                          ThousandsSeparatorInputFormatter(
                                            allowDecimal: false,
                                          ),
                                        ]
                                      : [
                                          FilteringTextInputFormatter.allow(
                                            RegExp(r'[0-9.,]'),
                                          ),
                                        ],
                                  onChanged: (_) => setState(() {}),
                                  style: AstralithTheme.numericStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: p.ink,
                                  ),
                                  decoration: InputDecoration(
                                    prefixText: _feeType == QrisFeeType.fixed
                                        ? 'Rp '
                                        : null,
                                    suffixText:
                                        _feeType == QrisFeeType.percentage
                                            ? '%'
                                            : null,
                                    hintText: _feeType == QrisFeeType.fixed
                                        ? (isId
                                            ? 'Mis. 1.000'
                                            : 'e.g. 1,000')
                                        : (isId ? 'Mis. 2.5' : 'e.g. 2.5'),
                                    hintStyle: TextStyle(
                                      color: p.inkTertiary,
                                      fontSize: 12.5,
                                    ),
                                    filled: true,
                                    fillColor: p.surfaceElevated,
                                    isDense: true,
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide: BorderSide(color: p.border),
                                    ),
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide: BorderSide(color: p.border),
                                    ),
                                  ),
                                ),
                              ],

                              const SizedBox(height: 8),
                              TextField(
                                controller: _invoiceNoteCtrl,
                                onChanged: (_) => setState(() {}),
                                style: TextStyle(
                                  color: p.ink,
                                  fontSize: 13,
                                ),
                                decoration: InputDecoration(
                                  hintText: isId
                                      ? 'Catatan tagihan (opsional, mis. Invoice Desain)'
                                      : 'Invoice note (optional)',
                                  hintStyle: TextStyle(
                                    color: p.inkTertiary,
                                    fontSize: 12.5,
                                  ),
                                  filled: true,
                                  fillColor: p.surfaceElevated,
                                  isDense: true,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: BorderSide(color: p.border),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: BorderSide(color: p.border),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          secondChild: Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 9,
                              ),
                              decoration: BoxDecoration(
                                color: AstralithColors.skyCyan
                                    .withOpacity(p.isDark ? 0.12 : 0.08),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color:
                                      AstralithColors.skyCyan.withOpacity(0.28),
                                ),
                              ),
                              child: Row(
                                children: [
                                  const AstralithIcon(
                                    AwesomeIcon.shieldTick,
                                    size: 16,
                                    color: AstralithColors.skyCyan,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      isId
                                          ? 'Mode Statis aktif — nominal & biaya layanan dihapus (Tag 01 = 11, CRC-16 baru). Pengirim bebas memasukkan nominal sendiri.'
                                          : 'Static mode active — amount & fees stripped (Tag 01 = 11, fresh CRC-16). Payers enter any amount.',
                                      style: TextStyle(
                                        color: p.inkSecondary,
                                        fontSize: 11.2,
                                        height: 1.35,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // HERO LIGHT/DARK ADAPTIVE QRIS POSTER WITH LOGOS
                  RepaintBoundary(
                    key: _qrisPosterKey,
                    child: QrisPosterCard(
                      profile: activeQris,
                      parsedInfo: parsedInfo,
                      payload: activePayload,
                      isDynamicMode: isDynamicMode,
                      amountIdr: amountIdr,
                      feeType: _feeType,
                      feeValue: feeValue,
                      invoiceNote: _invoiceNoteCtrl.text,
                      isId: isId,
                      qrSize: qrSize,
                    ),
                  ),

                  const SizedBox(height: 14),

                  // PRIMARY & QUICK ACTION BAR
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: _sharingPoster
                              ? null
                              : () => _shareQrisInvoicePng(
                                    activeQris,
                                    amountIdr,
                                    isDynamicMode,
                                    isId,
                                  ),
                          icon: Icon(
                            Icons.ios_share_rounded,
                            size: 17,
                            color: p.pillActiveInk,
                          ),
                          label: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              _sharingPoster
                                  ? (isId ? 'Membuat PNG...' : 'Exporting...')
                                  : (isId ? 'Bagikan Poster' : 'Share Poster'),
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: p.pillActiveBg,
                            foregroundColor: p.pillActiveInk,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _SquareIconAction(
                        tooltip: isId ? 'Layar Penuh Scan' : 'Fullscreen Scan',
                        palette: p,
                        icon: Icon(
                          Icons.fullscreen_rounded,
                          size: 20,
                          color: p.ink,
                        ),
                        onTap: () => _openFullscreenQrisScanModal(
                          profile: activeQris,
                          parsedInfo: parsedInfo,
                          payload: activePayload,
                          isDynamicMode: isDynamicMode,
                          amountIdr: amountIdr,
                          feeValue: feeValue,
                          isId: isId,
                        ),
                      ),
                      const SizedBox(width: 8),
                      _SquareIconAction(
                        tooltip:
                            isId ? 'Salin String QRIS' : 'Copy QRIS String',
                        palette: p,
                        icon: AstralithIcon(
                          AwesomeIcon.copyText,
                          size: 18,
                          color: p.ink,
                        ),
                        onTap: () {
                          Clipboard.setData(ClipboardData(text: activePayload));
                          AstralithHaptics.light();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              behavior: SnackBarBehavior.floating,
                              duration: const Duration(seconds: 2),
                              content: Text(
                                isId
                                    ? 'Kode QRIS disalin ke clipboard'
                                    : 'QRIS string copied',
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(width: 8),
                      _SquareIconAction(
                        tooltip: isId ? 'Hapus QRIS' : 'Delete QRIS',
                        palette: p,
                        danger: true,
                        icon: const AstralithIcon(
                          AwesomeIcon.trash,
                          size: 18,
                          color: AstralithColors.novaCoral,
                        ),
                        onTap: () => _confirmDeleteQris(activeQris, isId),
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  // COLLAPSIBLE EMVCo PARSED INFO CARD
                  Container(
                    decoration: BoxDecoration(
                      color: p.surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: p.border),
                    ),
                    child: Column(
                      children: [
                        InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: () {
                            AstralithHaptics.light();
                            setState(() => _showEmvDetails = !_showEmvDetails);
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 11,
                            ),
                            child: Row(
                              children: [
                                AstralithIcon(
                                  AwesomeIcon.verify,
                                  size: 16,
                                  color: p.positiveGreen,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    isId
                                        ? 'Detail EMVCo & Checksum CRC-16'
                                        : 'EMVCo Details & CRC-16 Checksum',
                                    style: TextStyle(
                                      color: p.ink,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                AnimatedRotation(
                                  turns: _showEmvDetails ? 0.5 : 0.0,
                                  duration: const Duration(milliseconds: 200),
                                  child: Icon(
                                    Icons.keyboard_arrow_down_rounded,
                                    size: 19,
                                    color: p.inkSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (_showEmvDetails) ...[
                          Divider(height: 1, color: p.divider),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                            child: Column(
                              children: [
                                _EmvRow(
                                  label: isId ? 'Merchant' : 'Merchant',
                                  value: parsedInfo.merchantName,
                                  palette: p,
                                ),
                                _EmvRow(
                                  label: isId ? 'Penerbit' : 'Issuer',
                                  value: parsedInfo.providerLabel,
                                  palette: p,
                                ),
                                _EmvRow(
                                  label: isId ? 'Kota' : 'City',
                                  value: parsedInfo.city,
                                  palette: p,
                                ),
                                if (parsedInfo.nmid.isNotEmpty)
                                  _EmvRow(
                                    label: 'NMID',
                                    value: parsedInfo.nmid,
                                    palette: p,
                                  ),
                                _EmvRow(
                                  label: isId ? 'Tipe Payload' : 'Method',
                                  value: parsedInfo.isDynamic
                                      ? '12 · ${isId ? "Dinamis" : "Dynamic"}'
                                      : '11 · ${isId ? "Statis" : "Static"}',
                                  palette: p,
                                ),
                                _EmvRow(
                                  label: 'CRC-16',
                                  value:
                                      '${parsedInfo.crcDeclared} (${parsedInfo.isCrcValid ? "VALID" : "INVALID"})',
                                  palette: p,
                                  valueColor: parsedInfo.isCrcValid
                                      ? p.positiveGreen
                                      : AstralithColors.novaCoral,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildLoyaltyTab({required bool isId}) {
    final p = AstralithPalette.of(context);
    if (_loyaltyCards.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Container(
              padding: const EdgeInsets.fromLTRB(22, 26, 22, 24),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: p.border),
                boxShadow: p.cardShadow,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Preview mini fanned card emblem
                  Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFF00704A), Color(0xFF0F766E)],
                      ),
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF00704A).withOpacity(0.28),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    alignment: Alignment.center,
                    child: const AstralithIcon(
                      AwesomeIcon.cards,
                      size: 30,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    isId ? 'Kartu Member Digital' : 'Digital Member Passes',
                    textAlign: TextAlign.center,
                    style: AstralithTheme.displayStyle(
                      color: p.ink,
                      fontSize: 18.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    isId
                        ? 'Simpan kartu member Starbucks, Alfagift, Indomaret Poinku, Fore, Shell Go+, atau kartu gym dalam tampilan digital pass siap scan di kasir.'
                        : 'Keep your Starbucks, supermarket, coffee, fuel, and gym membership passes ready to scan at checkout.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: p.inkSecondary,
                      fontSize: 12.8,
                      height: 1.48,
                    ),
                  ),
                  const SizedBox(height: 22),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () => _openAddOrEditLoyaltySheet(isId),
                      icon: Icon(
                        Icons.add_card_rounded,
                        size: 18,
                        color: p.pillActiveInk,
                      ),
                      label: Text(
                        isId ? 'Tambah Kartu Member' : 'Add Member Pass',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: p.pillActiveBg,
                        foregroundColor: p.pillActiveInk,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return ListView.separated(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 30),
      itemCount: _loyaltyCards.length + 1,
      separatorBuilder: (_, __) => const SizedBox(height: 14),
      itemBuilder: (_, idx) {
        if (idx == _loyaltyCards.length) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                isId
                    ? 'Ketuk kartu untuk membuka pass kasir & edit'
                    : 'Tap any pass to scan at checkout or edit',
                style: TextStyle(
                  color: p.inkTertiary,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          );
        }
        final card = _loyaltyCards[idx];
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: LoyaltyPassCard(
              card: card,
              isId: isId,
              onTap: () => _openLoyaltyScannerModal(card, isId),
            ),
          ),
        );
      },
    );
  }
}

class _ModePillButton extends StatelessWidget {
  const _ModePillButton({
    required this.label,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final AstralithPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? palette.pillActiveBg : palette.surfaceElevated,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(
            color: selected ? Colors.transparent : palette.border,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: selected ? palette.pillActiveInk : palette.inkSecondary,
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

class _SquareIconAction extends StatelessWidget {
  const _SquareIconAction({
    required this.tooltip,
    required this.palette,
    required this.icon,
    required this.onTap,
    this.danger = false,
  });

  final String tooltip;
  final AstralithPalette palette;
  final Widget icon;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: danger
            ? AstralithColors.novaCoral.withOpacity(0.12)
            : palette.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: danger
                    ? AstralithColors.novaCoral.withOpacity(0.35)
                    : palette.border,
              ),
            ),
            alignment: Alignment.center,
            child: icon,
          ),
        ),
      ),
    );
  }
}

class _EmvRow extends StatelessWidget {
  const _EmvRow({
    required this.label,
    required this.value,
    required this.palette,
    this.valueColor,
  });

  final String label;
  final String value;
  final AstralithPalette palette;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3.5),
      child: Row(
        children: [
          Text(
            label,
            style: TextStyle(
              color: palette.inkSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: valueColor ?? palette.ink,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
