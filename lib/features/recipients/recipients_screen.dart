import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/astralith_colors.dart';
import '../../core/theme/astralith_theme.dart';
import '../../core/utils/haptics.dart';
import '../../core/utils/wallet_brand_registry.dart';
import '../../core/widgets/astralith_icon.dart';
import '../../core/widgets/merchant_avatar.dart';
import '../../core/widgets/smooth_segmented_control.dart';
import '../../core/widgets/wallet_brand_badge.dart';
import '../../data/models/recipient.dart';
import '../../state/astralith_providers.dart';
import '../debts/debts_screen.dart';
import '../goals/savings_goals_screen.dart';
import '../scanner/receipt_scanner_sheet.dart';
import '../transfer/send_request_sheet.dart';

/// Recipients & Accounts Screen (PRD Section 5.3)
class RecipientsScreen extends ConsumerStatefulWidget {
  const RecipientsScreen({
    super.key,
    required this.initialMode,
  });

  final TransferMode initialMode;

  @override
  ConsumerState<RecipientsScreen> createState() => _RecipientsScreenState();
}

class _RecipientsScreenState extends ConsumerState<RecipientsScreen> {
  int _segmentIndex = 0; // 0 = My accounts (real wallets), 1 = Contacts (user-added)
  bool _showSearch = false;
  String _searchQuery = '';
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openDirectMoneyFlow() {
    AstralithHaptics.light();
    final directMode = widget.initialMode == TransferMode.request
        ? TransferMode.cashIncome
        : TransferMode.cashExpense;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withOpacity(0.55),
      builder: (_) => SendRequestSheet(initialMode: directMode),
    );
  }

  void _openSendRequestSheet(Recipient recipient) {
    AstralithHaptics.light();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withOpacity(0.55),
      builder: (_) => SendRequestSheet(
        initialMode: widget.initialMode,
        recipient: recipient,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(astralithProvider).valueOrNull;
    if (state == null) {
      return const Scaffold(
        backgroundColor: AstralithColors.obsidianBg,
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final s = state.strings;
    final isRequestMode = widget.initialMode == TransferMode.request;
    final frequent = state.recipients
        .where((r) => r.isFrequent && !r.isOwnAccount)
        .take(6)
        .toList();

    final q = _searchQuery.trim().toLowerCase();
    final filtered = state.recipients.where((r) {
      if (_segmentIndex == 0 && !r.isOwnAccount) return false;
      if (_segmentIndex == 1 && r.isOwnAccount) return false;
      if (q.isNotEmpty) {
        return r.name.toLowerCase().contains(q) ||
            r.bankName.toLowerCase().contains(q) ||
            r.accountLastFour.contains(q) ||
            (r.handle ?? '').toLowerCase().contains(q);
      }
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: AstralithColors.obsidianBg,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Header: Back + "Recipients" (left), white pill "Add" (right)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 20, 14),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () {
                      AstralithHaptics.light();
                      Navigator.of(context).pop();
                    },
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: AstralithColors.glassFill,
                        shape: BoxShape.circle,
                        border: Border.all(color: AstralithColors.glassBorder),
                      ),
                      alignment: Alignment.center,
                      child: const AstralithIcon(
                        AwesomeIcon.arrowLeft,
                        color: AstralithColors.pureWhite,
                        size: 18,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      isRequestMode ? s.request : s.send,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AstralithColors.pureWhite,
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () {
                      AstralithHaptics.light();
                      _showAddRecipientSheet(context);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AstralithColors.pureWhite,
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Text(
                        s.add,
                        style: const TextStyle(
                          color: AstralithColors.obsidianBg,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // 2. Direct Money Management Action Card (Log Expense / Log Income immediately!)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Material(
                color: const Color(0xFF1C1C22),
                borderRadius: BorderRadius.circular(22),
                child: InkWell(
                  borderRadius: BorderRadius.circular(22),
                  onTap: _openDirectMoneyFlow,
                  child: Container(
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: (isRequestMode
                                ? AstralithColors.vibrantGreen
                                : AstralithColors.solarYellow)
                            .withOpacity(0.40),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: (isRequestMode
                                    ? AstralithColors.vibrantGreen
                                    : AstralithColors.solarYellow)
                                .withOpacity(0.18),
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: AstralithIcon(
                            isRequestMode
                                ? AwesomeIcon.addCircle
                                : AwesomeIcon.minusCircle,
                            size: 22,
                            color: isRequestMode
                                ? AstralithColors.vibrantGreen
                                : AstralithColors.solarYellow,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isRequestMode
                                    ? s.quickIncomeTitle
                                    : s.quickExpenseTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AstralithColors.pureWhite,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                isRequestMode
                                    ? s.quickIncomeSub
                                    : s.quickExpenseSub,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AstralithColors.mutedDarkText,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        const AstralithIcon(
                          AwesomeIcon.arrowRight,
                          size: 18,
                          color: AstralithColors.pureWhite,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 12),

            // 2a. Quick Money Management Tools: Scan Receipt, Savings Goals, Debts & Receivables
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Expanded(
                    child: _QuickToolChip(
                      icon: AwesomeIcon.receipt,
                      label: s.scanReceiptShort,
                      accent: AstralithColors.solarYellow,
                      onTap: () {
                        AstralithHaptics.light();
                        showModalBottomSheet(
                          context: context,
                          isScrollControlled: true,
                          backgroundColor: Colors.transparent,
                          builder: (_) => const ReceiptScannerSheet(),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _QuickToolChip(
                      icon: AwesomeIcon.sparkle,
                      label: s.savingsGoalsShort,
                      accent: AstralithColors.vibrantGreen,
                      onTap: () {
                        AstralithHaptics.light();
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const SavingsGoalsScreen(),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _QuickToolChip(
                      icon: AwesomeIcon.people,
                      label: s.debtsShort,
                      accent: AstralithColors.skyCyan,
                      onTap: () {
                        AstralithHaptics.light();
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const DebtsScreen(),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),

            // 2b. User's own saved frequent contacts (only shown if user actually added some!)
            if (frequent.isNotEmpty) ...[
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: frequent.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 1.0,
                  ),
                  itemBuilder: (context, index) {
                    final rec = frequent[index];
                    return GestureDetector(
                      onTap: () => _openSendRequestSheet(rec),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(2.5),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: rec.colorTheme.primary.withOpacity(0.85),
                                width: 2,
                              ),
                            ),
                            child: MerchantAvatar(
                              name: rec.name,
                              size: 50,
                              backgroundColor:
                                  AstralithColors.darkSurfaceElevated,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            rec.firstName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AstralithColors.pureWhite,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],

            const SizedBox(height: 16),

            // 3. All Contacts / My Accounts Pure-White Bottom Sheet
            Expanded(
              child: Container(
                decoration: const BoxDecoration(
                  color: AstralithColors.pureWhite,
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(AstralithTheme.sheetRadius),
                  ),
                ),
                child: Column(
                  children: [
                    const SizedBox(height: 10),
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFDCDCE0),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    // Smooth Sliding Segmented Control + Search Icon
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: SmoothSegmentedControl(
                              isLightSurface: true,
                              height: 44,
                              labels: [s.myAccountsTab, s.contactsAndTargets],
                              awesomeIcons: const [
                                AwesomeIcon.wallet,
                                AwesomeIcon.people,
                              ],
                              selectedIndex: _segmentIndex,
                              onChanged: (idx) =>
                                  setState(() => _segmentIndex = idx),
                            ),
                          ),
                          const SizedBox(width: 10),
                          GestureDetector(
                            onTap: () {
                              AstralithHaptics.light();
                              setState(() {
                                _showSearch = !_showSearch;
                                if (!_showSearch) {
                                  _searchQuery = '';
                                  _searchCtrl.clear();
                                }
                              });
                            },
                            child: Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: _showSearch
                                    ? AstralithColors.expenseInk
                                    : AstralithColors.softGrayPill,
                                shape: BoxShape.circle,
                              ),
                              alignment: Alignment.center,
                              child: AstralithIcon(
                                _showSearch
                                    ? AwesomeIcon.closeCircle
                                    : AwesomeIcon.search,
                                size: 20,
                                color: _showSearch
                                    ? AstralithColors.pureWhite
                                    : AstralithColors.expenseInk,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    if (_showSearch)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                        child: TextField(
                          controller: _searchCtrl,
                          autofocus: true,
                          style: const TextStyle(
                            color: AstralithColors.expenseInk,
                            fontSize: 14,
                          ),
                          onChanged: (v) => setState(() => _searchQuery = v),
                          decoration: InputDecoration(
                            hintText: s.searchContacts,
                            hintStyle: const TextStyle(
                              color: AstralithColors.secondaryGray,
                              fontSize: 14,
                            ),
                            prefixIcon: const Padding(
                              padding: EdgeInsets.all(12),
                              child: AstralithIcon(
                                AwesomeIcon.search,
                                color: AstralithColors.secondaryGray,
                                size: 18,
                              ),
                            ),
                            filled: true,
                            fillColor: AstralithColors.softGrayPill,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),

                    Expanded(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        child: filtered.isEmpty
                            ? Center(
                                key: ValueKey('empty_tab_$_segmentIndex'),
                                child: Padding(
                                  padding: const EdgeInsets.all(28),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const AstralithIcon(
                                        AwesomeIcon.people,
                                        size: 36,
                                        color: AstralithColors.secondaryGray,
                                      ),
                                      const SizedBox(height: 12),
                                      Text(
                                        s.noContactsYet,
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          color: AstralithColors.secondaryGray,
                                          fontSize: 13.5,
                                          height: 1.4,
                                        ),
                                      ),
                                      const SizedBox(height: 14),
                                      ElevatedButton(
                                        onPressed: () {
                                          AstralithHaptics.light();
                                          _showAddRecipientSheet(context);
                                        },
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor:
                                              AstralithColors.expenseInk,
                                          foregroundColor:
                                              AstralithColors.pureWhite,
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(18),
                                          ),
                                        ),
                                        child: Text(
                                          s.addRecipientTitle,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                            : ListView.separated(
                                key: ValueKey('rec_tab_$_segmentIndex'),
                                padding:
                                    const EdgeInsets.fromLTRB(20, 4, 20, 28),
                                itemCount: filtered.length,
                                separatorBuilder: (_, __) => const Divider(
                                  height: 1,
                                  indent: 58,
                                  color: AstralithColors.sheetDivider,
                                ),
                                itemBuilder: (context, index) {
                                  final rec = filtered[index];
                                  final brand =
                                      WalletBrandRegistry.match(rec.name);
                                  final row = InkWell(
                                    onTap: () => _openSendRequestSheet(rec),
                                    borderRadius: BorderRadius.circular(16),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 12,
                                      ),
                                      child: Row(
                                        children: [
                                          if (brand != null)
                                            WalletBrandBadge(
                                              brand: brand,
                                              size: 36,
                                              onColoredSurface: false,
                                            )
                                          else
                                            MerchantAvatar(
                                              name: rec.name,
                                              dotColor: rec.colorTheme.primary,
                                              size: 44,
                                            ),
                                          const SizedBox(width: 14),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  rec.name,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    color: AstralithColors
                                                        .expenseInk,
                                                    fontSize: 15.5,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  rec.accountSummary,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    color: AstralithColors
                                                        .secondaryGray,
                                                    fontSize: 13,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const AstralithIcon(
                                            AwesomeIcon.arrowRight,
                                            size: 18,
                                            color:
                                                AstralithColors.secondaryGray,
                                          ),
                                        ],
                                      ),
                                    ),
                                  );

                                  if (rec.isOwnAccount) return row;

                                  return Dismissible(
                                    key: ValueKey('rec_${rec.id}'),
                                    direction: DismissDirection.endToStart,
                                    onDismissed: (_) {
                                      AstralithHaptics.medium();
                                      ref
                                          .read(astralithProvider.notifier)
                                          .deleteRecipient(rec.id);
                                    },
                                    background: Container(
                                      alignment: Alignment.centerRight,
                                      padding:
                                          const EdgeInsets.only(right: 18),
                                      decoration: BoxDecoration(
                                        color: AstralithColors.errorRed
                                            .withOpacity(0.14),
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      child: const AstralithIcon(
                                        AwesomeIcon.trash,
                                        size: 20,
                                        color: AstralithColors.errorRed,
                                      ),
                                    ),
                                    child: row,
                                  );
                                },
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showAddRecipientSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _AddRecipientModal(),
    );
  }
}

class _AddRecipientModal extends ConsumerStatefulWidget {
  const _AddRecipientModal();

  @override
  ConsumerState<_AddRecipientModal> createState() => _AddRecipientModalState();
}

class _AddRecipientModalState extends ConsumerState<_AddRecipientModal> {
  final _nameCtrl = TextEditingController();
  final _handleCtrl = TextEditingController();
  final _bankCtrl = TextEditingController(text: 'Chase');
  late final TextEditingController _lastFourCtrl;
  bool _isOwnAccount = false;
  CardColorTheme _theme = CardColorTheme.blue;

  @override
  void initState() {
    super.initState();
    _lastFourCtrl = TextEditingController(
      text: (1000 + Random().nextInt(8999)).toString(),
    );
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _handleCtrl.dispose();
    _bankCtrl.dispose();
    _lastFourCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(astralithProvider).valueOrNull;
    if (state == null) return const SizedBox.shrink();
    final s = state.strings;

    return Container(
      decoration: const BoxDecoration(
        color: AstralithColors.pureWhite,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AstralithTheme.sheetRadius),
        ),
      ),
      padding: EdgeInsets.fromLTRB(
        22,
        14,
        22,
        MediaQuery.of(context).viewInsets.bottom + 28,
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
                  color: const Color(0xFFDCDCE0),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              s.addRecipientTitle,
              style: const TextStyle(
                color: AstralithColors.expenseInk,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 16),
            _field(_nameCtrl, s.fullName),
            const SizedBox(height: 10),
            _field(_handleCtrl, s.handleLabel),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: _field(_bankCtrl, s.bankName)),
                const SizedBox(width: 10),
                Expanded(
                  child: _field(
                    _lastFourCtrl,
                    s.lastFourDigits,
                    keyboardType: TextInputType.number,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                s.myAccountsTab,
                style: const TextStyle(
                  color: AstralithColors.expenseInk,
                  fontWeight: FontWeight.w600,
                  fontSize: 14.5,
                ),
              ),
              value: _isOwnAccount,
              activeColor: AstralithColors.vibrantGreen,
              onChanged: (v) => setState(() => _isOwnAccount = v),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: CardColorTheme.values.map((t) {
                final sel = _theme == t;
                return GestureDetector(
                  onTap: () => setState(() => _theme = t),
                  child: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: t.primary,
                      shape: BoxShape.circle,
                      border: sel
                          ? Border.all(
                              color: AstralithColors.expenseInk,
                              width: 3,
                            )
                          : null,
                    ),
                    alignment: Alignment.center,
                    child: sel
                        ? AstralithIcon(
                            AwesomeIcon.tickCircle,
                            color: t.onCard,
                            size: 20,
                          )
                        : null,
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: () async {
                if (_nameCtrl.text.trim().isEmpty) {
                  AstralithHaptics.error();
                  return;
                }
                AstralithHaptics.medium();
                await ref.read(astralithProvider.notifier).addRecipient(
                      name: _nameCtrl.text.trim(),
                      handle: _handleCtrl.text.trim(),
                      bankName: _bankCtrl.text.trim(),
                      lastFour: _lastFourCtrl.text.trim().isEmpty
                          ? '0000'
                          : _lastFourCtrl.text.trim(),
                      colorTheme: _theme,
                      isOwnAccount: _isOwnAccount,
                    );
                if (context.mounted) Navigator.of(context).pop();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AstralithColors.expenseInk,
                foregroundColor: AstralithColors.pureWhite,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              child: Text(
                s.save,
                style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _field(
    TextEditingController ctrl,
    String label, {
    TextInputType? keyboardType,
  }) {
    return TextField(
      controller: ctrl,
      keyboardType: keyboardType,
      style: const TextStyle(
        color: AstralithColors.expenseInk,
        fontWeight: FontWeight.w600,
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: AstralithColors.secondaryGray),
        filled: true,
        fillColor: AstralithColors.softGrayPill,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}

class _QuickToolChip extends StatelessWidget {
  const _QuickToolChip({
    required this.icon,
    required this.label,
    required this.accent,
    required this.onTap,
  });

  final AwesomeIcon icon;
  final String label;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFF1A1A1F),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withOpacity(0.08)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AstralithIcon(icon, size: 16, color: accent),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AstralithColors.pureWhite,
                    fontSize: 12,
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
