import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../core/theme/astralith_colors.dart';
import '../../core/utils/haptics.dart';
import '../../core/widgets/astralith_icon.dart';

/// Persists whether the user has completed the first-time interactive walkthrough.
class AppTutorialStorage {
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(
      encryptedSharedPreferences: true,
      resetOnError: true,
    ),
  );
  static const _key = 'astralith_onboarding_tour_seen_v1';

  static Future<bool> hasSeen() async {
    try {
      final val = await _storage.read(key: _key);
      return val == '1';
    } catch (_) {
      return false;
    }
  }

  static Future<void> markSeen() async {
    try {
      await _storage.write(key: _key, value: '1');
    } catch (_) {
      // Non-fatal
    }
  }
}

class _TutorialStepData {
  const _TutorialStepData({
    required this.tabIndex,
    required this.icon,
    required this.accent,
    required this.badgeId,
    required this.badgeEn,
    required this.titleId,
    required this.titleEn,
    required this.bodyId,
    required this.bodyEn,
    required this.tipsId,
    required this.tipsEn,
    required this.alignment,
  });

  final int tabIndex; // 0 = Insights, 1 = Home, 2 = Cards
  final AwesomeIcon icon;
  final Color accent;
  final String badgeId;
  final String badgeEn;
  final String titleId;
  final String titleEn;
  final String bodyId;
  final String bodyEn;
  final List<String> tipsId;
  final List<String> tipsEn;
  final Alignment alignment;
}

/// Interactive Tab-Synced First-Time Tutorial Overlay (v2.2.0)
/// Animates the live app tabs behind a smoked-glass titanium guide card.
class AppTutorialOverlay extends StatefulWidget {
  const AppTutorialOverlay({
    super.key,
    required this.languageCode,
    required this.onSwitchTab,
    required this.onFinish,
  });

  final String languageCode;
  final Future<void> Function(int tabIndex) onSwitchTab;
  final VoidCallback onFinish;

  @override
  State<AppTutorialOverlay> createState() => _AppTutorialOverlayState();
}

