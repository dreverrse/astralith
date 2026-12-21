import 'dart:io';
import 'dart:ui' as ui;
import 'package:barcode_widget/barcode_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/theme/astralith_colors.dart';
import '../../core/theme/astralith_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/haptics.dart';
import '../../core/utils/thousands_input_formatter.dart';
import '../../core/widgets/ambient_aurora_backdrop.dart';
import '../../core/widgets/astralith_icon.dart';
import '../../core/widgets/smooth_segmented_control.dart';
import '../../services/qr_vault_service.dart';
import '../../state/astralith_providers.dart';

/// Glass Wallet QR/Barcode Vault:
/// - Tab 0: Static-to-Dynamic QRIS Converter for Freelancers & Instant Billing (with PNG Invoice Share)
/// - Tab 1: Encrypted Loyalty & Membership Card Barcode/QR Vault (QR, Code128, EAN13)
class QrVaultScreen extends ConsumerStatefulWidget {
  const QrVaultScreen({super.key});

  @override
  ConsumerState<QrVaultScreen> createState() => _QrVaultScreenState();
}

class _QrVaultScreenState extends ConsumerState<QrVaultScreen> {
  int _tabIndex = 0; // 0 = QRIS Dinamis, 1 = Loyalty Vault
  List<SavedQrisProfile> _qrisProfiles = const [];
  List<VaultLoyaltyCard> _loyaltyCards = const [];
  String? _selectedQrisId;
  final _amountCtrl = TextEditingController();
  final _invoiceNoteCtrl = TextEditingController();
  final GlobalKey _qrisPosterKey = GlobalKey();
  bool _loading = true;
  bool _sharingPoster = false;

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

