import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/theme/astralith_colors.dart';
import '../../core/theme/astralith_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/haptics.dart';
import '../../core/utils/thousands_input_formatter.dart';
import '../../core/utils/wallet_brand_registry.dart';
import '../../core/widgets/astralith_icon.dart';
import '../../core/widgets/wallet_brand_badge.dart';
import '../../data/models/transaction_record.dart';
import '../../services/receipt_scanner_service.dart';
import '../../state/astralith_providers.dart';
import '../split_bill/split_bill_screen.dart';
import 'in_app_receipt_camera_screen.dart';

/// Offline On-Device OCR Receipt Scanner Bottom Sheet (v2.1.6)
/// Supports long multi-item receipts, candidate total quick-picks, and responsive layouts.
class ReceiptScannerSheet extends ConsumerStatefulWidget {
  const ReceiptScannerSheet({
    super.key,
    this.initialImagePath,
  });

  final String? initialImagePath;

  @override
  ConsumerState<ReceiptScannerSheet> createState() =>
      _ReceiptScannerSheetState();
}

class _ReceiptScannerSheetState extends ConsumerState<ReceiptScannerSheet> {
  final _scanner = ReceiptScannerService();
  final _picker = ImagePicker();
  final _merchantCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  bool _isScanning = false;
  bool _hasScanned = false;
  bool _showRawText = false;
  String _rawOcrText = '';
  List<double> _candidateTotals = const [];
  int _detectedItemCount = 0;
  String _category = 'Food & Dining';
  String? _selectedCardId;
  String? _errorMsg;
  String? _hintMsg;

  static const _categories = [
    'Food & Dining',
    'Transport',
    'Shopping',
    'Utilities',
    'Tech & Gear',
    'Health',
    'Subscriptions',
    'General',
  ];