class _AppTutorialOverlayState extends State<AppTutorialOverlay>
    with SingleTickerProviderStateMixin {
  int _step = 0;
  late final AnimationController _fadeCtrl;

  static const List<_TutorialStepData> _steps = [
    _TutorialStepData(
      tabIndex: 1,
      icon: AwesomeIcon.home,
      accent: AstralithColors.solarYellow,
      badgeId: 'Langkah 1 · Beranda',
      badgeEn: 'Step 1 · Home',
      titleId: 'Catat transaksi dalam 5 detik',
      titleEn: 'Log spending in five seconds',
      bodyId:
          'Total saldo seluruh dompet aktif tampil di sini. Ketuk Kirim untuk pengeluaran atau transfer, Minta untuk pemasukan, dan tarik panel putih di bawah untuk melihat & mencari riwayat transaksi.',
      bodyEn:
          'Your total active balance lives here. Tap Send for expenses or transfers, Request for income, and pull up the white sheet below to browse or filter transactions.',
      tipsId: ['Kirim & Minta cepat', 'Kalkulator di papan angka', 'Geser kanan/kiri pindah tab'],
      tipsEn: ['Quick Send & Request', 'Built-in keypad math', 'Swipe to switch tabs'],
      alignment: Alignment.center,
    ),
    _TutorialStepData(
      tabIndex: 1,
      icon: AwesomeIcon.receipt,
      accent: AstralithColors.solarYellow,
      badgeId: 'Langkah 2 · Scan Struk OCR',
      badgeEn: 'Step 2 · Receipt OCR',
      titleId: 'Foto struk belanja, otomatis terisi',
      titleEn: 'Snap receipts, auto-fill totals',
      bodyId:
          'Ketuk ikon struk di pojok kanan atas Beranda (atau di tab Analitik) lalu foto/pilih struk dari galeri. Nama toko, nominal total, dan kategori terbaca 100% di HP tanpa internet.',
      bodyEn:
          'Tap the receipt icon in the top bar (or inside Insights) to snap or pick a receipt. Merchant name, total, and category are read 100% on-device with no internet required.',
      tipsId: ['Mendukung struk banyak item', '100% offline & privat', 'Bisa edit sebelum simpan'],
      tipsEn: ['Multi-item receipt ready', '100% offline & private', 'Editable before saving'],
      alignment: Alignment.center,
    ),
    _TutorialStepData(
      tabIndex: 2,
      icon: AwesomeIcon.cards,
      accent: AstralithColors.skyCyan,
      badgeId: 'Langkah 3 · Kartu & Dompet Kaca',
      badgeEn: 'Step 3 · Glass Wallet',
      titleId: 'Semua bank & e-wallet di satu kantong',
      titleEn: 'All banks & e-wallets in one pocket',
      bodyId:
          'Ketuk + Kartu lalu ketik GoPay, DANA, OVO, BCA, Mandiri, atau PayPal — warna dan logo resminya otomatis menyesuaikan. Ketuk dompet kaca untuk membuka semua kartu, atur batas bulanan, atau bekukan kartu.',
      bodyEn:
          'Tap + Add Card and type GoPay, DANA, BCA, or PayPal — official logos and card themes match automatically. Tap the glass wallet to expand cards, set monthly budgets, or freeze a card.',
      tipsId: ['44+ logo bank & e-wallet', 'Batas anggaran per kartu', 'Transfer antar dompet sendiri'],
      tipsEn: ['44+ official logos', 'Per-card monthly limits', 'Own-wallet transfers'],
      alignment: Alignment.bottomCenter,
    ),
    _TutorialStepData(
      tabIndex: 0,
      icon: AwesomeIcon.insights,
      accent: AstralithColors.vibrantGreen,
      badgeId: 'Langkah 4 · Analitik & Alat Keuangan',
      badgeEn: 'Step 4 · Insights & Tools',
      titleId: 'Target tabungan, utang & tagihan rutin',
      titleEn: 'Goals, debts & recurring bills',
      bodyId:
          'Di tab Analitik & Anggaran, kamu bisa memantau grafik pengeluaran Mingguan/Bulanan/Tahunan, menyisihkan Target Tabungan, mencatat Utang & Piutang, menjadwalkan Tagihan Berulang, serta mengunduh laporan CSV/PDF.',
      bodyEn:
          'Inside Insights, track Weekly/Monthly/Yearly charts, grow Savings Goals, log Debts & Loans, automate Recurring Bills, and export clean CSV or PDF reports.',
      tipsId: ['Target Tabungan', 'Utang & Piutang', 'Tagihan Berulang', 'Ekspor CSV & PDF'],
      tipsEn: ['Savings Goals', 'Debts & Loans', 'Recurring Bills', 'CSV & PDF Export'],
      alignment: Alignment.bottomCenter,
    ),
    _TutorialStepData(
      tabIndex: 1,
      icon: AwesomeIcon.shieldTick,
      accent: AstralithColors.mintEmerald,
      badgeId: 'Langkah 5 · Keamanan & Pengaturan',
      badgeEn: 'Step 5 · Security & Backup',
      titleId: 'Terenkripsi lokal, bebas atur sendiri',
      titleEn: 'Encrypted locally, fully under your control',
      bodyId:
          'Ketuk foto profil di kiri atas Beranda kapan saja untuk mengaktifkan kunci PIN 6-digit / Sidik Jari, pengingat harian, sinkronisasi Supabase Cloud, backup file .json lokal, atau memutar ulang panduan ini.',
      bodyEn:
          'Tap your profile avatar at the top-left anytime to enable 6-digit PIN / Biometrics, daily smart reminders, optional Supabase Cloud sync, local .json backups, or replay this guide.',
      tipsId: ['SQLCipher AES-256', 'PIN & Biometrik', 'Backup .json & Cloud'],
      tipsEn: ['SQLCipher AES-256', 'PIN & Biometrics', '.json Backup & Cloud'],
      alignment: Alignment.center,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _fadeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    )..forward();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.onSwitchTab(_steps[_step].tabIndex);
    });
  }

  @override
  void dispose() {
    _fadeCtrl.dispose();
    super.dispose();
  }

  void _goToStep(int next) {
    if (next < 0 || next >= _steps.length) return;
    AstralithHaptics.light();
    setState(() => _step = next);
    widget.onSwitchTab(_steps[next].tabIndex);
  }

  Future<void> _close({bool returnHome = true}) async {
    AstralithHaptics.success();
    await AppTutorialStorage.markSeen();
    if (returnHome) {
      await widget.onSwitchTab(1);
    }
    if (mounted) {
      await _fadeCtrl.reverse();
      widget.onFinish();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isId = widget.languageCode == 'id';
    final data = _steps[_step];
    final isLast = _step == _steps.length - 1;

    return FadeTransition(
      opacity: CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOutCubic),
      child: Material(
        color: Colors.transparent,
        child: Stack(
          children: [
            // Soft dimmed frosted scrim so the live app tabs remain subtly visible behind!
            Positioned.fill(
              child: GestureDetector(
                onTap: () {},
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                  child: Container(
                    color: Colors.black.withOpacity(0.62),
                  ),
                ),
              ),
            ),

            SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final compact = constraints.maxWidth < 360;
                  final hPad = compact ? 16.0 : 20.0;

                  return Padding(
                    padding: EdgeInsets.fromLTRB(
                      hPad,
                      12,
                      hPad,
                      data.alignment == Alignment.bottomCenter ? 24 : 20,
                    ),
                    child: Align(
                      alignment: data.alignment,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: 440,
                          maxHeight: constraints.maxHeight - 36,
                        ),
                        child: GestureDetector(
                          onHorizontalDragEnd: (details) {
                            final vx = details.primaryVelocity ?? 0;
                            if (vx < -220 && !isLast) {
                              _goToStep(_step + 1);
                            } else if (vx > 220 && _step > 0) {
                              _goToStep(_step - 1);
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.all(1.1),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(28),
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  data.accent.withOpacity(0.55),
                                  Colors.white.withOpacity(0.14),
                                  Colors.white.withOpacity(0.05),
                                ],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.75),
                                  blurRadius: 40,
                                  offset: const Offset(0, 18),
                                ),
                              ],
                            ),
                            child: Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(27),
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    Color.alphaBlend(
                                      data.accent.withOpacity(0.11),
                                      const Color(0xFF17171E),
                                    ),
                                    const Color(0xFF101015),
                                  ],
                                ),
                              ),
                              child: SingleChildScrollView(
                                padding: EdgeInsets.all(compact ? 18 : 22),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    // Top Row: Step Badge + Skip Button
                                    Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 5,
                                          ),
                                          decoration: BoxDecoration(
                                            color:
                                                data.accent.withOpacity(0.16),
                                            borderRadius:
                                                BorderRadius.circular(12),
                                            border: Border.all(
                                              color:
                                                  data.accent.withOpacity(0.35),
                                            ),
                                          ),
                                          child: Text(
                                            isId ? data.badgeId : data.badgeEn,
                                            style: TextStyle(
                                              color: data.accent,
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                        const Spacer(),
                                        if (!isLast)
                                          TextButton(
                                            onPressed: () => _close(),
                                            style: TextButton.styleFrom(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 10,
                                                vertical: 6,
                                              ),
                                              minimumSize: Size.zero,
                                              tapTargetSize:
                                                  MaterialTapTargetSize
                                                      .shrinkWrap,
                                            ),
                                            child: Text(
                                              isId ? 'Lewati' : 'Skip',
                                              style: TextStyle(
                                                color: Colors.white
                                                    .withOpacity(0.6),
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),

                                    const SizedBox(height: 16),

                                    // Animated Content Area
                                    AnimatedSwitcher(
                                      duration:
                                          const Duration(milliseconds: 240),
                                      switchInCurve: Curves.easeOutCubic,
                                      switchOutCurve: Curves.easeInCubic,
                                      child: Column(
                                        key: ValueKey(_step),
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Container(
                                                width: compact ? 44 : 48,
                                                height: compact ? 44 : 48,
                                                decoration: BoxDecoration(
                                                  color: data.accent
                                                      .withOpacity(0.16),
                                                  borderRadius:
                                                      BorderRadius.circular(16),
                                                  border: Border.all(
                                                    color: data.accent
                                                        .withOpacity(0.34),
                                                  ),
                                                ),
                                                alignment: Alignment.center,
                                                child: AstralithIcon(
                                                  data.icon,
                                                  size: compact ? 22 : 24,
                                                  color: data.accent,
                                                ),
                                              ),
                                              const SizedBox(width: 14),
                                              Expanded(
                                                child: Text(
                                                  isId
                                                      ? data.titleId
                                                      : data.titleEn,
                                                  style: TextStyle(
                                                    color: AstralithColors
                                                        .pureWhite,
                                                    fontSize:
                                                        compact ? 17.5 : 19.5,
                                                    height: 1.2,
                                                    fontWeight: FontWeight.w800,
                                                    letterSpacing: -0.4,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 14),
                                          Text(
                                            isId ? data.bodyId : data.bodyEn,
                                            style: TextStyle(
                                              color:
                                                  Colors.white.withOpacity(0.74),
                                              fontSize: compact ? 13 : 13.8,
                                              height: 1.5,
                                              fontWeight: FontWeight.w400,
                                            ),
                                          ),
                                          const SizedBox(height: 14),
                                          Wrap(
                                            spacing: 7,
                                            runSpacing: 7,
                                            children: (isId
                                                    ? data.tipsId
                                                    : data.tipsEn)
                                                .map(
                                                  (tip) => Container(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 10,
                                                      vertical: 6,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: Colors.white
                                                          .withOpacity(0.06),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                        11,
                                                      ),
                                                      border: Border.all(
                                                        color: Colors.white
                                                            .withOpacity(0.10),
                                                      ),
                                                    ),
                                                    child: Text(
                                                      tip,
                                                      style: TextStyle(
                                                        color: Colors.white
                                                            .withOpacity(0.86),
                                                        fontSize: 11.5,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                      ),
                                                    ),
                                                  ),
                                                )
                                                .toList(),
                                          ),
                                        ],
                                      ),
                                    ),

                                    const SizedBox(height: 20),

                                    // Animated Step Progress Dots
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: List.generate(_steps.length, (i) {
                                        final active = i == _step;
                                        return GestureDetector(
                                          onTap: () => _goToStep(i),
                                          child: AnimatedContainer(
                                            duration: const Duration(
                                              milliseconds: 240,
                                            ),
                                            curve: Curves.easeOutCubic,
                                            margin: const EdgeInsets.symmetric(
                                              horizontal: 3.5,
                                            ),
                                            width: active ? 24 : 7,
                                            height: 7,
                                            decoration: BoxDecoration(
                                              color: active
                                                  ? data.accent
                                                  : Colors.white
                                                      .withOpacity(0.22),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                          ),
                                        );
                                      }),
                                    ),

                                    const SizedBox(height: 18),

                                    // Responsive Navigation Row (Back + Next/Start)
                                    Row(
                                      children: [
                                        if (_step > 0) ...[
                                          Expanded(
                                            flex: 2,
                                            child: OutlinedButton(
                                              onPressed: () =>
                                                  _goToStep(_step - 1),
                                              style: OutlinedButton.styleFrom(
                                                foregroundColor:
                                                    AstralithColors.pureWhite,
                                                side: BorderSide(
                                                  color: Colors.white
                                                      .withOpacity(0.18),
                                                ),
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 10,
                                                  vertical: 13,
                                                ),
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(16),
                                                ),
                                              ),
                                              child: FittedBox(
                                                fit: BoxFit.scaleDown,
                                                child: Text(
                                                  isId ? 'Kembali' : 'Back',
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w700,
                                                    fontSize: 13.5,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                        ],
                                        Expanded(
                                          flex: 3,
                                          child: ElevatedButton(
                                            onPressed: () {
                                              if (isLast) {
                                                _close();
                                              } else {
                                                _goToStep(_step + 1);
                                              }
                                            },
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor:
                                                  AstralithColors.pureWhite,
                                              foregroundColor:
                                                  AstralithColors.obsidianBg,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 14,
                                                vertical: 13,
                                              ),
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(16),
                                              ),
                                            ),
                                            child: FittedBox(
                                              fit: BoxFit.scaleDown,
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Text(
                                                    isLast
                                                        ? (isId
                                                            ? 'Mulai Pakai Astralith'
                                                            : 'Start Using Astralith')
                                                        : (isId
                                                            ? 'Lanjut'
                                                            : 'Next'),
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      fontSize: 14,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 6),
                                                  AstralithIcon(
                                                    isLast
                                                        ? AwesomeIcon.tickCircle
                                                        : AwesomeIcon.arrowRight,
                                                    size: 16,
                                                    color: AstralithColors
                                                        .obsidianBg,
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
