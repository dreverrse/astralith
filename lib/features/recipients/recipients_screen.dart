import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/astralith_colors.dart';
import '../../core/theme/astralith_theme.dart';
import '../../core/utils/haptics.dart';
import '../../core/widgets/merchant_avatar.dart';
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
  int _segmentIndex = 0; // 0 = All, 1 = My accounts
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
      if (_segmentIndex == 1 && !r.isOwnAccount) return false;
      if (_segmentIndex == 0 && r.isOwnAccount) return false;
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
                      child: const Icon(
                        Icons.arrow_back_ios_new_rounded,
                        color: AstralithColors.pureWhite,
                        size: 18,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      s.recipients,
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

            // 2. Frequent Recipients 3 x 2 Grid
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: frequent.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  mainAxisSpacing: 14,
                  crossAxisSpacing: 12,
                  childAspectRatio: 0.96,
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
                            size: 54,
                            backgroundColor: AstralithColors.darkSurfaceElevated,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          rec.firstName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AstralithColors.pureWhite,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (rec.handle != null)
                          Text(
                            rec.handle!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AstralithColors.mutedDarkText,
                              fontSize: 11,
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),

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
                    // Segmented Control + Search Icon
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: AstralithColors.softGrayPill,
                                borderRadius: BorderRadius.circular(24),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: _SegmentButton(
                                      label: s.allTab,
                                      selected: _segmentIndex == 0,
                                      onTap: () {
                                        AstralithHaptics.light();
                                        setState(() => _segmentIndex = 0);
                                      },
                                    ),
                                  ),
                                  Expanded(
                                    child: _SegmentButton(
                                      label: s.myAccountsTab,
                                      selected: _segmentIndex == 1,
                                      onTap: () {
                                        AstralithHaptics.light();
                                        setState(() => _segmentIndex = 1);
                                      },
                                    ),
                                  ),
                                ],
                              ),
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
                              child: Icon(
                                _showSearch
                                    ? Icons.close_rounded
                                    : Icons.search_rounded,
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
                            prefixIcon: const Icon(
                              Icons.search_rounded,
                              color: AstralithColors.secondaryGray,
                              size: 20,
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
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => const Divider(
                          height: 1,
                          indent: 58,
                          color: AstralithColors.sheetDivider,
                        ),
                        itemBuilder: (context, index) {
                          final rec = filtered[index];
                          return InkWell(
                            onTap: () => _openSendRequestSheet(rec),
                            borderRadius: BorderRadius.circular(16),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Row(
                                children: [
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
                                          style: const TextStyle(
                                            color: AstralithColors.expenseInk,
                                            fontSize: 15.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          rec.accountSummary,
                                          style: const TextStyle(
                                            color: AstralithColors.secondaryGray,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Icon(
                                    Icons.chevron_right_rounded,
                                    color: AstralithColors.secondaryGray,
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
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

class _SegmentButton extends StatelessWidget {
  const _SegmentButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected ? AstralithColors.pureWhite : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.08),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            color: selected
                ? AstralithColors.expenseInk
                : AstralithColors.secondaryGray,
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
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
                    child: sel
                        ? Icon(Icons.check_rounded, color: t.onCard, size: 20)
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