  @override
  void initState() {
    super.initState();
    final state = ref.read(astralithProvider).valueOrNull;
    if (state != null && state.cards.isNotEmpty) {
      final preferred = state.cards.firstWhere(
        (c) => !c.isFrozen && c.isActive,
        orElse: () => state.cards.first,
      );
      _selectedCardId = preferred.id;
    }
    if (widget.initialImagePath != null &&
        widget.initialImagePath!.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scanImagePath(widget.initialImagePath!);
      });
    }
  }

  @override
  void dispose() {
    _merchantCtrl.dispose();
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _openInAppCamera() async {
    if (_isScanning) return;
    AstralithHaptics.light();
    final lang =
        ref.read(astralithProvider).valueOrNull?.user.languageCode ?? 'id';
    final capturedPath = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => InAppReceiptCameraScreen(languageCode: lang),
      ),
    );
    if (capturedPath != null && capturedPath.isNotEmpty && mounted) {
      await _scanImagePath(capturedPath);
    }
  }

  Future<void> _scanFrom(ImageSource source) async {
    if (_isScanning) return;
    if (source == ImageSource.camera) {
      await _openInAppCamera();
      return;
    }
    setState(() {
      _isScanning = true;
      _errorMsg = null;
      _hintMsg = null;
    });

    try {
      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 96,
        maxWidth: 2400,
      );
      if (picked == null) {
        if (mounted) setState(() => _isScanning = false);
        return;
      }
      await _scanImagePath(picked.path);
    } catch (e) {
      if (!mounted) return;
      AstralithHaptics.error();
      setState(() {
        _isScanning = false;
        _errorMsg = '$e';
      });
    }
  }

  Future<void> _scanImagePath(String path) async {
    if (!mounted) return;
    setState(() {
      _isScanning = true;
      _errorMsg = null;
      _hintMsg = null;
    });

    try {
      final parsed = await _scanner.scanImageFile(path);
      if (!mounted) return;
      final state = ref.read(astralithProvider).valueOrNull;
      final isId = state?.user.languageCode == 'id';
      final isIdr = state?.displayCurrency == 'IDR';
      AstralithHaptics.success();

      setState(() {
        _isScanning = false;
        _hasScanned = true;
        _rawOcrText = parsed.rawText;
        _candidateTotals = parsed.candidateTotals;
        _detectedItemCount = parsed.detectedItemCount;
        _merchantCtrl.text = parsed.merchantName;
        _category = _categories.contains(parsed.category)
            ? parsed.category
            : 'General';
        if (parsed.totalAmount != null && parsed.totalAmount! > 0) {
          _amountCtrl.text = ThousandsSeparatorInputFormatter.formatInitial(
            parsed.totalAmount!,
            isIdr: isIdr,
          );
          _hintMsg = null;
        } else {
          _amountCtrl.text = '';
          _hintMsg = isId
              ? 'Total struk belum terbaca otomatis. Ketik nominal atau cek teks hasil scan di bawah.'
              : 'Total was not auto-detected. Enter the amount or inspect scanned text below.';
        }
      });
    } catch (e) {
      if (!mounted) return;
      AstralithHaptics.error();
      setState(() {
        _isScanning = false;
        _errorMsg = '$e';
      });
    }
  }

  Future<void> _saveExpense() async {
    final state = ref.read(astralithProvider).valueOrNull;
    if (state == null || _selectedCardId == null) return;
    final isId = state.user.languageCode == 'id';

    final amount = ThousandsSeparatorInputFormatter.parse(_amountCtrl.text) ?? 0;
    final merchant = _merchantCtrl.text.trim();
    if (merchant.isEmpty || amount <= 0) {
      AstralithHaptics.error();
      setState(() {
        _errorMsg = isId
            ? 'Masukkan nama toko dan nominal yang valid.'
            : 'Please enter a valid merchant name and amount.';
      });
      return;
    }

    final card = state.cardsById[_selectedCardId];
    if (card != null && card.isFrozen) {
      AstralithHaptics.error();
      setState(() {
        _errorMsg = isId
            ? 'Kartu yang dipilih sedang dibekukan.'
            : 'Selected wallet card is currently frozen.';
      });
      return;
    }

    await ref.read(astralithProvider.notifier).commitTransaction(
          sourceCardId: _selectedCardId!,
          amountInDisplayCurrency: amount,
          type: TransactionType.expense,
          merchantName: merchant,
          category: _category,
          note: _noteCtrl.text.trim().isEmpty
              ? (isId
                  ? (_detectedItemCount > 1
                      ? 'Scan struk ($_detectedItemCount item)'
                      : 'Hasil scan struk')
                  : (_detectedItemCount > 1
                      ? 'Scanned receipt ($_detectedItemCount items)'
                      : 'Scanned receipt'))
              : _noteCtrl.text.trim(),
        );

    if (!mounted) return;
    AstralithHaptics.success();
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(astralithProvider).valueOrNull;
    if (state == null) return const SizedBox.shrink();
    final s = state.strings;
    final isId = state.user.languageCode == 'id';
    final isIdr = state.displayCurrency == 'IDR';
    final sym = CurrencyFormatter.compactSymbolFor(state.displayCurrency);
    final screenHeight = MediaQuery.sizeOf(context).height;

    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: screenHeight * 0.90,
          maxWidth: 520,
        ),
        child: Container(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF17171D), Color(0xFF0F0F13)],
            ),
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(AstralithTheme.sheetRadius),
            ),
            border: Border(
              top: BorderSide(color: Colors.white.withOpacity(0.14)),
            ),
          ),
          child: SafeArea(
            top: false,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxWidth < 360;
                final hPad = compact ? 16.0 : 20.0;

                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Pinned Header
                    Padding(
                      padding: EdgeInsets.fromLTRB(hPad, 12, hPad - 4, 12),
                      child: Column(
                        children: [
                          Container(
                            width: 40,
                            height: 4,
                            decoration: BoxDecoration(
                              color: Colors.white24,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Container(
                                width: compact ? 38 : 42,
                                height: compact ? 38 : 42,
                                decoration: BoxDecoration(
                                  color: AstralithColors.solarYellow
                                      .withOpacity(0.16),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: AstralithColors.solarYellow
                                        .withOpacity(0.28),
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: const AstralithIcon(
                                  AwesomeIcon.receipt,
                                  size: 20,
                                  color: AstralithColors.solarYellow,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      s.scanReceipt,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: AstralithColors.pureWhite,
                                        fontSize: compact ? 16.5 : 18,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    Text(
                                      s.scanReceiptSubtitle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: AstralithColors.mutedDarkText,
                                        fontSize: 11.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Material(
                                color: Colors.white.withOpacity(0.07),
                                shape: const CircleBorder(),
                                child: InkWell(
                                  customBorder: const CircleBorder(),
                                  onTap: () {
                                    AstralithHaptics.light();
                                    Navigator.of(context).pop();
                                  },
                                  child: const SizedBox(
                                    width: 36,
                                    height: 36,
                                    child: Center(
                                      child: AstralithIcon(
                                        AwesomeIcon.closeCircle,
                                        size: 19,
                                        color: AstralithColors.mutedDarkText,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    Divider(height: 1, color: Colors.white.withOpacity(0.07)),

                    Flexible(
                      child: SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        padding: EdgeInsets.fromLTRB(
                          hPad,
                          14,
                          hPad,
                          MediaQuery.viewInsetsOf(context).bottom + 24,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Source buttons: Camera / Gallery (FittedBox safe)
                            Row(
                              children: [
                                Expanded(
                                  child: ElevatedButton(
                                    onPressed: _isScanning
                                        ? null
                                        : () => _scanFrom(ImageSource.camera),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor:
                                          AstralithColors.pureWhite,
                                      foregroundColor:
                                          AstralithColors.obsidianBg,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 13,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                    ),
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const AstralithIcon(
                                            AwesomeIcon.sparkle,
                                            size: 16,
                                            color: AstralithColors.obsidianBg,
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            s.takePhoto,
                                            maxLines: 1,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: _isScanning
                                        ? null
                                        : () => _scanFrom(ImageSource.gallery),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor:
                                          AstralithColors.pureWhite,
                                      side: BorderSide(
                                        color: Colors.white.withOpacity(0.18),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 13,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                    ),
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const AstralithIcon(
                                            AwesomeIcon.exportDoc,
                                            size: 16,
                                            color: AstralithColors.pureWhite,
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            s.chooseFromGallery,
                                            maxLines: 1,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),

                            if (_isScanning) ...[
                              const SizedBox(height: 22),
                              const Center(
                                child: CircularProgressIndicator(
                                  color: AstralithColors.solarYellow,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                s.scanningReceipt,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: AstralithColors.mutedDarkText,
                                  fontSize: 13,
                                ),
                              ),
                            ],

                            if (_hintMsg != null) ...[
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.all(11),
                                decoration: BoxDecoration(
                                  color: AstralithColors.solarYellow
                                      .withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: AstralithColors.solarYellow
                                        .withOpacity(0.32),
                                  ),
                                ),
                                child: Text(
                                  _hintMsg!,
                                  style: const TextStyle(
                                    color: AstralithColors.solarYellow,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],

                            if (_errorMsg != null) ...[
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.all(11),
                                decoration: BoxDecoration(
                                  color: AstralithColors.errorRed
                                      .withOpacity(0.14),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: AstralithColors.errorRed
                                        .withOpacity(0.35),
                                  ),
                                ),
                                child: Text(
                                  _errorMsg!,
                                  style: const TextStyle(
                                    color: AstralithColors.errorRed,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],

                            if (_hasScanned && !_isScanning) ...[
                              const SizedBox(height: 16),
                              if (_detectedItemCount > 0)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AstralithColors.vibrantGreen
                                              .withOpacity(0.14),
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          border: Border.all(
                                            color: AstralithColors.vibrantGreen
                                                .withOpacity(0.32),
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const AstralithIcon(
                                              AwesomeIcon.tickCircle,
                                              size: 13,
                                              color:
                                                  AstralithColors.vibrantGreen,
                                            ),
                                            const SizedBox(width: 5),
                                            Text(
                                              isId
                                                  ? '$_detectedItemCount item terdeteksi'
                                                  : '$_detectedItemCount items detected',
                                              style: const TextStyle(
                                                color: AstralithColors
                                                    .vibrantGreen,
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              _field(
                                controller: _merchantCtrl,
                                label: isId
                                    ? 'Nama Toko / Merchant'
                                    : 'Merchant Name',
                              ),
                              const SizedBox(height: 10),
                              _field(
                                controller: _amountCtrl,
                                label:
                                    '${isId ? 'Total' : 'Total Amount'} ($sym)',
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                formatters: const [
                                  ThousandsSeparatorInputFormatter(),
                                ],
                              ),
                              if (_candidateTotals.length > 1) ...[
                                const SizedBox(height: 8),
                                Text(
                                  isId
                                      ? 'Nominal lain yang terbaca (ketuk untuk pilih):'
                                      : 'Other detected amounts (tap to pick):',
                                  style: const TextStyle(
                                    color: AstralithColors.mutedDarkText,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 7,
                                  runSpacing: 7,
                                  children: _candidateTotals.map((val) {
                                    final formatted =
                                        CurrencyFormatter.formatInline(
                                      val,
                                      currency: state.displayCurrency,
                                      languageCode: state.user.languageCode,
                                      compact: true,
                                    );
                                    return GestureDetector(
                                      onTap: () {
                                        AstralithHaptics.light();
                                        setState(() {
                                          _errorMsg = null;
                                          _hintMsg = null;
                                          _amountCtrl.text =
                                              ThousandsSeparatorInputFormatter
                                                  .formatInitial(
                                            val,
                                            isIdr: isIdr,
                                          );
                                        });
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withOpacity(0.07),
                                          borderRadius:
                                              BorderRadius.circular(11),
                                          border: Border.all(
                                            color:
                                                Colors.white.withOpacity(0.14),
                                          ),
                                        ),
                                        child: Text(
                                          formatted,
                                          style: AstralithTheme.numericStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: AstralithColors.pureWhite,
                                          ),
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ],
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AstralithColors.glassFill,
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: DropdownButtonHideUnderline(
                                        child: DropdownButton<String>(
                                          isExpanded: true,
                                          value: _category,
                                          dropdownColor:
                                              const Color(0xFF222228),
                                          style: const TextStyle(
                                            color: AstralithColors.pureWhite,
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                          items: _categories
                                              .map(
                                                (c) => DropdownMenuItem(
                                                  value: c,
                                                  child: Text(
                                                    s.categoryLabel(c),
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                              )
                                              .toList(),
                                          onChanged: (v) {
                                            if (v != null) {
                                              setState(() => _category = v);
                                            }
                                          },
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AstralithColors.glassFill,
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: DropdownButtonHideUnderline(
                                        child: DropdownButton<String>(
                                          isExpanded: true,
                                          value: _selectedCardId,
                                          dropdownColor:
                                              const Color(0xFF222228),
                                          style: const TextStyle(
                                            color: AstralithColors.pureWhite,
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                          items: state.cards.map((c) {
                                            final brand =
                                                WalletBrandRegistry.match(
                                              c.label,
                                            );
                                            return DropdownMenuItem(
                                              value: c.id,
                                              child: Row(
                                                children: [
                                                  if (brand != null)
                                                    WalletBrandBadge(
                                                      brand: brand,
                                                      size: 18,
                                                      onColoredSurface: false,
                                                    )
                                                  else
                                                    Container(
                                                      width: 10,
                                                      height: 10,
                                                      decoration: BoxDecoration(
                                                        color:
                                                            c.colorTheme.primary,
                                                        shape: BoxShape.circle,
                                                      ),
                                                    ),
                                                  const SizedBox(width: 7),
                                                  Expanded(
                                                    child: Text(
                                                      c.label,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            );
                                          }).toList(),
                                          onChanged: (v) {
                                            if (v != null) {
                                              setState(
                                                () => _selectedCardId = v,
                                              );
                                            }
                                          },
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              _field(
                                controller: _noteCtrl,
                                label: isId
                                    ? 'Catatan (opsional)'
                                    : 'Note (optional)',
                              ),
                              if (_rawOcrText.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                TextButton(
                                  onPressed: () => setState(
                                    () => _showRawText = !_showRawText,
                                  ),
                                  child: Text(
                                    _showRawText
                                        ? (isId
                                            ? 'Sembunyikan teks struk'
                                            : 'Hide raw OCR text')
                                        : (isId
                                            ? 'Lihat teks hasil scan'
                                            : 'View scanned text'),
                                    style: const TextStyle(
                                      color: AstralithColors.skyCyan,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ),
                                if (_showRawText)
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    constraints:
                                        const BoxConstraints(maxHeight: 150),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withOpacity(0.35),
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: SingleChildScrollView(
                                      child: Text(
                                        _rawOcrText,
                                        style: const TextStyle(
                                          color: AstralithColors.mutedDarkText,
                                          fontSize: 11.5,
                                          fontFamily: 'monospace',
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                              const SizedBox(height: 14),
                              Row(
                                children: [
                                  Expanded(
                                    flex: 3,
                                    child: ElevatedButton(
                                      onPressed: _saveExpense,
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor:
                                            AstralithColors.vibrantGreen,
                                        foregroundColor:
                                            AstralithColors.obsidianBg,
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 15,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(18),
                                        ),
                                      ),
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          isId
                                              ? 'Simpan Pengeluaran'
                                              : 'Save Expense',
                                          maxLines: 1,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 14.5,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    flex: 2,
                                    child: OutlinedButton(
                                      onPressed: () {
                                        AstralithHaptics.light();
                                        final parsedAmt =
                                            ThousandsSeparatorInputFormatter
                                                    .parse(_amountCtrl.text) ??
                                                0;
                                        final title = _merchantCtrl.text.trim();
                                        Navigator.of(context).pop();
                                        Navigator.of(context).push(
                                          MaterialPageRoute<void>(
                                            builder: (_) => SplitBillScreen(
                                              initialTitle: title.isEmpty
                                                  ? null
                                                  : title,
                                              initialAmount: parsedAmt > 0
                                                  ? parsedAmt
                                                  : null,
                                            ),
                                          ),
                                        );
                                      },
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor:
                                            AstralithColors.solarYellow,
                                        side: BorderSide(
                                          color: AstralithColors.solarYellow
                                              .withOpacity(0.55),
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 15,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(18),
                                        ),
                                      ),
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          isId ? 'Patungan' : 'Split',
                                          maxLines: 1,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 14.5,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    TextInputType? keyboardType,
    List<ThousandsSeparatorInputFormatter>? formatters,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      inputFormatters: formatters,
      style: const TextStyle(
        color: AstralithColors.pureWhite,
        fontSize: 14.5,
        fontWeight: FontWeight.w600,
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(
          color: AstralithColors.mutedDarkText,
          fontSize: 13,
        ),
        filled: true,
        fillColor: AstralithColors.glassFill,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}
