import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/astralith_colors.dart';
import '../../../core/theme/astralith_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/utils/thousands_input_formatter.dart';
import '../../../core/utils/wallet_brand_registry.dart';
import '../../../core/widgets/astralith_icon.dart';
import '../../../core/widgets/wallet_brand_badge.dart';
import '../../../data/models/transaction_record.dart';
import '../../../data/models/wallet_card.dart';
import '../../../services/nfc_wallet_service.dart';
import '../../../state/astralith_providers.dart';

/// Central dispatcher that executes the Glass Wallet NFC Auto-Tracking PRD User Flow:
/// 1. New Card -> Quick Registration Bottom Sheet (auto bank & initial balance)
/// 2. New Balance < Old Balance -> Expense Quick-Action Sheet with 5-second auto-save
/// 3. New Balance > Old Balance -> Top-Up Detected Sheet
/// 4. Balance Equal -> Sleek Glass Verified Toast ("Saldo terverifikasi: Rp XX.XXX")
Future<void> handleNfcCardTap({
  required BuildContext context,
  required WidgetRef ref,
  required NfcScannedCard scanned,
  VoidCallback? onCardFocused,
}) async {
  final appState = ref.read(astralithProvider).valueOrNull;
  if (appState == null || !context.mounted) return;
  final isId = appState.user.languageCode == 'id';

  AstralithHaptics.medium();

  final link = await NfcWalletService.instance.findByUid(scanned.uid);
  final linkedCard =
      link != null ? appState.cardsById[link.walletCardId] : null;

  if (!context.mounted) return;

  // Case 1: Kartu Baru (Belum Terdaftar)
  if (link == null || linkedCard == null) {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => NfcRegisterCardSheet(
        scanned: scanned,
        isId: isId,
        onRegistered: onCardFocused,
      ),
    );
    return;
  }

  onCardFocused?.call();

  // If hardware blocked raw APDU balance, let user enter current card balance for diff tracking
  int newBalanceIdr = scanned.balanceIdr;
  if (!scanned.balanceReadable || newBalanceIdr < 0) {
    final entered = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _NfcManualBalanceInputSheet(
        card: linkedCard,
        lastBalanceIdr: link.lastBalanceIdr,
        isId: isId,
      ),
    );
    if (entered == null || !context.mounted) return;
    newBalanceIdr = entered;
  }

  final oldBalanceIdr = link.lastBalanceIdr;
  final diffIdr = newBalanceIdr - oldBalanceIdr;

  // Case 4: Saldo Sama -> Subtle Verified Toast
  if (diffIdr == 0) {
    final formatted = CurrencyFormatter.formatInline(
      newBalanceIdr.toDouble(),
      currency: 'IDR',
      languageCode: appState.user.languageCode,
    );
    AstralithHaptics.success();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF1A1B24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: AstralithColors.vibrantGreen.withOpacity(0.45),
          ),
        ),
        content: Row(
          children: [
            const AstralithIcon(
              AwesomeIcon.tickCircle,
              size: 18,
              color: AstralithColors.vibrantGreen,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                isId
                    ? 'Saldo ${linkedCard.label} terverifikasi: $formatted'
                    : '${linkedCard.label} verified: $formatted',
                style: const TextStyle(
                  color: AstralithColors.pureWhite,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    return;
  }

  // Case 2: Saldo Baru < Saldo Lama (Pengeluaran + 5-Second Auto-Save)
  if (diffIdr < 0) {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => NfcExpenseAutoSaveSheet(
        card: linkedCard,
        link: link,
        oldBalanceIdr: oldBalanceIdr,
        newBalanceIdr: newBalanceIdr,
        spentIdr: diffIdr.abs(),
        isId: isId,
      ),
    );
    return;
  }

  // Case 3: Saldo Baru > Saldo Lama (Top-Up Terdeteksi)
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => NfcTopUpDetectedSheet(
      card: linkedCard,
      link: link,
      oldBalanceIdr: oldBalanceIdr,
      newBalanceIdr: newBalanceIdr,
      topUpIdr: diffIdr,
      isId: isId,
    ),
  );
}

/// Quick Registration Sheet for a Newly Tapped Physical e-Money / NFC Card.
class NfcRegisterCardSheet extends ConsumerStatefulWidget {
  const NfcRegisterCardSheet({
    super.key,
    required this.scanned,
    required this.isId,
    this.onRegistered,
  });

  final NfcScannedCard scanned;
  final bool isId;
  final VoidCallback? onRegistered;

