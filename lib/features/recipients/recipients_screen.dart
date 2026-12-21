import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/astralith_colors.dart';
import '../../core/theme/astralith_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/haptics.dart';
import '../../core/utils/wallet_brand_registry.dart';
import '../../core/widgets/astralith_icon.dart';
import '../../core/widgets/merchant_avatar.dart';
import '../../core/widgets/smooth_segmented_control.dart';
import '../../core/widgets/wallet_brand_badge.dart';
import '../../data/models/recipient.dart';
import '../../data/models/wallet_card.dart';
import '../../services/phone_contacts_service.dart';
import '../../services/privacy_mode_service.dart';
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

  void _openWalletTransferSheet(WalletCard destinationCard) {
    AstralithHaptics.light();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withOpacity(0.55),
      builder: (_) => SendRequestSheet(
        initialMode: widget.initialMode,
        destinationCard: destinationCard,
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
    final isId = state.user.languageCode == 'id';
    final privacyMode = ref.watch(privacyModeProvider);
    final frequent = state.recipients
        .where((r) => r.isFrequent && !r.isOwnAccount)
        .take(6)
        .toList();

    final q = _searchQuery.trim().toLowerCase();
    // Tab 0 ("Sesama Dompet") reads DIRECTLY from live `state.cards` so every
    // wallet is always up-to-date and guaranteed to credit the destination card!
    final filteredOwnCards = state.cards.where((c) {
      if (q.isEmpty) return true;
      return c.label.toLowerCase().contains(q) || c.lastFour.contains(q);
    }).toList();

    final filteredContacts = state.recipients.where((r) {
      if (r.isOwnAccount) return false;
      if (q.isNotEmpty) {
        return r.name.toLowerCase().contains(q) ||
            r.bankName.toLowerCase().contains(q) ||
            r.accountLastFour.contains(q) ||
            (r.handle ?? '').toLowerCase().contains(q);
      }
      return true;
    }).toList();

    final p = AstralithPalette.of(context);
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final collapseTopSection = _showSearch || keyboardOpen;
    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Header: Back + "Transfer" (left), pill "Add" (right)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 20, 10),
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
                      style: AstralithTheme.displayStyle(
                        color: p.ink,
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.7,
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

            // 2. Collapsible Transfer Context Banner + Frequent Contacts Grid
            // Automatically collapses when Search is open or keyboard appears so
            // the Search TextField & results ALWAYS stay clearly visible above the keyboard!
            AnimatedCrossFade(
              duration: const Duration(milliseconds: 220),
              sizeCurve: Curves.easeOutCubic,
              crossFadeState: collapseTopSection
                  ? CrossFadeState.showSecond
                  : CrossFadeState.showFirst,
              secondChild: const SizedBox.shrink(),
              firstChild: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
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

                  // 2b. User's own saved frequent contacts (high-contrast in Light & Dark!)
                  if (frequent.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: frequent.length,
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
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
                                    color: p.surface,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: rec.colorTheme.primary
                                          .withOpacity(0.85),
                                      width: 2,
                                    ),
                                  ),
                                  child: MerchantAvatar(
                                    name: rec.name,
                                    size: 50,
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

                  const SizedBox(height: 14),
                ],
              ),
            ),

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
                              labels: [
                                isId ? 'Sesama Dompet' : 'My Wallets',
                                s.contactsAndTargets,
                              ],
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

                    // Direct Wallet-to-Wallet Quick Action Banner on Tab 0
                    if (_segmentIndex == 0 && state.cards.length >= 2)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                        child: Material(
                          color: p.positiveGreen
                              .withOpacity(p.isDark ? 0.14 : 0.10),
                          borderRadius: BorderRadius.circular(16),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () =>
                                _openWalletTransferSheet(state.cards[1]),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 11,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: p.positiveGreen.withOpacity(0.32),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      color: p.positiveGreen.withOpacity(0.18),
                                      borderRadius: BorderRadius.circular(11),
                                    ),
                                    alignment: Alignment.center,
                                    child: AstralithIcon(
                                      AwesomeIcon.swap,
                                      size: 18,
                                      color: p.positiveGreen,
                                    ),
                                  ),
                                  const SizedBox(width: 11),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          isId
                                              ? 'Pindah Saldo Sesama Dompet'
                                              : 'Transfer Between My Wallets',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: p.ink,
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        Text(
                                          isId
                                              ? 'Pilih dompet asal & tujuan langsung tanpa biaya'
                                              : 'Pick source & destination wallet in 1 step',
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
                                  const SizedBox(width: 6),
                                  AstralithIcon(
                                    AwesomeIcon.arrowRight,
                                    size: 16,
                                    color: p.positiveGreen,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),

                    // Phone Contacts Sync Action Strip on the "Contacts & Targets" tab
                    if (_segmentIndex == 1)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                        child: Material(
                          color: AstralithColors.skyCyan
                              .withOpacity(p.isDark ? 0.14 : 0.10),
                          borderRadius: BorderRadius.circular(16),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () {
                              AstralithHaptics.light();
                              _showPhoneContactsSyncSheet(context, isId);
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 11,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: AstralithColors.skyCyan
                                      .withOpacity(0.32),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      color: AstralithColors.skyCyan
                                          .withOpacity(0.18),
                                      borderRadius: BorderRadius.circular(11),
                                    ),
                                    alignment: Alignment.center,
                                    child: const Icon(
                                      Icons.contacts_rounded,
                                      size: 18,
                                      color: AstralithColors.skyCyan,
                                    ),
                                  ),
                                  const SizedBox(width: 11),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          isId
                                              ? 'Sinkron Kontak HP'
                                              : 'Sync Phone Contacts',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: p.ink,
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        Text(
                                          isId
                                              ? 'Impor kontak tujuan langsung dari buku telepon'
                                              : 'Import recipients directly from your address book',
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
                                  const SizedBox(width: 6),
                                  const Icon(
                                    Icons.sync_rounded,
                                    size: 18,
                                    color: AstralithColors.skyCyan,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),

                    Expanded(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        child: _segmentIndex == 0
                            ? (filteredOwnCards.isEmpty
                                ? Center(
                                    key: const ValueKey('empty_own_wallets'),
                                    child: Padding(
                                      padding: const EdgeInsets.all(28),
                                      child: Text(
                                        isId
                                            ? 'Belum ada dompet yang cocok.'
                                            : 'No matching wallets found.',
                                        style: TextStyle(
                                          color: p.inkSecondary,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                    ),
                                  )
                                : ListView.separated(
                                    key: const ValueKey('own_wallets_list'),
                                    padding: const EdgeInsets.fromLTRB(
                                      20,
                                      4,
                                      20,
                                      28,
                                    ),
                                    itemCount: filteredOwnCards.length,
                                    separatorBuilder: (_, __) => Divider(
                                      height: 1,
                                      indent: 58,
                                      color: p.divider,
                                    ),
                                    itemBuilder: (context, index) {
                                      final card = filteredOwnCards[index];
                                      final brand =
                                          WalletBrandRegistry.match(card.label);
                                      final bal = CurrencyFormatter.convert(
                                        amount: card.balance,
                                        fromCurrency: card.currency,
                                        toCurrency: state.displayCurrency,
                                      );
                                      final balStr = privacyMode
                                          ? PrivacyModeService.maskedAmount(
                                              state.displayCurrency,
                                            )
                                          : CurrencyFormatter.formatInline(
                                              bal,
                                              currency: state.displayCurrency,
                                              languageCode:
                                                  state.user.languageCode,
                                              compact: true,
                                            );
                                      return InkWell(
                                        onTap: () {
                                          if (state.cards.length < 2) {
                                            AstralithHaptics.error();
                                            ScaffoldMessenger.of(context)
                                              ..hideCurrentSnackBar()
                                              ..showSnackBar(
                                                SnackBar(
                                                  content: Text(
                                                    isId
                                                        ? 'Tambahkan minimal 2 dompet di menu Kartu untuk transfer sesama dompet.'
                                                        : 'Add at least 2 wallets in Cards to transfer between wallets.',
                                                  ),
                                                  behavior:
                                                      SnackBarBehavior.floating,
                                                ),
                                              );
                                            return;
                                          }
                                          _openWalletTransferSheet(card);
                                        },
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
                                                Container(
                                                  width: 44,
                                                  height: 44,
                                                  decoration: BoxDecoration(
                                                    color: card
                                                        .colorTheme.primary
                                                        .withOpacity(0.18),
                                                    shape: BoxShape.circle,
                                                  ),
                                                  alignment: Alignment.center,
                                                  child: AstralithIcon(
                                                    AwesomeIcon.wallet,
                                                    size: 20,
                                                    color: card
                                                        .colorTheme.primary,
                                                  ),
                                                ),
                                              const SizedBox(width: 14),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      card.label,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        color: p.ink,
                                                        fontSize: 15.5,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      card.isFrozen
                                                          ? s.frozenBadge
                                                          : '${isId ? 'Saldo' : 'Balance'} · $balStr',
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        color: card.isFrozen
                                                            ? AstralithColors
                                                                .errorRed
                                                            : p.inkSecondary,
                                                        fontSize: 12.5,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 10,
                                                  vertical: 5,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: p.surfaceElevated,
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                  border: Border.all(
                                                    color: p.border,
                                                  ),
                                                ),
                                                child: Text(
                                                  isId ? 'Tujuan' : 'Transfer',
                                                  style: TextStyle(
                                                    color: p.ink,
                                                    fontSize: 11.5,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  ))
                            : (filteredContacts.isEmpty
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
                                          Wrap(
                                            spacing: 8,
                                            runSpacing: 8,
                                            alignment: WrapAlignment.center,
                                            children: [
                                              OutlinedButton.icon(
                                                onPressed: () {
                                                  AstralithHaptics.light();
                                                  _showPhoneContactsSyncSheet(
                                                    context,
                                                    isId,
                                                  );
                                                },
                                                icon: const Icon(
                                                  Icons.contacts_rounded,
                                                  size: 16,
                                                ),
                                                label: Text(
                                                  isId
                                                      ? 'Sinkron Kontak HP'
                                                      : 'Sync Contacts',
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                                style: OutlinedButton.styleFrom(
                                                  foregroundColor:
                                                      AstralithColors.skyCyan,
                                                  side: BorderSide(
                                                    color: AstralithColors
                                                        .skyCyan
                                                        .withOpacity(0.55),
                                                  ),
                                                  shape: RoundedRectangleBorder(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                      18,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              ElevatedButton(
                                                onPressed: () {
                                                  AstralithHaptics.light();
                                                  _showAddRecipientSheet(
                                                    context,
                                                  );
                                                },
                                                style: ElevatedButton.styleFrom(
                                                  backgroundColor:
                                                      p.pillActiveBg,
                                                  foregroundColor:
                                                      p.pillActiveInk,
                                                  shape: RoundedRectangleBorder(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                      18,
                                                    ),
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
                                        ],
                                      ),
                                    ),
                                  )
                                : ListView.separated(
                                    key: ValueKey('rec_tab_$_segmentIndex'),
                                    padding: const EdgeInsets.fromLTRB(
                                      20,
                                      4,
                                      20,
                                      28,
                                    ),
                                    itemCount: filteredContacts.length,
                                    separatorBuilder: (_, __) => Divider(
                                      height: 1,
                                      indent: 58,
                                      color: p.divider,
                                    ),
                                    itemBuilder: (context, index) {
                                      final rec = filteredContacts[index];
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
                                                  dotColor:
                                                      rec.colorTheme.primary,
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
                                                        fontWeight:
                                                            FontWeight.w600,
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
                                            borderRadius:
                                                BorderRadius.circular(16),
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
                                  )),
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

  void _showPhoneContactsSyncSheet(BuildContext context, bool isId) {
    showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _PhoneContactsSyncSheet(isId: isId),
    ).then((importedCount) {
      if (!mounted || importedCount == null || importedCount <= 0) return;
      setState(() => _segmentIndex = 1);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              isId
                  ? '$importedCount kontak HP berhasil disinkronkan!'
                  : '$importedCount phone contacts synced!',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
    });
  }
}

/// Interactive Opt-In Phone Contacts Sync Sheet (multi-select or single-pick mode).
class _PhoneContactsSyncSheet extends ConsumerStatefulWidget {
  const _PhoneContactsSyncSheet({
    required this.isId,
    this.singlePick = false,
  });

  final bool isId;
  final bool singlePick;

  @override
  ConsumerState<_PhoneContactsSyncSheet> createState() =>
      _PhoneContactsSyncSheetState();
}

class _PhoneContactsSyncSheetState
    extends ConsumerState<_PhoneContactsSyncSheet> {
  bool _loading = true;
  bool _permissionGranted = false;
  bool _syncing = false;
  List<PhoneContact> _contacts = const [];
  final Set<String> _selectedKeys = <String>{};
  String _query = '';
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _initAndLoad(requestIfNeeded: true);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _initAndLoad({required bool requestIfNeeded}) async {
    setState(() => _loading = true);
    var granted = await PhoneContactsService.instance.hasPermission();
    if (!granted && requestIfNeeded) {
      granted = await PhoneContactsService.instance.requestPermission();
    }
    if (!mounted) return;
    if (!granted) {
      setState(() {
        _permissionGranted = false;
        _loading = false;
      });
      return;
    }
    final list = await PhoneContactsService.instance.fetchContacts();
    if (!mounted) return;
    setState(() {
      _permissionGranted = true;
      _contacts = list;
      _loading = false;
    });
  }

  Future<void> _importSelected(List<Recipient> existing) async {
    if (_syncing || _selectedKeys.isEmpty) return;
    setState(() => _syncing = true);
    try {
      final toImport = _contacts
          .where(
            (c) =>
                _selectedKeys.contains(c.uniqueKey) &&
                !PhoneContactsService.isAlreadySynced(c, existing),
          )
          .toList();
      final notifier = ref.read(astralithProvider.notifier);
      final themes = CardColorTheme.values;
      int imported = 0;
      for (int i = 0; i < toImport.length; i++) {
        final c = toImport[i];
        final colorIdx =
            c.name.codeUnits.fold<int>(0, (acc, v) => acc + v) % themes.length;
        await notifier.addRecipient(
          name: c.name,
          handle: c.phone,
          bankName: widget.isId ? 'Kontak HP' : 'Phone Contact',
          lastFour: c.lastFour,
          colorTheme: themes[colorIdx],
          isOwnAccount: false,
        );
        imported++;
      }
      AstralithHaptics.success();
      if (mounted) Navigator.of(context).pop(imported);
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    final isId = widget.isId;
    final state = ref.watch(astralithProvider).valueOrNull;
    final existing = state?.recipients ?? const <Recipient>[];

    final q = _query.trim().toLowerCase();
    final visible = _contacts.where((c) {
      if (q.isEmpty) return true;
      return c.name.toLowerCase().contains(q) ||
          c.phone.toLowerCase().contains(q);
    }).toList();

    final unsyncedVisible = visible
        .where((c) => !PhoneContactsService.isAlreadySynced(c, existing))
        .toList();
    final allVisibleSelected = unsyncedVisible.isNotEmpty &&
        unsyncedVisible.every((c) => _selectedKeys.contains(c.uniqueKey));

    final mq = MediaQuery.of(context);
    final bottomInset = mq.viewInsets.bottom;
    final maxH = (mq.size.height - bottomInset - mq.padding.top - 24)
        .clamp(280.0, mq.size.height * 0.86);

    return AnimatedPadding(
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOut,
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Container(
          constraints: BoxConstraints(maxHeight: maxH),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(AstralithTheme.sheetRadius),
            ),
            border: Border(top: BorderSide(color: p.borderStrong)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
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
          const SizedBox(height: 14),
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AstralithColors.skyCyan.withOpacity(0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.contacts_rounded,
                  size: 20,
                  color: AstralithColors.skyCyan,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.singlePick
                          ? (isId ? 'Pilih dari Kontak HP' : 'Pick Contact')
                          : (isId
                              ? 'Sinkron Kontak HP'
                              : 'Sync Phone Contacts'),
                      style: TextStyle(
                        color: p.ink,
                        fontSize: 17.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      _permissionGranted
                          ? (isId
                              ? '${_contacts.length} kontak ditemukan · 100% lokal di HP'
                              : '${_contacts.length} contacts found · 100% on-device')
                          : (isId
                              ? 'Izin baca kontak hanya untuk memilih tujuan transfer'
                              : 'Read-only access to pick transfer recipients'),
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
              if (!widget.singlePick &&
                  _permissionGranted &&
                  unsyncedVisible.isNotEmpty)
                TextButton(
                  onPressed: () {
                    AstralithHaptics.light();
                    setState(() {
                      if (allVisibleSelected) {
                        for (final c in unsyncedVisible) {
                          _selectedKeys.remove(c.uniqueKey);
                        }
                      } else {
                        for (final c in unsyncedVisible) {
                          _selectedKeys.add(c.uniqueKey);
                        }
                      }
                    });
                  },
                  child: Text(
                    allVisibleSelected
                        ? (isId ? 'Batal Semua' : 'Clear')
                        : (isId ? 'Pilih Semua' : 'Select All'),
                    style: const TextStyle(
                      color: AstralithColors.skyCyan,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),

          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 42),
              child: Center(
                child: CircularProgressIndicator(
                  color: AstralithColors.skyCyan,
                ),
              ),
            )
          else if (!_permissionGranted)
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: p.surfaceElevated,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: p.border),
              ),
              child: Column(
                children: [
                  const Icon(
                    Icons.lock_person_rounded,
                    size: 36,
                    color: AstralithColors.skyCyan,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    isId
                        ? 'Izin Akses Kontak Diperlukan'
                        : 'Contacts Permission Required',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: p.ink,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    isId
                        ? 'Astralith hanya membaca nama & nomor telepon secara lokal untuk daftar tujuan transfer. Data kontak tidak pernah dibagikan.'
                        : 'Astralith reads contact names & phone numbers locally on your phone for transfer targets. Your contacts are never shared.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: p.inkSecondary,
                      fontSize: 12.5,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () async {
                            await PhoneContactsService.instance
                                .openAppSettings();
                          },
                          style: OutlinedButton.styleFrom(
                            foregroundColor: p.ink,
                            side: BorderSide(color: p.borderStrong),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: Text(
                            isId ? 'Buka Pengaturan' : 'Open Settings',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () =>
                              _initAndLoad(requestIfNeeded: true),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: p.pillActiveBg,
                            foregroundColor: p.pillActiveInk,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: Text(
                            isId ? 'Izinkan Kontak' : 'Allow Access',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            )
          else ...[
            TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _query = v),
              style: TextStyle(color: p.ink, fontSize: 14),
              decoration: InputDecoration(
                hintText: isId
                    ? 'Cari nama atau nomor telepon...'
                    : 'Search name or phone number...',
                hintStyle: TextStyle(color: p.inkTertiary, fontSize: 13.5),
                prefixIcon: Padding(
                  padding: const EdgeInsets.all(11),
                  child: AstralithIcon(
                    AwesomeIcon.search,
                    size: 17,
                    color: p.inkSecondary,
                  ),
                ),
                isDense: true,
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
            const SizedBox(height: 10),
            if (visible.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 34),
                child: Text(
                  isId
                      ? 'Tidak ada kontak yang cocok.'
                      : 'No matching contacts found.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: p.inkSecondary, fontSize: 13.5),
                ),
              )
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: visible.length,
                  separatorBuilder: (_, __) => Divider(
                    height: 1,
                    indent: 52,
                    color: p.divider,
                  ),
                  itemBuilder: (_, idx) {
                    final c = visible[idx];
                    final synced =
                        PhoneContactsService.isAlreadySynced(c, existing);
                    final checked = _selectedKeys.contains(c.uniqueKey);

                    return InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () {
                        AstralithHaptics.light();
                        if (widget.singlePick) {
                          Navigator.of(context).pop(c);
                          return;
                        }
                        if (synced) return;
                        setState(() {
                          if (checked) {
                            _selectedKeys.remove(c.uniqueKey);
                          } else {
                            _selectedKeys.add(c.uniqueKey);
                          }
                        });
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            MerchantAvatar(
                              name: c.name,
                              size: 40,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    c.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: p.ink,
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    c.phone,
                                    maxLines: 1,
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
                            if (widget.singlePick)
                              Icon(
                                Icons.add_circle_outline_rounded,
                                size: 20,
                                color: p.inkSecondary,
                              )
                            else if (synced)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: p.positiveGreen.withOpacity(0.16),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  isId ? 'Tersinkron' : 'Synced',
                                  style: TextStyle(
                                    color: p.positiveGreen,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              )
                            else
                              Icon(
                                checked
                                    ? Icons.check_circle_rounded
                                    : Icons.radio_button_unchecked_rounded,
                                size: 22,
                                color: checked
                                    ? AstralithColors.skyCyan
                                    : p.inkTertiary,
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            if (!widget.singlePick) ...[
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: (_selectedKeys.isEmpty || _syncing)
                    ? null
                    : () => _importSelected(existing),
                style: ElevatedButton.styleFrom(
                  backgroundColor: p.pillActiveBg,
                  foregroundColor: p.pillActiveInk,
                  disabledBackgroundColor: p.surfaceElevated,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: _syncing
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: p.pillActiveInk,
                        ),
                      )
                    : Text(
                        _selectedKeys.isEmpty
                            ? (isId
                                ? 'Pilih Kontak untuk Disinkronkan'
                                : 'Select Contacts to Sync')
                            : (isId
                                ? 'Sinkronkan ${_selectedKeys.length} Kontak'
                                : 'Sync ${_selectedKeys.length} Contacts'),
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
              ),
            ],
          ],
        ],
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
  final _bankCtrl = TextEditingController(text: 'BCA');
  late final TextEditingController _lastFourCtrl;
  CardColorTheme _theme = CardColorTheme.blue;

  @override
  void initState() {
    super.initState();
    _lastFourCtrl = TextEditingController(
      text: (1000 + Random().nextInt(8999)).toString(),
    );
  }

  Future<void> _pickSinglePhoneContact(bool isId) async {
    AstralithHaptics.light();
    final picked = await showModalBottomSheet<PhoneContact>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _PhoneContactsSyncSheet(
        isId: isId,
        singlePick: true,
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _nameCtrl.text = picked.name;
      _handleCtrl.text = picked.phone;
      _lastFourCtrl.text = picked.lastFour;
      if (_bankCtrl.text.trim().isEmpty || _bankCtrl.text.trim() == 'Chase') {
        _bankCtrl.text = isId ? 'Kontak HP' : 'Phone Contact';
      }
    });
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
            Row(
              children: [
                Expanded(
                  child: Text(
                    s.addRecipientTitle,
                    style: TextStyle(
                      color: p.ink,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () => _pickSinglePhoneContact(
                    state.user.languageCode == 'id',
                  ),
                  icon: const Icon(Icons.contacts_rounded, size: 15),
                  label: Text(
                    state.user.languageCode == 'id'
                        ? 'Kontak HP'
                        : 'Contacts',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AstralithColors.skyCyan,
                    side: BorderSide(
                      color: AstralithColors.skyCyan.withOpacity(0.50),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ],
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
            const SizedBox(height: 16),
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
                      isOwnAccount: false,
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
