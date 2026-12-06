import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/theme/astralith_colors.dart';
import '../../core/theme/astralith_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/haptics.dart';
import '../../core/utils/thousands_input_formatter.dart';
import '../../core/widgets/astralith_icon.dart';
import '../../data/models/transaction_record.dart';
import '../../services/receipt_scanner_service.dart';
import '../../state/astralith_providers.dart';

/// Offline On-Device OCR Receipt Scanner Bottom Sheet (v2.0.0)
class ReceiptScannerSheet extends ConsumerStatefulWidget {
  const ReceiptScannerSheet({super.key});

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
  String _category = 'Food & Dining';
  String? _selectedCardId;
  String? _errorMsg;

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
  }

  @override
  void dispose() {
    _merchantCtrl.dispose();
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _scanFrom(ImageSource source) async {
    if (_isScanning) return;
    setState(() {
      _isScanning = true;
      _errorMsg = null;
    });

    try {
      final picked = await _picker.pickImage(
        source: source,
        imageQuality: 92,
        maxWidth: 1800,
      );
      if (picked == null) {
        if (mounted) setState(() => _isScanning = false);
        return;
      }

      final parsed = await _scanner.scanImageFile(picked.path);
      if (!mounted) return;
      AstralithHaptics.success();

      setState(() {
        _isScanning = false;
        _hasScanned = true;
        _rawOcrText = parsed.rawText;
        _merchantCtrl.text = parsed.merchantName;
        _category = _categories.contains(parsed.category)
            ? parsed.category
            : 'General';
        if (parsed.totalAmount != null && parsed.totalAmount! > 0) {
          final isWhole =
              (parsed.totalAmount! - parsed.totalAmount!.truncateToDouble())
                      .abs() <
                  0.005;
          _amountCtrl.text = isWhole
              ? ThousandsInputFormatter.formatDigits(
                  parsed.totalAmount!.round().toString(),
                )
              : parsed.totalAmount!.toStringAsFixed(2);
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

    final amount = ThousandsInputFormatter.parse(_amountCtrl.text);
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
              ? (isId ? 'Hasil scan struk' : 'Scanned receipt')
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
    final sym = CurrencyFormatter.compactSymbolFor(state.displayCurrency);

    return Container(
      decoration: const BoxDecoration(
        color: AstralithColors.charcoalBg,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AstralithTheme.sheetRadius),
        ),
      ),
      padding: EdgeInsets.fromLTRB(
        22,
        14,
        22,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AstralithColors.solarYellow.withOpacity(0.16),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  alignment: Alignment.center,
                  child: const AstralithIcon(
                    AwesomeIcon.receipt,
                    size: 21,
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
                        style: const TextStyle(
                          color: AstralithColors.pureWhite,
                          fontSize: 18.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        s.scanReceiptSubtitle,
                        style: const TextStyle(
                          color: AstralithColors.mutedDarkText,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Source buttons: Camera / Gallery
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _isScanning
                        ? null
                        : () => _scanFrom(ImageSource.camera),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AstralithColors.pureWhite,
                      foregroundColor: AstralithColors.obsidianBg,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    icon: const AstralithIcon(
                      AwesomeIcon.sparkle,
                      size: 17,
                      color: AstralithColors.obsidianBg,
                    ),
                    label: Text(
                      s.takePhoto,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isScanning
                        ? null
                        : () => _scanFrom(ImageSource.gallery),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AstralithColors.pureWhite,
                      side: BorderSide(color: Colors.white.withOpacity(0.18)),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    icon: const AstralithIcon(
                      AwesomeIcon.exportDoc,
                      size: 17,
                      color: AstralithColors.pureWhite,
                    ),
                    label: Text(
                      s.chooseFromGallery,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
              ],
            ),

            if (_isScanning) ...[
              const SizedBox(height: 20),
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

            if (_errorMsg != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: AstralithColors.errorRed.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(14),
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
              const SizedBox(height: 18),
              _field(
                controller: _merchantCtrl,
                label: isId ? 'Nama Toko / Merchant' : 'Merchant Name',
              ),
              const SizedBox(height: 10),
              _field(
                controller: _amountCtrl,
                label: '${isId ? 'Total' : 'Total Amount'} ($sym)',
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                formatters: [ThousandsInputFormatter()],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: AstralithColors.glassFill,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          isExpanded: true,
                          value: _category,
                          dropdownColor: const Color(0xFF222228),
                          style: const TextStyle(
                            color: AstralithColors.pureWhite,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                          items: _categories
                              .map(
                                (c) => DropdownMenuItem(
                                  value: c,
                                  child: Text(c),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _category = v);
                          },
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: AstralithColors.glassFill,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          isExpanded: true,
                          value: _selectedCardId,
                          dropdownColor: const Color(0xFF222228),
                          style: const TextStyle(
                            color: AstralithColors.pureWhite,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                          items: state.cards
                              .map(
                                (c) => DropdownMenuItem(
                                  value: c.id,
                                  child: Text(
                                    c.label,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _selectedCardId = v);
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
                label: isId ? 'Catatan (opsional)' : 'Note (optional)',
              ),
              if (_rawOcrText.isNotEmpty) ...[
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () =>
                      setState(() => _showRawText = !_showRawText),
                  child: Text(
                    _showRawText
                        ? (isId ? 'Sembunyikan teks struk' : 'Hide raw OCR text')
                        : (isId ? 'Lihat teks hasil scan' : 'View scanned text'),
                    style: const TextStyle(
                      color: AstralithColors.skyCyan,
                      fontSize: 12.5,
                    ),
                  ),
                ),
                if (_showRawText)
                  Container(
                    padding: const EdgeInsets.all(12),
                    constraints: const BoxConstraints(maxHeight: 140),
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
              ElevatedButton(
                onPressed: _saveExpense,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AstralithColors.vibrantGreen,
                  foregroundColor: AstralithColors.obsidianBg,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                child: Text(
                  isId ? 'Simpan Pengeluaran' : 'Save Expense',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    TextInputType? keyboardType,
    List<ThousandsInputFormatter>? formatters,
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
        labelStyle: const TextStyle(color: AstralithColors.mutedDarkText),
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
