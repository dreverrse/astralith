import 'package:flutter/material.dart';
import '../../core/theme/astralith_colors.dart';
import '../../core/theme/astralith_theme.dart';
import '../../core/widgets/astralith_icon.dart';

/// In-App Bilingual Privacy Policy & Terms Sheet (v2.0.0)
class PrivacyPolicySheet extends StatelessWidget {
  const PrivacyPolicySheet({super.key, required this.languageCode});

  final String languageCode;

  @override
  Widget build(BuildContext context) {
    final isId = languageCode.toLowerCase() == 'id';

    final sections = isId
        ? const [
            (
              '1. Penyimpanan Lokal Terenkripsi (Offline-First)',
              'Seluruh data keuanganmu (dompet, transaksi, target tabungan, utang/piutang, dan tagihan) disimpan secara lokal di perangkat menggunakan database terenkripsi SQLCipher dengan kunci yang dilindungi Android Keystore.'
            ),
            (
              '2. Sinkronisasi Cloud Opsional (Supabase)',
              'Jika kamu memilih masuk dengan Email atau Google, data disinkronkan melalui HTTPS/TLS ke proyek Supabase yang dilindungi Row-Level Security (RLS) sehingga hanya akunmu yang dapat membaca dan mengubah datamu.'
            ),
            (
              '3. Scan Struk 100% Di Perangkat (On-Device OCR)',
              'Foto struk yang kamu pindai diproses langsung di perangkat menggunakan pengenalan teks lokal. Gambar struk tidak pernah diunggah ke server pihak ketiga atau dijual ke pengiklan.'
            ),
            (
              '4. Tanpa Iklan & Tanpa Pelacakan Pihak Ketiga',
              'Astralith tidak menampilkan iklan pihak ketiga, tidak menjual data transaksi, dan tidak melacak lokasi pengguna.'
            ),
            (
              '5. Hak Penuh Pengguna (Ekspor & Hapus Permanen)',
              'Kamu dapat mengekspor seluruh datamu kapan saja ke file JSON, memulihkan dari file JSON ponsel, membersihkan data cloud + lokal, atau menghapus akunmu secara permanen langsung dari Pengaturan Profil.'
            ),
          ]
        : const [
            (
              '1. Encrypted Local Storage (Offline-First)',
              'All financial records (wallets, transactions, savings goals, debts/receivables, and bills) are stored locally in an encrypted SQLCipher vault with keys protected by Android Keystore.'
            ),
            (
              '2. Optional Cloud Sync (Supabase)',
              'When you choose to sign in with Email or Google, your data syncs over HTTPS/TLS to Supabase protected by Row-Level Security (RLS) so only your authenticated account can read or modify your records.'
            ),
            (
              '3. 100% On-Device Receipt Scanning (OCR)',
              'Receipt photos are processed directly on your phone using local on-device text recognition. Receipt images are never uploaded to third-party ad or analytics servers.'
            ),
            (
              '4. Zero Ads & Zero Data Selling',
              'Astralith contains no third-party advertising SDKs, never sells transaction history, and does not track your physical location.'
            ),
            (
              '5. Full User Control (Export & Permanent Deletion)',
              'You can export your complete vault to a portable JSON file anytime, restore from phone storage, wipe cloud + local data, or permanently delete your account directly inside Profile Settings.'
            ),
          ];

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.84,
      ),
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
        MediaQuery.of(context).padding.bottom + 20,
      ),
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
                  color: AstralithColors.vibrantGreen.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                alignment: Alignment.center,
                child: const AstralithIcon(
                  AwesomeIcon.shieldTick,
                  size: 21,
                  color: AstralithColors.vibrantGreen,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isId
                          ? 'Kebijakan Privasi & Ketentuan'
                          : 'Privacy Policy & Terms',
                      style: const TextStyle(
                        color: AstralithColors.pureWhite,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      isId
                          ? 'Astralith · Diperbarui Desember 2026'
                          : 'Astralith · Updated December 2026',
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
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (title, body) in sections) ...[
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AstralithColors.glassFill,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AstralithColors.glassBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: const TextStyle(
                              color: AstralithColors.pureWhite,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            body,
                            style: const TextStyle(
                              color: AstralithColors.mutedDarkText,
                              fontSize: 12.5,
                              height: 1.48,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(),
            style: ElevatedButton.styleFrom(
              backgroundColor: AstralithColors.pureWhite,
              foregroundColor: AstralithColors.obsidianBg,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
            child: Text(
              isId ? 'Mengerti' : 'Got It',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}
