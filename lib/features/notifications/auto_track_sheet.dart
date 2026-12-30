import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/theme/astralith_colors.dart';
import '../../core/theme/astralith_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/haptics.dart';
import '../../core/widgets/astralith_icon.dart';
import '../../data/models/transaction_record.dart';
import '../../services/notification_transaction_parser.dart';
import '../../state/astralith_providers.dart';

/// Opt-in Auto-Track Notification Setup, Consent & Pending Inbox Sheet.
/// Monitors Bank, E-Wallet, Investment & Crypto notifications locally on-device
/// ONLY when the user grants Android Notification Access & turns Auto-Catat ON.
class AutoTrackSheet extends ConsumerStatefulWidget {
  const AutoTrackSheet({super.key});

  @override
  ConsumerState<AutoTrackSheet> createState() => _AutoTrackSheetState();
}

class _AutoTrackSheetState extends ConsumerState<AutoTrackSheet>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future<void>.microtask(
      () => ref.read(autoTrackProvider.notifier).refreshPermissionAndDrain(),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(autoTrackProvider.notifier).refreshPermissionAndDrain();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    final appState = ref.watch(astralithProvider).valueOrNull;
    final autoState = ref.watch(autoTrackProvider);
    if (appState == null) return const SizedBox.shrink();

    final isId = appState.user.languageCode == 'id';
    final cfg = autoState.settings;
    final granted = autoState.permissionGranted;
    final screenH = MediaQuery.sizeOf(context).height;

    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 540,
          maxHeight: screenH * 0.90,
        ),
        child: Container(
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(AstralithTheme.sheetRadius),
            ),
            border: Border(top: BorderSide(color: p.borderStrong)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Handle & Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 16, 12),
                  child: Column(
                    children: [
                      Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: p.borderStrong,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: (autoState.isFullyActive
                                      ? p.positiveGreen
                                      : AstralithColors.skyCyan)
                                  .withOpacity(0.16),
                              borderRadius: BorderRadius.circular(13),
                            ),
                            alignment: Alignment.center,
                            child: AstralithIcon(
                              AwesomeIcon.autoTrack,
                              size: 20,
                              color: autoState.isFullyActive
                                  ? p.positiveGreen
                                  : AstralithColors.skyCyan,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isId
                                      ? 'Auto-Catat Notifikasi'
                                      : 'Auto-Track Notifications',
                                  style: TextStyle(
                                    color: p.ink,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.3,
                                  ),
                                ),
                                Text(
                                  autoState.isFullyActive
                                      ? (isId
                                          ? 'Aktif · Bank, E-Wallet, Investasi & Lainnya'
                                          : 'Active · Banks, E-Wallets, Invest & More')
                                      : (isId
                                          ? 'Deteksi transaksi otomatis atas izinmu'
                                          : 'Automatic detection with your permission'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: p.inkSecondary,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () {
                              AstralithHaptics.light();
                              Navigator.of(context).pop();
                            },
                            icon: AstralithIcon(
                              AwesomeIcon.closeCircle,
                              size: 20,
                              color: p.inkSecondary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                Divider(height: 1, color: p.divider),

                Flexible(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // 1. Privacy & Consent Card
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: (granted
                                    ? p.positiveGreen
                                    : AstralithColors.warningAmber)
                                .withOpacity(0.11),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: (granted
                                      ? p.positiveGreen
                                      : AstralithColors.warningAmber)
                                  .withOpacity(0.35),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  AstralithIcon(
                                    granted
                                        ? AwesomeIcon.shieldTick
                                        : AwesomeIcon.lock,
                                    size: 18,
                                    color: granted
                                        ? p.positiveGreen
                                        : AstralithColors.warningAmber,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      granted
                                          ? (isId
                                              ? 'Izin Akses Notifikasi Aktif'
                                              : 'Notification Access Granted')
                                          : (isId
                                              ? 'Butuh Izin Akses Notifikasi Android'
                                              : 'Android Notification Access Required'),
                                      style: TextStyle(
                                        color: p.ink,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                isId
                                    ? '100% diproses lokal di HP-mu. Astralith hanya membaca notifikasi transaksi finansial (Bank, E-Wallet, Investasi/Kripto) & otomatis mengabaikan OTP atau promo.'
                                    : '100% processed locally on your phone. Astralith only reads financial transaction alerts (Banks, E-Wallets, Investing/Crypto) and ignores OTPs & promos.',
                                style: TextStyle(
                                  color: p.inkSecondary,
                                  fontSize: 12,
                                  height: 1.4,
                                ),
                              ),
                              if (!granted) ...[
                                const SizedBox(height: 12),
                                SizedBox(
                                  width: double.infinity,
                                  child: ElevatedButton(
                                    onPressed: () async {
                                      AstralithHaptics.medium();
                                      await ref
                                          .read(autoTrackProvider.notifier)
                                          .openPermissionSettings();
                                    },
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: p.pillActiveBg,
                                      foregroundColor: p.pillActiveInk,
                                      elevation: 0,
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 12,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                    child: Text(
                                      isId
                                          ? 'Buka Pengaturan Izin Notifikasi'
                                          : 'Open Notification Access Settings',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),

                        const SizedBox(height: 14),

                        // 2. Master Toggle & Auto-Commit Mode
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: p.surfaceElevated,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: p.border),
                          ),
                          child: Column(
                            children: [
                              SwitchListTile.adaptive(
                                contentPadding: EdgeInsets.zero,
                                title: Text(
                                  isId
                                      ? 'Aktifkan Auto-Catat'
                                      : 'Enable Auto-Track',
                                  style: TextStyle(
                                    color: p.ink,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                subtitle: Text(
                                  isId
                                      ? 'Deteksi otomatis transaksi dari notifikasi HP'
                                      : 'Auto-detect transactions from phone alerts',
                                  style: TextStyle(
                                    color: p.inkSecondary,
                                    fontSize: 11.5,
                                  ),
                                ),
                                value: cfg.enabled,
                                activeColor: p.positiveGreen,
                                onChanged: (v) async {
                                  AstralithHaptics.light();
                                  await ref
                                      .read(autoTrackProvider.notifier)
                                      .updateSettings(cfg.copyWith(enabled: v));
                                  if (v && !granted && context.mounted) {
                                    await ref
                                        .read(autoTrackProvider.notifier)
                                        .openPermissionSettings();
                                  }
                                },
                              ),
                              Divider(height: 1, color: p.divider),
                              SwitchListTile.adaptive(
                                contentPadding: EdgeInsets.zero,
                                title: Text(
                                  isId
                                      ? 'Langsung Simpan Otomatis'
                                      : 'Auto-Save Instantly',
                                  style: TextStyle(
                                    color: p.ink,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                subtitle: Text(
                                  cfg.autoCommit
                                      ? (isId
                                          ? 'Langsung masuk ke saldo & riwayat transaksi'
                                          : 'Commits straight into balance & history')
                                      : (isId
                                          ? 'Masuk kotak konfirmasi dulu sebelum disimpan'
                                          : 'Holds in review inbox for 1-tap approval'),
                                  style: TextStyle(
                                    color: p.inkSecondary,
                                    fontSize: 11.5,
                                  ),
                                ),
                                value: cfg.autoCommit,
                                activeColor: p.positiveGreen,
                                onChanged: (v) {
                                  AstralithHaptics.light();
                                  ref
                                      .read(autoTrackProvider.notifier)
                                      .updateSettings(
                                        cfg.copyWith(autoCommit: v),
                                      );
                                },
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 14),

                        // 3. Monitored Categories Filter Chips
                        Text(
                          isId
                              ? 'SUMBER YANG DIPANTAU'
                              : 'MONITORED SOURCES',
                          style: TextStyle(
                            color: p.inkSecondary,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.9,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _SourceToggleChip(
                              label: isId ? 'Bank (BCA, Mandiri, BRI...)' : 'Banks',
                              selected: cfg.trackBanks,
                              palette: p,
                              onTap: () => ref
                                  .read(autoTrackProvider.notifier)
                                  .updateSettings(
                                    cfg.copyWith(trackBanks: !cfg.trackBanks),
                                  ),
                            ),
                            _SourceToggleChip(
                              label: isId ? 'E-Wallet (GoPay, DANA, OVO...)' : 'E-Wallets',
                              selected: cfg.trackEWallets,
                              palette: p,
                              onTap: () => ref
                                  .read(autoTrackProvider.notifier)
                                  .updateSettings(
                                    cfg.copyWith(
                                      trackEWallets: !cfg.trackEWallets,
                                    ),
                                  ),
                            ),
                            _SourceToggleChip(
                              label: isId
                                  ? 'Investasi & Kripto (Bibit, Stockbit, Pintu...)'
                                  : 'Investing & Crypto',
                              selected: cfg.trackInvestments,
                              palette: p,
                              onTap: () => ref
                                  .read(autoTrackProvider.notifier)
                                  .updateSettings(
                                    cfg.copyWith(
                                      trackInvestments: !cfg.trackInvestments,
                                    ),
                                  ),
                            ),
                            _SourceToggleChip(
                              label: isId
                                  ? 'Semua Aplikasi Finansial'
                                  : 'All Financial Apps',
                              selected: cfg.trackAllApps,
                              palette: p,
                              onTap: () => ref
                                  .read(autoTrackProvider.notifier)
                                  .updateSettings(
                                    cfg.copyWith(
                                      trackAllApps: !cfg.trackAllApps,
                                    ),
                                  ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 18),

                        // 4. Pending Detected Transactions Inbox
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                isId
                                    ? 'TERDETEKSI (${autoState.pendingInbox.length})'
                                    : 'DETECTED INBOX (${autoState.pendingInbox.length})',
                                style: TextStyle(
                                  color: p.inkSecondary,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.9,
                                ),
                              ),
                            ),
                            if (autoState.pendingInbox.isNotEmpty)
                              GestureDetector(
                                onTap: () {
                                  AstralithHaptics.light();
                                  ref
                                      .read(autoTrackProvider.notifier)
                                      .clearAllPending();
                                },
                                child: Text(
                                  isId ? 'Bersihkan' : 'Clear All',
                                  style: const TextStyle(
                                    color: AstralithColors.novaCoral,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),

                        if (autoState.pendingInbox.isEmpty)
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: p.surfaceElevated,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: p.border),
                            ),
                            child: Text(
                              isId
                                  ? 'Belum ada transaksi tertunda. Notifikasi dana masuk/keluar hanya dicatat otomatis ke kartu/dompet yang memang kamu miliki di Astralith — jika tidak ada kartunya, notifikasi otomatis diabaikan.'
                                  : 'No pending transactions yet. Incoming/outgoing alerts are only recorded into matching wallet cards you own in Astralith — unmatched apps are automatically ignored.',
                              style: TextStyle(
                                color: p.inkSecondary,
                                fontSize: 12.5,
                                height: 1.4,
                              ),
                            ),
                          )
                        else
                          ...autoState.pendingInbox.map(
                            (item) => _DetectedTxInboxCard(
                              item: item,
                              appState: appState,
                              palette: p,
                              isId: isId,
                              onConfirm: (cardId) async {
                                AstralithHaptics.success();
                                await ref
                                    .read(autoTrackProvider.notifier)
                                    .confirmPendingItem(
                                      item,
                                      overrideCardId: cardId,
                                    );
                              },
                              onDismiss: () {
                                AstralithHaptics.light();
                                ref
                                    .read(autoTrackProvider.notifier)
                                    .dismissPendingItem(item.id);
                              },
                            ),
                          ),

                        const SizedBox(height: 14),

                        // 5. Quick Simulation Tester (so user can verify Bank/E-Wallet/Invest detection immediately!)
                        Text(
                          isId
                              ? 'UJI DETEKSI INSTAN'
                              : 'TEST INSTANT DETECTION',
                          style: TextStyle(
                            color: p.inkSecondary,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.9,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _SimButton(
                              label: 'GoPay QRIS Rp 28.000',
                              palette: p,
                              onTap: () => _runSim(
                                pkg: 'com.gojek.gopay',
                                cat: 'ewallet',
                                title: 'GoPay',
                                text:
                                    'Pembayaran QRIS di Kopi Kenangan sebesar Rp 28.000 berhasil.',
                                isId: isId,
                              ),
                            ),
                            _SimButton(
                              label: 'myBCA Masuk Rp 1.500.000',
                              palette: p,
                              onTap: () => _runSim(
                                pkg: 'com.bca.mybca.omni.android',
                                cat: 'bank',
                                title: 'myBCA',
                                text:
                                    'Transfer masuk Rp 1.500.000 diterima dari PT Astralith Digital.',
                                isId: isId,
                              ),
                            ),
                            _SimButton(
                              label: 'ShopeePay Masuk Rp 50.000',
                              palette: p,
                              onTap: () => _runSim(
                                pkg: 'com.shopeepay.id',
                                cat: 'ewallet',
                                title: 'ShopeePay',
                                text:
                                    'Dana masuk Rp 50.000 ke ShopeePay kamu berhasil diterima.',
                                isId: isId,
                              ),
                            ),
                            _SimButton(
                              label: 'Bibit Investasi Rp 500.000',
                              palette: p,
                              onTap: () => _runSim(
                                pkg: 'com.bibit.bibitid',
                                cat: 'investment',
                                title: 'Bibit',
                                text:
                                    'Pembelian Reksadana Pasar Uang sebesar Rp 500.000 berhasil.',
                                isId: isId,
                              ),
                            ),
                          ],
                        ),
                      ],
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

  Future<void> _runSim({
    required String pkg,
    required String cat,
    required String title,
    required String text,
    required bool isId,
  }) async {
    AstralithHaptics.medium();
    final detected =
        await ref.read(autoTrackProvider.notifier).simulateNotification(
              packageName: pkg,
              sourceCategory: cat,
              title: title,
              text: text,
            );
    if (!mounted) return;
    if (detected == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            backgroundColor: AstralithColors.warningAmber,
            content: Text(
              isId
                  ? 'Diabaikan: kamu belum punya kartu $title di daftar dompet Astralith.'
                  : 'Ignored: you do not have a $title card in your Astralith wallets.',
              style: const TextStyle(
                color: AstralithColors.obsidianBg,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        );
      return;
    }
    final autoCommit = ref.read(autoTrackProvider).settings.autoCommit;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: AstralithColors.vibrantGreen,
          content: Text(
            autoCommit
                ? (isId
                    ? 'Tercatat otomatis: ${detected.merchantName}'
                    : 'Auto-saved: ${detected.merchantName}')
                : (isId
                    ? 'Terdeteksi! Ketuk Simpan di daftar di atas.'
                    : 'Detected! Tap Save in the inbox above.'),
            style: const TextStyle(
              color: AstralithColors.obsidianBg,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      );
  }
}

class _SourceToggleChip extends StatelessWidget {
  const _SourceToggleChip({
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
      onTap: () {
        AstralithHaptics.light();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? palette.pillActiveBg : palette.surfaceElevated,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? Colors.transparent : palette.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AstralithIcon(
              selected ? AwesomeIcon.tickCircle : AwesomeIcon.addCircle,
              size: 13,
              color: selected ? palette.pillActiveInk : palette.inkSecondary,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  color: selected ? palette.pillActiveInk : palette.ink,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetectedTxInboxCard extends StatelessWidget {
  const _DetectedTxInboxCard({
    required this.item,
    required this.appState,
    required this.palette,
    required this.isId,
    required this.onConfirm,
    required this.onDismiss,
  });

  final DetectedNotificationTx item;
  final AstralithState appState;
  final AstralithPalette palette;
  final bool isId;
  final ValueChanged<String?> onConfirm;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final isIncome = item.type == TransactionType.income;
    final matchedCard = item.matchedCardId != null
        ? appState.cardsById[item.matchedCardId!]
        : null;
    final dispAmt = CurrencyFormatter.convert(
      amount: item.amount,
      fromCurrency: item.currency,
      toCurrency: appState.displayCurrency,
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: palette.surfaceElevated,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: (isIncome
                          ? palette.positiveGreen
                          : AstralithColors.novaCoral)
                      .withOpacity(0.16),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  item.sourceAppName,
                  style: TextStyle(
                    color: isIncome
                        ? palette.positiveGreen
                        : AstralithColors.novaCoral,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${appState.strings.categoryLabel(item.category)} · ${DateFormat('HH:mm').format(item.timestamp)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: palette.inkSecondary,
                    fontSize: 11,
                  ),
                ),
              ),
              Text(
                CurrencyFormatter.formatTransactionRow(
                  dispAmt,
                  currency: appState.displayCurrency,
                  isIncome: isIncome,
                  languageCode: appState.user.languageCode,
                  compact: true,
                ),
                style: AstralithTheme.numericStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: isIncome ? palette.positiveGreen : palette.ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            item.merchantName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: palette.ink,
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (matchedCard != null) ...[
            const SizedBox(height: 2),
            Text(
              '${isId ? 'Dompet' : 'Card'}: ${matchedCard.label}',
              style: TextStyle(
                color: palette.inkSecondary,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: () => onConfirm(matchedCard?.id),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AstralithColors.vibrantGreen,
                    foregroundColor: AstralithColors.obsidianBg,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    isId ? 'Simpan ke Dompet' : 'Save Transaction',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: onDismiss,
                style: OutlinedButton.styleFrom(
                  foregroundColor: palette.inkSecondary,
                  side: BorderSide(color: palette.borderStrong),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  isId ? 'Abaikan' : 'Dismiss',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SimButton extends StatelessWidget {
  const _SimButton({
    required this.label,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final AstralithPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: palette.surfaceElevated,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: palette.border),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: palette.ink,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}