  Future<void> _shareQrisInvoicePng(
    SavedQrisProfile profile,
    int amountIdr,
    bool isId,
  ) async {
    if (_sharingPoster) return;
    AstralithHaptics.medium();
    setState(() => _sharingPoster = true);
    try {
      await Future<void>.delayed(const Duration(milliseconds: 40));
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

      final amtText = amountIdr > 0
          ? CurrencyFormatter.formatInline(
              amountIdr.toDouble(),
              currency: 'IDR',
              languageCode: isId ? 'id' : 'en',
            )
          : '';
      final caption = amountIdr > 0
          ? (isId
              ? 'QRIS Pembayaran untuk ${profile.merchantName} · Nominal $amtText'
              : 'Dynamic QRIS Invoice for ${profile.merchantName} · Amount $amtText')
          : 'QRIS ${profile.merchantName}';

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

  Future<void> _openAddQrisSheet(bool isId) async {
    final labelCtrl = TextEditingController();
    final payloadCtrl = TextEditingController();
    String? errorMsg;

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
          final detectedInfo = isValidLive
              ? QrisDynamicConverter.extractMerchantInfo(rawPayload)
              : null;

          void applyPayload(String raw) {
            final clean = raw.trim();
            payloadCtrl.text = clean;
            payloadCtrl.selection = TextSelection.collapsed(
              offset: clean.length,
            );
            if (QrisDynamicConverter.isValidQrisPayload(clean)) {
              final info = QrisDynamicConverter.extractMerchantInfo(clean);
              if (labelCtrl.text.trim().isEmpty) {
                labelCtrl.text = info.merchantName;
              }
              errorMsg = null;
            }
            setSheetState(() {});
          }

          return Align(
            alignment: Alignment.bottomCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 520,
                maxHeight: media.size.height * 0.90,
              ),
              child: Container(
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(28)),
                  border: Border(
                    top: BorderSide(color: p.border),
                  ),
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

                        // Header with Close Button
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isId
                                        ? 'Tambah QRIS Statis'
                                        : 'Add Static QRIS',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: p.ink,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    isId
                                        ? 'Tempel kode QRIS untuk ubah ke nominal dinamis.'
                                        : 'Paste static QRIS string for dynamic invoices.',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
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

                        // Inline Label + Paste Action Pill above QRIS Text Box
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                isId
                                    ? 'Kode String QRIS (000201...)'
                                    : 'QRIS Payload String (000201...)',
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
                              color: AstralithColors.skyCyan.withOpacity(0.18),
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
                                    border: Border.all(
                                      color: AstralithColors.skyCyan
                                          .withOpacity(0.40),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const AstralithIcon(
                                        AwesomeIcon.note,
                                        size: 13,
                                        color: AstralithColors.skyCyan,
                                      ),
                                      const SizedBox(width: 5),
                                      Text(
                                        isId ? 'Tempel' : 'Paste',
                                        style: const TextStyle(
                                          color: AstralithColors.skyCyan,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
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
                          minLines: 3,
                          onChanged: (_) {
                            if (QrisDynamicConverter.isValidQrisPayload(
                              payloadCtrl.text.trim(),
                            )) {
                              final info =
                                  QrisDynamicConverter.extractMerchantInfo(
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
                            fontSize: 12.5,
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
                                    ? AstralithColors.vibrantGreen
                                        .withOpacity(0.55)
                                    : p.border,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: BorderSide(
                                color: isValidLive
                                    ? AstralithColors.vibrantGreen
                                    : AstralithColors.solarYellowDeep,
                                width: 1.3,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),

                        // Live Detection Status Banner
                        if (detectedInfo != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 9,
                            ),
                            decoration: BoxDecoration(
                              color: AstralithColors.vibrantGreen
                                  .withOpacity(0.12),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: AstralithColors.vibrantGreen
                                    .withOpacity(0.35),
                              ),
                            ),
                            child: Row(
                              children: [
                                AstralithIcon(
                                  AwesomeIcon.tickCircle,
                                  size: 16,
                                  color: p.positiveGreen,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '${detectedInfo.merchantName} · ${detectedInfo.city}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: p.positiveGreen,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )
                        else if (errorMsg != null)
                          Text(
                            errorMsg!,
                            style: const TextStyle(
                              color: AstralithColors.novaCoral,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          )
                        else
                          Text(
                            isId
                                ? 'Tip: Salin teks QRIS statis dari GoPay Merchant, DANA Bisnis, atau m-Banking lalu ketuk Tempel.'
                                : 'Tip: Copy your static EMVCo QRIS text from your merchant app and tap Paste.',
                            style: TextStyle(
                              color: p.inkSecondary,
                              fontSize: 11.5,
                              height: 1.35,
                            ),
                          ),

                        const SizedBox(height: 12),

                        // Optional Custom Label Field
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
                                ? 'Mis. QRIS Freelance / Toko Saya'
                                : 'e.g. Freelance QRIS / My Shop',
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
                                    ? 'Format QRIS tidak valid. Pastikan dimulai dengan 000201.'
                                    : 'Invalid EMVCo QRIS string. Must start with 000201.';
                              });
                              return;
                            }
                            final info =
                                QrisDynamicConverter.extractMerchantInfo(raw);
                            final item = SavedQrisProfile(
                              id: 'qris_${DateTime.now().millisecondsSinceEpoch}',
                              label: labelCtrl.text.trim().isEmpty
                                  ? info.merchantName
                                  : labelCtrl.text.trim(),
                              merchantName: info.merchantName,
                              city: info.city,
                              rawStaticPayload: raw,
                            );
                            final updated = [item, ..._qrisProfiles];
                            await QrVaultService.instance
                                .saveQrisProfiles(updated);
                            if (!mounted) return;
                            setState(() {
                              _qrisProfiles = updated;
                              _selectedQrisId = item.id;
                            });
                            AstralithHaptics.success();
                            if (ctx.mounted) Navigator.of(ctx).pop();
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AstralithColors.solarYellow,
                            foregroundColor: AstralithColors.obsidianBg,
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

  Future<void> _openAddLoyaltySheet(bool isId) async {
    final nameCtrl = TextEditingController();
    final codeCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    String selectedFormat = 'code128';
    Color selectedAccent = AstralithColors.solarYellow;

    const presets = [
      (name: 'Starbucks Rewards', color: Color(0xFF00704A), fmt: 'qr'),
      (name: 'Alfagift Member', color: Color(0xFFE53935), fmt: 'code128'),
      (name: 'Indomaret Poinku', color: Color(0xFF1565C0), fmt: 'code128'),
      (name: 'Shell Go+', color: Color(0xFFFFB300), fmt: 'qr'),
      (name: 'MyPertamina', color: Color(0xFF00897B), fmt: 'qr'),
    ];

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final p = AstralithPalette.of(ctx);
          return Container(
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(28)),
              border: Border(top: BorderSide(color: p.border)),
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
                    Text(
                      isId
                          ? 'Tambah Kartu Member / Loyalty'
                          : 'Add Loyalty Card',
                      style: TextStyle(
                        color: p.ink,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 7,
                      runSpacing: 7,
                      children: presets.map((preset) {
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
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: preset.color.withOpacity(0.16),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: preset.color.withOpacity(0.45),
                              ),
                            ),
                            child: Text(
                              preset.name,
                              style: TextStyle(
                                color: p.ink,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: nameCtrl,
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
                                onTap: () => setSheetState(
                                  () => selectedFormat = fmt.$1,
                                ),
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
                      style: TextStyle(
                        color: p.ink,
                        fontSize: 13,
                      ),
                      decoration: InputDecoration(
                        hintText: isId
                            ? 'Catatan opsional (mis. Gold Tier)'
                            : 'Optional note (e.g. Gold Tier)',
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
                        if (name.isEmpty || code.isEmpty) return;
                        final card = VaultLoyaltyCard(
                          id: 'loy_${DateTime.now().millisecondsSinceEpoch}',
                          name: name,
                          memberCode: code,
                          format: selectedFormat,
                          accentColorValue: selectedAccent.value,
                          note: noteCtrl.text.trim(),
                        );
                        final updated = [card, ..._loyaltyCards];
                        await QrVaultService.instance.saveLoyaltyCards(updated);
                        if (!mounted) return;
                        setState(() => _loyaltyCards = updated);
                        AstralithHaptics.success();
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AstralithColors.solarYellow,
                        foregroundColor: AstralithColors.obsidianBg,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                      child: Text(
                        isId ? 'Simpan Kartu Member' : 'Save Loyalty Card',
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
    final accent = Color(card.accentColorValue);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final p = AstralithPalette.of(ctx);
        return Container(
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(
              top: BorderSide(
                color: p.isDark ? accent.withOpacity(0.55) : p.border,
              ),
            ),
          ),
          padding: const EdgeInsets.fromLTRB(22, 12, 22, 28),
          child: SafeArea(
            top: false,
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
                Text(
                  card.name,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: p.ink,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (card.note.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    card.note,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: p.inkSecondary,
                      fontSize: 12.5,
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: p.border),
                  ),
                  child: Column(
                    children: [
                      BarcodeWidget(
                        barcode: _barcodeForFormat(card.format, card.memberCode),
                        data: card.memberCode,
                        width: card.format == 'qr' ? 200 : double.infinity,
                        height: card.format == 'qr' ? 200 : 96,
                        drawText: card.format != 'qr',
                        errorBuilder: (context, error) => Center(
                          child: Text(
                            card.memberCode,
                            style: const TextStyle(
                              color: Colors.black87,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        style: const TextStyle(
                          color: Colors.black87,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.2,
                        ),
                      ),
                      if (card.format == 'qr') ...[
                        const SizedBox(height: 12),
                        Text(
                          card.memberCode,
                          style: const TextStyle(
                            color: Colors.black87,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.0,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          Clipboard.setData(
                            ClipboardData(text: card.memberCode),
                          );
                          AstralithHaptics.light();
                          Navigator.of(ctx).pop();
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: p.ink,
                          side: BorderSide(color: p.borderStrong),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Text(isId ? 'Salin Kode' : 'Copy Code'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () async {
                          final updated = _loyaltyCards
                              .where((e) => e.id != card.id)
                              .toList();
                          await QrVaultService.instance
                              .saveLoyaltyCards(updated);
                          if (!mounted) return;
                          setState(() => _loyaltyCards = updated);
                          if (ctx.mounted) Navigator.of(ctx).pop();
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AstralithColors.novaCoral,
                          side: BorderSide(
                            color: AstralithColors.novaCoral.withOpacity(0.45),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Text(isId ? 'Hapus' : 'Delete'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    final appState = ref.watch(astralithProvider).valueOrNull;
    final isId = appState?.user.languageCode == 'id';
    final activeQris = _activeQris;
    final amountIdr =
        (ThousandsSeparatorInputFormatter.parse(_amountCtrl.text) ?? 0).round();
    final dynamicPayload = activeQris != null
        ? QrisDynamicConverter.toDynamicQris(
            staticPayload: activeQris.rawStaticPayload,
            amountIdr: amountIdr,
          )
        : '';

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: p.isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: p.bg,
        body: Stack(
          children: [
            if (p.isDark)
              const Positioned.fill(
                child: AmbientAuroraBackdrop(
                  primaryGlow: AstralithColors.mintEmerald,
                  secondaryGlow: AstralithColors.solarYellow,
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
                                'QR & Barcode Vault',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: p.ink,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                isId
                                    ? 'QRIS Dinamis Freelancer & Kartu Member Terenkripsi'
                                    : 'Dynamic QRIS Billing & Encrypted Loyalty Vault',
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
                                : _openAddLoyaltySheet(isId),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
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

                  // Mode Switcher
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: SmoothSegmentedControl(
                      isLightSurface: !p.isDark,
                      labels: [
                        isId ? 'QRIS Dinamis' : 'Dynamic QRIS',
                        isId ? 'Kartu Member' : 'Loyalty Cards',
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
                        ? const Center(
                            child: CircularProgressIndicator(
                              color: AstralithColors.solarYellow,
                            ),
                          )
                        : _tabIndex == 0
                            ? _buildQrisTab(
                                isId: isId,
                                activeQris: activeQris,
                                amountIdr: amountIdr,
                                dynamicPayload: dynamicPayload,
                              )
                            : _buildLoyaltyTab(isId: isId),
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
    required int amountIdr,
    required String dynamicPayload,
  }) {
    final p = AstralithPalette.of(context);
    if (activeQris == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: AstralithColors.solarYellow.withOpacity(0.16),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: const AstralithIcon(
                  AwesomeIcon.receipt,
                  size: 30,
                  color: AstralithColors.solarYellowDeep,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                isId
                    ? 'Ubah QRIS Statis Jadi Dinamis'
                    : 'Static-to-Dynamic QRIS Converter',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: p.ink,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                isId
                    ? 'Simpan QRIS statismu sekali, lalu ketik nominal tagihan klien — Astralith otomatis membentuk QRIS Dinamis valid ber-CRC16 siap dibayar.'
                    : 'Save your static QRIS once, enter any invoice amount, and generate a valid CRC-16 dynamic QRIS instantly.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: p.inkSecondary,
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () => _openAddQrisSheet(isId),
                style: ElevatedButton.styleFrom(
                  backgroundColor: p.pillActiveBg,
                  foregroundColor: p.pillActiveInk,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 13,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                child: Text(
                  isId ? '+ Tambah QRIS Pertama' : '+ Add First QRIS',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final amtFormatted = amountIdr > 0
        ? CurrencyFormatter.formatInline(
            amountIdr.toDouble(),
            currency: 'IDR',
            languageCode: isId ? 'id' : 'en',
          )
        : (isId ? 'QRIS Statis (Tanpa Nominal)' : 'Static QRIS (Open Amount)');

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 30),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final qrSize = (constraints.maxWidth * 0.56).clamp(164.0, 215.0);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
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
                    onTap: () => setState(() => _selectedQrisId = prof.id),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: selected ? p.pillActiveBg : p.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: selected ? Colors.transparent : p.border,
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

          // Nominal Input + Optional Note
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: p.border),
              boxShadow: p.cardShadow,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isId ? 'Nominal Tagihan Dinamis (Rp)' : 'Invoice Amount (IDR)',
                  style: TextStyle(
                    color: p.inkSecondary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _amountCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: const [
                    ThousandsSeparatorInputFormatter(allowDecimal: false),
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
                    hintText: '0',
                    hintStyle: TextStyle(color: p.inkTertiary),
                    filled: true,
                    fillColor: p.surfaceElevated,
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
                TextField(
                  controller: _invoiceNoteCtrl,
                  onChanged: (_) => setState(() {}),
                  style: TextStyle(
                    color: p.ink,
                    fontSize: 13,
                  ),
                  decoration: InputDecoration(
                    hintText: isId
                        ? 'Keterangan tagihan (opsional, mis. Invoice Desain)'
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
          ),

          const SizedBox(height: 14),

          // Shareable Dynamic QRIS Poster Card
          RepaintBoundary(
            key: _qrisPosterKey,
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF1D1F2E), Color(0xFF101119)],
                ),
                borderRadius: BorderRadius.circular(26),
                border: Border.all(
                  color: AstralithColors.solarYellow.withOpacity(0.35),
                ),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Text(
                        'QRIS DINAMIS',
                        style: TextStyle(
                          color: AstralithColors.solarYellow,
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.6,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: (amountIdr > 0
                                  ? AstralithColors.vibrantGreen
                                  : AstralithColors.skyCyan)
                              .withOpacity(0.16),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          amountIdr > 0
                              ? (isId ? 'NOMINAL OTOMATIS' : 'EXACT AMOUNT')
                              : (isId ? 'STATIS' : 'STATIC'),
                          style: TextStyle(
                            color: amountIdr > 0
                                ? AstralithColors.vibrantGreen
                                : AstralithColors.skyCyan,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    activeQris.merchantName,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AstralithColors.pureWhite,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    activeQris.city,
                    style: const TextStyle(
                      color: AstralithColors.mutedDarkText,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: BarcodeWidget(
                      barcode: Barcode.qrCode(
                        errorCorrectLevel: BarcodeQRCorrectionLevel.medium,
                      ),
                      data: dynamicPayload,
                      width: qrSize,
                      height: qrSize,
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
                  ),
                  const SizedBox(height: 14),
                  Text(
                    amtFormatted,
                    style: AstralithTheme.numericStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: AstralithColors.solarYellow,
                    ),
                  ),
                  if (_invoiceNoteCtrl.text.trim().isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      _invoiceNoteCtrl.text.trim(),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AstralithColors.mutedDarkText,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Text(
                    'ASTRALITH GLASS WALLET · EMVCO CRC-16',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.35),
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.1,
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 14),

          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: _sharingPoster
                      ? null
                      : () => _shareQrisInvoicePng(activeQris, amountIdr, isId),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AstralithColors.solarYellow,
                    foregroundColor: AstralithColors.obsidianBg,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      _sharingPoster
                          ? (isId ? 'Membuat PNG...' : 'Exporting...')
                          : (isId ? 'Bagikan Gambar QRIS' : 'Share QRIS Image'),
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Tooltip(
                message: isId ? 'Salin Payload QRIS' : 'Copy QRIS Payload',
                child: Material(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(16),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: dynamicPayload));
                      AstralithHaptics.light();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          behavior: SnackBarBehavior.floating,
                          duration: const Duration(seconds: 2),
                          content: Text(
                            isId
                                ? 'Kode QRIS disalin ke clipboard'
                                : 'QRIS payload copied',
                          ),
                        ),
                      );
                    },
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: p.border),
                      ),
                      alignment: Alignment.center,
                      child: AstralithIcon(
                        AwesomeIcon.note,
                        size: 18,
                        color: p.ink,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Tooltip(
                message: isId ? 'Hapus QRIS' : 'Delete QRIS',
                child: Material(
                  color: AstralithColors.novaCoral.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(16),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () async {
                      final updated = _qrisProfiles
                          .where((e) => e.id != activeQris.id)
                          .toList();
                      await QrVaultService.instance.saveQrisProfiles(updated);
                      if (!mounted) return;
                      setState(() {
                        _qrisProfiles = updated;
                        _selectedQrisId =
                            updated.isNotEmpty ? updated.first.id : null;
                      });
                    },
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: AstralithColors.novaCoral.withOpacity(0.35),
                        ),
                      ),
                      alignment: Alignment.center,
                      child: const AstralithIcon(
                        AwesomeIcon.trash,
                        size: 18,
                        color: AstralithColors.novaCoral,
                      ),
                    ),
                  ),
                ),
              ),
            ],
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
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: AstralithColors.skyCyan.withOpacity(0.14),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: const AstralithIcon(
                  AwesomeIcon.cards,
                  size: 30,
                  color: AstralithColors.skyCyan,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                isId ? 'Vault Kartu Member & Loyalty' : 'Loyalty Card Vault',
                style: TextStyle(
                  color: p.ink,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                isId
                    ? 'Simpan barcode & QR kartu Starbucks, Alfagift, Indomaret Poinku, Shell Go+, atau kartu gym agar siap scan di kasir dalam 1 ketukan.'
                    : 'Store your Starbucks, supermarket, fuel, and gym membership barcodes & QR codes for instant checkout scanning.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: p.inkSecondary,
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () => _openAddLoyaltySheet(isId),
                style: ElevatedButton.styleFrom(
                  backgroundColor: p.pillActiveBg,
                  foregroundColor: p.pillActiveInk,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 13,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                child: Text(
                  isId ? '+ Tambah Kartu Member' : '+ Add Loyalty Card',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 30),
      itemCount: _loyaltyCards.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, idx) {
        final card = _loyaltyCards[idx];
        final accent = Color(card.accentColorValue);
        return Material(
          color: p.surface,
          borderRadius: BorderRadius.circular(22),
          child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: () => _openLoyaltyScannerModal(card, isId),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: p.isDark ? accent.withOpacity(0.35) : p.border,
                ),
                boxShadow: p.cardShadow,
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: accent.withOpacity(0.18),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    alignment: Alignment.center,
                    child: AstralithIcon(
                      AwesomeIcon.cards,
                      size: 21,
                      color: accent,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          card.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: p.ink,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          card.memberCode,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: p.inkSecondary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: p.surfaceElevated,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      card.format.toUpperCase(),
                      style: TextStyle(
                        color: p.ink,
                        fontSize: 10,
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
    );
  }
}