  @override
  ConsumerState<NfcRegisterCardSheet> createState() =>
      _NfcRegisterCardSheetState();
}

class _NfcRegisterCardSheetState extends ConsumerState<NfcRegisterCardSheet> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _balCtrl;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.scanned.brand);
    _balCtrl = TextEditingController(
      text: widget.scanned.balanceReadable && widget.scanned.balanceIdr >= 0
          ? ThousandsSeparatorInputFormatter.formatInitial(
              widget.scanned.balanceIdr.toDouble(),
              isIdr: true,
            )
          : '',
    );
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _balCtrl.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (_saving) return;
    final state = ref.read(astralithProvider).valueOrNull;
    if (state == null) return;

    final label = _nameCtrl.text.trim().isEmpty
        ? widget.scanned.brand
        : _nameCtrl.text.trim();
    final balIdr =
        (ThousandsSeparatorInputFormatter.parse(_balCtrl.text) ?? 0).round();

    setState(() => _saving = true);
    AstralithHaptics.medium();

    final beforeIds = state.cards.map((c) => c.id).toSet();
    final initialInDisplay = CurrencyFormatter.convert(
      amount: balIdr.toDouble(),
      fromCurrency: 'IDR',
      toCurrency: state.displayCurrency,
    );

    await ref.read(astralithProvider.notifier).addCard(
          label: label,
          lastFour: widget.scanned.lastFourDigits,
          colorTheme: NfcWalletService.themeForBrand(widget.scanned.brandKey),
          initialBalanceDisplayCurrency: initialInDisplay,
        );

    final afterCards = ref.read(astralithProvider).valueOrNull?.cards ?? [];
    final created = afterCards
        .where((c) => !beforeIds.contains(c.id))
        .firstOrNull;

    if (created != null) {
      await NfcWalletService.instance.saveLink(
        NfcCardLink(
          uid: widget.scanned.uid,
          walletCardId: created.id,
          brand: widget.scanned.brand,
          brandKey: widget.scanned.brandKey,
          cardNumber: widget.scanned.cardNumber,
          lastBalanceIdr: balIdr,
          updatedAt: DateTime.now(),
        ),
      );
    }

    AstralithHaptics.success();
    widget.onRegistered?.call();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final isId = widget.isId;
    final brandMatch = WalletBrandRegistry.match(widget.scanned.brand);

    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1A1B26), Color(0xFF101118)],
        ),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(
          top: BorderSide(color: AstralithColors.solarYellow.withOpacity(0.35)),
        ),
      ),
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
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
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  if (brandMatch != null)
                    WalletBrandBadge(brand: brandMatch, size: 42)
                  else
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: AstralithColors.solarYellow.withOpacity(0.16),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      alignment: Alignment.center,
                      child: const AstralithIcon(
                        AwesomeIcon.wifi,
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
                          isId
                              ? 'Kartu NFC Baru Terdeteksi'
                              : 'New NFC Card Detected',
                          style: const TextStyle(
                            color: AstralithColors.pureWhite,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          '${widget.scanned.brand} · UID ${widget.scanned.uid.length > 8 ? widget.scanned.uid.substring(0, 8) : widget.scanned.uid}',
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
              const SizedBox(height: 18),
              Text(
                isId ? 'Nama Kartu di Glass Wallet' : 'Card Name in Glass Wallet',
                style: const TextStyle(
                  color: AstralithColors.mutedDarkText,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _nameCtrl,
                style: const TextStyle(
                  color: AstralithColors.pureWhite,
                  fontWeight: FontWeight.w700,
                ),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: Colors.white.withOpacity(0.06),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                widget.scanned.balanceReadable
                    ? (isId
                        ? 'Saldo Awal Terdeteksi Otomatis (Rp)'
                        : 'Auto-Detected Initial Balance (IDR)')
                    : (isId
                        ? 'Masukkan Saldo Awal Kartu (Rp)'
                        : 'Enter Initial Card Balance (IDR)'),
                style: const TextStyle(
                  color: AstralithColors.mutedDarkText,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _balCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: const [
                  ThousandsSeparatorInputFormatter(allowDecimal: false),
                ],
                style: AstralithTheme.numericStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AstralithColors.solarYellow,
                ),
                decoration: InputDecoration(
                  prefixText: 'Rp ',
                  prefixStyle: const TextStyle(
                    color: AstralithColors.mutedDarkText,
                    fontWeight: FontWeight.w700,
                  ),
                  filled: true,
                  fillColor: Colors.white.withOpacity(0.06),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              ElevatedButton(
                onPressed: _saving ? null : _register,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AstralithColors.solarYellow,
                  foregroundColor: AstralithColors.obsidianBg,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                child: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: AstralithColors.obsidianBg,
                        ),
                      )
                    : Text(
                        isId
                            ? 'Daftarkan ke Glass Wallet'
                            : 'Register to Glass Wallet',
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
  }
}

/// PRD 2.2 Case 2: Expense Detected Sheet with Quick Categories + 5-Second Auto-Save!
class NfcExpenseAutoSaveSheet extends ConsumerStatefulWidget {
  const NfcExpenseAutoSaveSheet({
    super.key,
    required this.card,
    required this.link,
    required this.oldBalanceIdr,
    required this.newBalanceIdr,
    required this.spentIdr,
    required this.isId,
  });

  final WalletCard card;
  final NfcCardLink link;
  final int oldBalanceIdr;
  final int newBalanceIdr;
  final int spentIdr;
  final bool isId;

  @override
  ConsumerState<NfcExpenseAutoSaveSheet> createState() =>
      _NfcExpenseAutoSaveSheetState();
}

class _NfcExpenseAutoSaveSheetState
    extends ConsumerState<NfcExpenseAutoSaveSheet> {
  String _selectedLabel = 'Tol';
  String _selectedCategory = 'Transport';
  int _countdown = 5;
  bool _autoSavePaused = false;
  bool _saving = false;
  Timer? _timer;

  static const _quickCategories = [
    (labelId: 'Tol', labelEn: 'Toll', cat: 'Transport', icon: AwesomeIcon.car),
    (
      labelId: 'Parkir',
      labelEn: 'Parking',
      cat: 'Transport',
      icon: AwesomeIcon.shieldTick,
    ),
    (
      labelId: 'Transport',
      labelEn: 'Transit',
      cat: 'Transport',
      icon: AwesomeIcon.airplane,
    ),
    (
      labelId: 'Lainnya',
      labelEn: 'Other',
      cat: 'Shopping',
      icon: AwesomeIcon.bag,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _selectedLabel = widget.isId ? 'Tol' : 'Toll';
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted || _autoSavePaused || _saving) {
        t.cancel();
        return;
      }
      if (_countdown <= 1) {
        t.cancel();
        _saveExpense();
      } else {
        setState(() => _countdown--);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _saveExpense() async {
    if (_saving) return;
    _timer?.cancel();
    setState(() => _saving = true);

    final state = ref.read(astralithProvider).valueOrNull;
    if (state == null) return;

    final amountDisplay = CurrencyFormatter.convert(
      amount: widget.spentIdr.toDouble(),
      fromCurrency: 'IDR',
      toCurrency: state.displayCurrency,
    );

    await ref.read(astralithProvider.notifier).commitTransaction(
          sourceCardId: widget.card.id,
          amountInDisplayCurrency: amountDisplay,
          type: TransactionType.expense,
          merchantName: '${widget.card.label} · $_selectedLabel',
          category: _selectedCategory,
          note: 'NFC Auto-Tracking (${widget.link.brand})',
        );

    await NfcWalletService.instance.saveLink(
      widget.link.copyWith(
        lastBalanceIdr: widget.newBalanceIdr,
        updatedAt: DateTime.now(),
      ),
    );

    AstralithHaptics.success();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final isId = widget.isId;
    final spentStr = CurrencyFormatter.formatInline(
      widget.spentIdr.toDouble(),
      currency: 'IDR',
      languageCode: isId ? 'id' : 'en',
    );
    final newBalStr = CurrencyFormatter.formatInline(
      widget.newBalanceIdr.toDouble(),
      currency: 'IDR',
      languageCode: isId ? 'id' : 'en',
    );

    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1D1824), Color(0xFF101118)],
        ),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(
          top: BorderSide(color: AstralithColors.novaCoral.withOpacity(0.45)),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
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
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AstralithColors.novaCoral.withOpacity(0.16),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  alignment: Alignment.center,
                  child: const AstralithIcon(
                    AwesomeIcon.wifi,
                    size: 19,
                    color: AstralithColors.novaCoral,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isId
                            ? 'Pengeluaran NFC Terdeteksi'
                            : 'NFC Expense Detected',
                        style: const TextStyle(
                          color: AstralithColors.pureWhite,
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        '${widget.card.label} · ${isId ? 'Saldo baru' : 'New balance'}: $newBalStr',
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
            Container(
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
              decoration: BoxDecoration(
                color: AstralithColors.novaCoral.withOpacity(0.10),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: AstralithColors.novaCoral.withOpacity(0.32),
                ),
              ),
              child: Text(
                '-$spentStr',
                textAlign: TextAlign.center,
                style: AstralithTheme.numericStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                  color: AstralithColors.novaCoral,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _quickCategories.map((item) {
                final label = isId ? item.labelId : item.labelEn;
                final active = _selectedLabel == label;
                return GestureDetector(
                  onTap: () {
                    AstralithHaptics.light();
                    _timer?.cancel();
                    setState(() {
                      _autoSavePaused = true;
                      _selectedLabel = label;
                      _selectedCategory = item.cat;
                    });
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: active
                          ? AstralithColors.solarYellow
                          : Colors.white.withOpacity(0.06),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: active
                            ? AstralithColors.solarYellow
                            : Colors.white.withOpacity(0.10),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AstralithIcon(
                          item.icon,
                          size: 14,
                          color: active
                              ? AstralithColors.obsidianBg
                              : AstralithColors.pureWhite,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          label,
                          style: TextStyle(
                            color: active
                                ? AstralithColors.obsidianBg
                                : AstralithColors.pureWhite,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            if (!_autoSavePaused && !_saving) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: _countdown / 5.0,
                  minHeight: 4,
                  backgroundColor: Colors.white12,
                  color: AstralithColors.solarYellow,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                isId
                    ? 'Otomatis tersimpan dalam $_countdown detik (ketuk kategori untuk ubah)'
                    : 'Auto-saving in ${_countdown}s (tap a category to customize)',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AstralithColors.mutedDarkText,
                  fontSize: 11.5,
                ),
              ),
              const SizedBox(height: 12),
            ],
            ElevatedButton(
              onPressed: _saving ? null : _saveExpense,
              style: ElevatedButton.styleFrom(
                backgroundColor: AstralithColors.solarYellow,
                foregroundColor: AstralithColors.obsidianBg,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              child: Text(
                _saving
                    ? (isId ? 'Menyimpan...' : 'Saving...')
                    : (isId ? 'Simpan Pengeluaran' : 'Save Expense'),
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// PRD 2.2 Case 3: Top-Up Detected Sheet (New Balance > Old Balance).
class NfcTopUpDetectedSheet extends ConsumerStatefulWidget {
  const NfcTopUpDetectedSheet({
    super.key,
    required this.card,
    required this.link,
    required this.oldBalanceIdr,
    required this.newBalanceIdr,
    required this.topUpIdr,
    required this.isId,
  });

  final WalletCard card;
  final NfcCardLink link;
  final int oldBalanceIdr;
  final int newBalanceIdr;
  final int topUpIdr;
  final bool isId;

  @override
  ConsumerState<NfcTopUpDetectedSheet> createState() =>
      _NfcTopUpDetectedSheetState();
}

class _NfcTopUpDetectedSheetState extends ConsumerState<NfcTopUpDetectedSheet> {
  bool _saving = false;

  Future<void> _confirmTopUp() async {
    if (_saving) return;
    setState(() => _saving = true);

    final state = ref.read(astralithProvider).valueOrNull;
    if (state == null) return;

    final amountDisplay = CurrencyFormatter.convert(
      amount: widget.topUpIdr.toDouble(),
      fromCurrency: 'IDR',
      toCurrency: state.displayCurrency,
    );

    await ref.read(astralithProvider.notifier).commitTransaction(
          sourceCardId: widget.card.id,
          amountInDisplayCurrency: amountDisplay,
          type: TransactionType.income,
          merchantName: widget.isId
              ? 'Top-Up ${widget.card.label}'
              : '${widget.card.label} Top-Up',
          category: 'Income',
          note: 'NFC Top-Up Terdeteksi (${widget.link.brand})',
        );

    await NfcWalletService.instance.saveLink(
      widget.link.copyWith(
        lastBalanceIdr: widget.newBalanceIdr,
        updatedAt: DateTime.now(),
      ),
    );

    AstralithHaptics.success();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final isId = widget.isId;
    final topUpStr = CurrencyFormatter.formatInline(
      widget.topUpIdr.toDouble(),
      currency: 'IDR',
      languageCode: isId ? 'id' : 'en',
    );
    final newBalStr = CurrencyFormatter.formatInline(
      widget.newBalanceIdr.toDouble(),
      currency: 'IDR',
      languageCode: isId ? 'id' : 'en',
    );

    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF15201C), Color(0xFF101118)],
        ),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(
          top: BorderSide(color: AstralithColors.vibrantGreen.withOpacity(0.45)),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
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
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              isId ? 'Top-Up NFC Terdeteksi! ⚡' : 'NFC Top-Up Detected! ⚡',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AstralithColors.pureWhite,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${widget.card.label} · ${isId ? 'Saldo terbaru' : 'New balance'}: $newBalStr',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AstralithColors.mutedDarkText,
                fontSize: 12.5,
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                color: AstralithColors.vibrantGreen.withOpacity(0.12),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: AstralithColors.vibrantGreen.withOpacity(0.35),
                ),
              ),
              child: Text(
                '+$topUpStr',
                textAlign: TextAlign.center,
                style: AstralithTheme.numericStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                  color: AstralithColors.vibrantGreen,
                ),
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _saving ? null : _confirmTopUp,
              style: ElevatedButton.styleFrom(
                backgroundColor: AstralithColors.vibrantGreen,
                foregroundColor: AstralithColors.obsidianBg,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              child: Text(
                _saving
                    ? (isId ? 'Mencatat...' : 'Recording...')
                    : (isId
                        ? 'Catat sebagai Top-Up / Masuk'
                        : 'Log as Top-Up / Inflow'),
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NfcManualBalanceInputSheet extends StatefulWidget {
  const _NfcManualBalanceInputSheet({
    required this.card,
    required this.lastBalanceIdr,
    required this.isId,
  });

  final WalletCard card;
  final int lastBalanceIdr;
  final bool isId;

  @override
  State<_NfcManualBalanceInputSheet> createState() =>
      _NfcManualBalanceInputSheetState();
}

class _NfcManualBalanceInputSheetState
    extends State<_NfcManualBalanceInputSheet> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isId = widget.isId;
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF161722),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              isId
                  ? 'Perbarui Saldo ${widget.card.label}'
                  : 'Update ${widget.card.label} Balance',
              style: const TextStyle(
                color: AstralithColors.pureWhite,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              isId
                  ? 'Kartu NFC dikenali, namun saldo terenkripsi oleh penerbit. Masukkan saldo terbaru untuk hitung selisih otomatis.'
                  : 'NFC card recognized, but balance sector is issuer-encrypted. Enter current balance to auto-track difference.',
              style: const TextStyle(
                color: AstralithColors.mutedDarkText,
                fontSize: 12.5,
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _ctrl,
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                ThousandsInputFormatter(),
              ],
              style: AstralithTheme.numericStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: AstralithColors.solarYellow,
              ),
              decoration: InputDecoration(
                prefixText: 'Rp ',
                filled: true,
                fillColor: Colors.white.withOpacity(0.06),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 14),
            ElevatedButton(
              onPressed: () {
                final val =
                    (ThousandsSeparatorInputFormatter.parse(_ctrl.text) ?? 0)
                        .round();
                Navigator.of(context).pop(val);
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
                isId ? 'Bandingkan Saldo' : 'Compare Balance',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Interactive NFC Status & Linked Physical e-Money Cards Hub Sheet.
class NfcScannerHubSheet extends ConsumerStatefulWidget {
  const NfcScannerHubSheet({
    super.key,
    required this.onSimulatedTap,
  });

  final ValueChanged<NfcScannedCard> onSimulatedTap;

  @override
  ConsumerState<NfcScannerHubSheet> createState() => _NfcScannerHubSheetState();
}

class _NfcScannerHubSheetState extends ConsumerState<NfcScannerHubSheet> {
  bool _available = false;
  bool _enabled = false;
  List<NfcCardLink> _links = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final avail = await NfcWalletService.instance.isNfcAvailable();
    final en = await NfcWalletService.instance.isNfcEnabled();
    final links = await NfcWalletService.instance.loadLinks();
    if (!mounted) return;
    setState(() {
      _available = avail;
      _enabled = en;
      _links = links;
    });
  }

  @override
  Widget build(BuildContext context) {
    final appState = ref.watch(astralithProvider).valueOrNull;
    final isId = appState?.user.languageCode == 'id';

    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1A1B26), Color(0xFF101118)],
        ),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(
          top: BorderSide(color: AstralithColors.skyCyan.withOpacity(0.35)),
        ),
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
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: (_enabled
                              ? AstralithColors.vibrantGreen
                              : AstralithColors.skyCyan)
                          .withOpacity(0.16),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    alignment: Alignment.center,
                    child: AstralithIcon(
                      AwesomeIcon.wifi,
                      size: 22,
                      color: _enabled
                          ? AstralithColors.vibrantGreen
                          : AstralithColors.skyCyan,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'NFC Auto-Tracking',
                          style: const TextStyle(
                            color: AstralithColors.pureWhite,
                            fontSize: 17.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          _enabled
                              ? (isId
                                  ? 'Aktif · Tempelkan e-Money, Flazz, BRIZZI, TapCash di belakang HP'
                                  : 'Active · Tap e-Money, Flazz, BRIZZI, TapCash on back of phone')
                              : (_available
                                  ? (isId
                                      ? 'Sensor NFC nonaktif — aktifkan untuk scan otomatis'
                                      : 'NFC sensor is off — enable to auto-scan cards')
                                  : (isId
                                      ? 'Perangkat ini tidak memiliki chip NFC'
                                      : 'This device does not have NFC hardware')),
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
              if (_available && !_enabled) ...[
                const SizedBox(height: 14),
                ElevatedButton(
                  onPressed: () => NfcWalletService.instance.openNfcSettings(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AstralithColors.skyCyan,
                    foregroundColor: AstralithColors.obsidianBg,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    isId ? 'Aktifkan NFC di Pengaturan' : 'Enable NFC Settings',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Text(
                isId
                    ? 'KARTU FISIK TERHUBUNG (${_links.length})'
                    : 'LINKED PHYSICAL CARDS (${_links.length})',
                style: const TextStyle(
                  color: AstralithColors.mutedDarkText,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.0,
                ),
              ),
              const SizedBox(height: 8),
              if (_links.isEmpty)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.04),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.white.withOpacity(0.07)),
                  ),
                  child: Text(
                    isId
                        ? 'Belum ada kartu uang elektronik tertaut. Cukup tempelkan kartu e-Money / Flazz / BRIZZI / TapCash ke belakang HP saat halaman Glass Wallet terbuka.'
                        : 'No linked contactless cards yet. Tap your e-Money / Flazz / BRIZZI / TapCash on the back of your phone while on Glass Wallet.',
                    style: const TextStyle(
                      color: AstralithColors.mutedDarkText,
                      fontSize: 12.5,
                      height: 1.4,
                    ),
                  ),
                )
              else
                ..._links.map((link) {
                  final balStr = CurrencyFormatter.formatInline(
                    link.lastBalanceIdr.toDouble(),
                    currency: 'IDR',
                    languageCode: isId ? 'id' : 'en',
                  );
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.05),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.white.withOpacity(0.08)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                link.brand,
                                style: const TextStyle(
                                  color: AstralithColors.pureWhite,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                '${isId ? 'Saldo terakhir' : 'Last balance'}: $balStr',
                                style: const TextStyle(
                                  color: AstralithColors.solarYellow,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () async {
                            await NfcWalletService.instance.unlinkByUid(link.uid);
                            await _load();
                          },
                          icon: const AstralithIcon(
                            AwesomeIcon.trash,
                            size: 16,
                            color: AstralithColors.novaCoral,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  final demoLink = _links.firstOrNull;
                  if (demoLink == null) {
                    widget.onSimulatedTap(
                      const NfcScannedCard(
                        uid: '04E1A2B3C4D5F6',
                        brand: 'Mandiri e-Money',
                        brandKey: 'emoney',
                        cardNumber: '6032 9840 1120 4488',
                        balanceIdr: 150000,
                        balanceReadable: true,
                      ),
                    );
                  } else {
                    widget.onSimulatedTap(
                      NfcScannedCard(
                        uid: demoLink.uid,
                        brand: demoLink.brand,
                        brandKey: demoLink.brandKey,
                        cardNumber: demoLink.cardNumber,
                        balanceIdr: (demoLink.lastBalanceIdr - 15000).clamp(0, 99999999),
                        balanceReadable: true,
                      ),
                    );
                  }
                },
                style: OutlinedButton.styleFrom(
                  foregroundColor: AstralithColors.solarYellow,
                  side: BorderSide(
                    color: AstralithColors.solarYellow.withOpacity(0.35),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  isId
                      ? 'Simulasi Tap e-Money (Demo Cepat)'
                      : 'Simulate e-Money Tap (Quick Demo)',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
