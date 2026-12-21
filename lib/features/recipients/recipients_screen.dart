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

    final p = AstralithPalette.of(context);
    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Header: Back + "Transfer" (left), pill "Add" (right)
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
                        color: p.surface,
                        shape: BoxShape.circle,
                        border: Border.all(color: p.border),
                      ),
                      alignment: Alignment.center,
                      child: AstralithIcon(
                        AwesomeIcon.arrowLeft,
                        color: p.ink,
                        size: 18,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      s.transferAction,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: p.ink,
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
                        color: p.pillActiveBg,
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Text(
                        s.add,
                        style: TextStyle(
                          color: p.pillActiveInk,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // 2. Focused Transfer Context Banner (Own Wallets & Contacts)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: p.border),
                  boxShadow: p.cardShadow,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AstralithColors.skyCyan.withOpacity(0.16),
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: const AstralithIcon(
                        AwesomeIcon.swap,
                        size: 21,
                        color: AstralithColors.skyCyan,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.transferHeroTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: p.ink,
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            s.transferHeroSub,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: p.inkSecondary,
                              fontSize: 12,
                              height: 1.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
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
                              backgroundColor: p.surfaceElevated,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            rec.firstName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: p.ink,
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
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: const BorderRadius.vertical(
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
                        color: p.borderStrong,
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
                              isLightSurface: !p.isDark,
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
                                    ? p.pillActiveBg
                                    : p.surfaceElevated,
                                shape: BoxShape.circle,
                                border: Border.all(color: p.border),
                              ),
                              alignment: Alignment.center,
                              child: AstralithIcon(
                                _showSearch
                                    ? AwesomeIcon.closeCircle
                                    : AwesomeIcon.search,
                                size: 20,
                                color: _showSearch ? p.pillActiveInk : p.ink,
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
                          style: TextStyle(
                            color: p.ink,
                            fontSize: 14,
                          ),
                          onChanged: (v) => setState(() => _searchQuery = v),
                          decoration: InputDecoration(
                            hintText: s.searchContacts,
                            hintStyle: TextStyle(
                              color: p.inkTertiary,
                              fontSize: 14,
                            ),
                            prefixIcon: Padding(
                              padding: const EdgeInsets.all(12),
                              child: AstralithIcon(
                                AwesomeIcon.search,
                                color: p.inkSecondary,
                                size: 18,
                              ),
                            ),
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
                                      AstralithIcon(
                                        AwesomeIcon.people,
                                        size: 36,
                                        color: p.inkSecondary,
                                      ),
                                      const SizedBox(height: 12),
                                      Text(
                                        s.noContactsYet,
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          color: p.inkSecondary,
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
                                          backgroundColor: p.pillActiveBg,
                                          foregroundColor: p.pillActiveInk,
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
                                separatorBuilder: (_, __) => Divider(
                                  height: 1,
                                  indent: 58,
                                  color: p.divider,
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
                                                  style: TextStyle(
                                                    color: p.ink,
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
                                                  style: TextStyle(
                                                    color: p.inkSecondary,
                                                    fontSize: 13,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          AstralithIcon(
                                            AwesomeIcon.arrowRight,
                                            size: 18,
                                            color: p.inkSecondary,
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
    final p = AstralithPalette.of(context);
    final state = ref.watch(astralithProvider).valueOrNull;
    if (state == null) return const SizedBox.shrink();
    final s = state.strings;

    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: const BorderRadius.vertical(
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
                  color: p.borderStrong,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              s.addRecipientTitle,
              style: TextStyle(
                color: p.ink,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 16),
            _field(context, _nameCtrl, s.fullName),
            const SizedBox(height: 10),
            _field(context, _handleCtrl, s.handleLabel),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: _field(context, _bankCtrl, s.bankName)),
                const SizedBox(width: 10),
                Expanded(
                  child: _field(
                    context,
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
                style: TextStyle(
                  color: p.ink,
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
                      border: sel ? Border.all(color: p.ink, width: 3) : null,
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
                backgroundColor: p.pillActiveBg,
                foregroundColor: p.pillActiveInk,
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
    BuildContext context,
    TextEditingController ctrl,
    String label, {
    TextInputType? keyboardType,
  }) {
    final p = AstralithPalette.of(context);
    return TextField(
      controller: ctrl,
      keyboardType: keyboardType,
      style: TextStyle(
        color: p.ink,
        fontWeight: FontWeight.w600,
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: p.inkSecondary),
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
    );
  }
}
