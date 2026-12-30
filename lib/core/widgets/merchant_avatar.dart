import 'package:flutter/material.dart';
import '../theme/astralith_colors.dart';
import 'astralith_icon.dart';
import 'icongraphik_asset.dart';

/// Crisp icon + accent color pairing for transaction categories & merchants.
class MerchantCategoryVisual {
  const MerchantCategoryVisual({
    required this.icon,
    required this.color,
  });

  final IconData icon;
  final Color color;
}

/// Circular merchant/category badge with optional wallet color-coded dot (PRD 1.3 & 5.1)
class MerchantAvatar extends StatelessWidget {
  const MerchantAvatar({
    super.key,
    required this.name,
    this.category,
    this.dotColor,
    this.size = 44,
    this.backgroundColor,
    this.foregroundColor,
    this.borderColor,
  });

  final String name;
  final String? category;
  final Color? dotColor;
  final double size;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final Color? borderColor;

  /// Resolves a crisp Material rounded icon & vibrant category accent color
  /// for both English & Indonesian transaction titles/categories.
  static MerchantCategoryVisual? visualFor(String name, String? category) {
    final lower = '${name.toLowerCase()} ${(category ?? '').toLowerCase()}';

    // 1. Coffee, Boba & Cafes
    if (RegExp(
      r'\b(kopi|coffee|starbucks|kenangan|janji|fore|boba|teh|matcha|cafe|kafe|minum|es teh|chatime|mixue)\b',
    ).hasMatch(lower)) {
      return const MerchantCategoryVisual(
        icon: Icons.local_cafe_rounded,
        color: Color(0xFFC97B2E),
      );
    }

    // 2. Food, Dining & Snacks
    if (RegExp(
      r'\b(food|dining|makan|makanan|nasi|bakso|mie|ayam|sate|soto|warteg|padang|gofood|grabfood|shopeefood|resto|restaurant|lunch|dinner|breakfast|sarapan|jajan|snack|kfc|mcd|hokben|pizza|burger|sushi|roti|bakery|catering|kuliner)\b',
    ).hasMatch(lower)) {
      return const MerchantCategoryVisual(
        icon: Icons.restaurant_rounded,
        color: Color(0xFFFF7A2F),
      );
    }

    // 3. Transport, Fuel & Parking
    if (RegExp(
      r'\b(transport|uber|gojek|grab|maxim|bensin|pertamina|shell|bbm|parkir|tol|kereta|krl|mrt|lrt|bus|transjakarta|ojek|taksi|transit|commuter|service motor|bengkel)\b',
    ).hasMatch(lower)) {
      return const MerchantCategoryVisual(
        icon: Icons.directions_car_rounded,
        color: Color(0xFF2B9BF4),
      );
    }

    // 4. Shopping & Daily Groceries
    if (RegExp(
      r'\b(shop|shopping|belanja|grocer|groceries|shopee|tokopedia|lazada|blibli|tiktok|indomaret|alfamart|alfamidi|supermarket|superindo|hypermart|mall|baju|sepatu|skincare|kosmetik|parfum|fashion)\b',
    ).hasMatch(lower)) {
      return const MerchantCategoryVisual(
        icon: Icons.shopping_bag_rounded,
        color: Color(0xFF8E5CFF),
      );
    }

    // 5. Bills, Electricity, Internet & Phone Credit
    if (RegExp(
      r'\b(utilit|listrik|pln|air|pdam|wifi|internet|indihome|biznet|pulsa|kuota|paket data|telkomsel|indosat|axis|tri|smartfren|tagihan|bill|bpjs|pajak)\b',
    ).hasMatch(lower)) {
      return const MerchantCategoryVisual(
        icon: Icons.bolt_rounded,
        color: Color(0xFFF5A623),
      );
    }

    // 6. Health, Medicine & Gym
    if (RegExp(
      r'\b(health|kesehatan|obat|apotek|kimia farma|halodoc|dokter|klinik|rumah sakit|hospital|gym|fitness|olahraga|vitamin|dental|gigi)\b',
    ).hasMatch(lower)) {
      return const MerchantCategoryVisual(
        icon: Icons.medical_services_rounded,
        color: Color(0xFFEF4444),
      );
    }

    // 7. Gaming & Top-up
    if (RegExp(
      r'\b(game|gaming|steam|mlbb|mobile legends|valorant|genshin|pubg|roblox|playstation|nintendo|codashop|unipin)\b',
    ).hasMatch(lower)) {
      return const MerchantCategoryVisual(
        icon: Icons.sports_esports_rounded,
        color: Color(0xFFA855F7),
      );
    }

    // 8. Movies & Entertainment
    if (RegExp(
      r'\b(movie|cinema|bioskop|xxi|cgv|cinepolis|nonton|hiburan|konser|tiket nonton|entertainment)\b',
    ).hasMatch(lower)) {
      return const MerchantCategoryVisual(
        icon: Icons.movie_rounded,
        color: Color(0xFFEC4899),
      );
    }

    // 9. Subscriptions & Cloud
    if (RegExp(
      r'\b(sub|subscription|langganan|netflix|spotify|youtube|disney|icloud|cloud|saas|chatgpt|claude|canva|notion|adobe)\b',
    ).hasMatch(lower)) {
      return const MerchantCategoryVisual(
        icon: Icons.subscriptions_rounded,
        color: Color(0xFFD946EF),
      );
    }

    // 10. Travel & Flights
    if (RegExp(
      r'\b(travel|airbnb|hotel|flight|pesawat|tiket|liburan|wisata|traveloka|tiket\.com|garuda|lion air|citilink|airasia)\b',
    ).hasMatch(lower)) {
      return const MerchantCategoryVisual(
        icon: Icons.flight_takeoff_rounded,
        color: Color(0xFF06B6D4),
      );
    }

    // 11. Tech & Gadgets
    if (RegExp(
      r'\b(apple|tech|gear|gadget|laptop|elektronik|keyboard|mouse|charger|iphone|samsung|ipad|macbook)\b',
    ).hasMatch(lower)) {
      return const MerchantCategoryVisual(
        icon: Icons.devices_rounded,
        color: Color(0xFF5B6CF9),
      );
    }

    // 12. Housing, Rent & Laundry
    if (RegExp(
      r'\b(kos|kost|kontrakan|sewa|rent|rumah|apartemen|furniture|ikea|laundry|cuci)\b',
    ).hasMatch(lower)) {
      return const MerchantCategoryVisual(
        icon: Icons.home_rounded,
        color: Color(0xFF14B8A6),
      );
    }

    // 13. Education & Books
    if (RegExp(
      r'\b(kuliah|sekolah|buku|gramedia|kursus|udemy|coursera|education|pendidikan|kampus|ukt|spp)\b',
    ).hasMatch(lower)) {
      return const MerchantCategoryVisual(
        icon: Icons.school_rounded,
        color: Color(0xFF3B82F6),
      );
    }

    // 14. Investments & Crypto
    if (RegExp(
      r'\b(invest|investasi|saham|bibit|stockbit|ajaib|pluang|bareksa|crypto|btc|eth|emas|gold|reksadana|obligasi|pintu|indodax|binance)\b',
    ).hasMatch(lower)) {
      return const MerchantCategoryVisual(
        icon: Icons.trending_up_rounded,
        color: Color(0xFF10B981),
      );
    }

    // 15. Gifts & Donations
    if (RegExp(
      r'\b(hadiah|gift|kado|donasi|sedekah|zakat|infaq|amal|charity|kitabisa)\b',
    ).hasMatch(lower)) {
      return const MerchantCategoryVisual(
        icon: Icons.card_giftcard_rounded,
        color: Color(0xFFF43F5E),
      );
    }

    // 16. Freelance & Work
    if (RegExp(r'\b(freelance|studio|proyek|project|client|klien)\b')
        .hasMatch(lower)) {
      return const MerchantCategoryVisual(
        icon: Icons.work_rounded,
        color: Color(0xFF10B981),
      );
    }

    // 17. Salary & Income
    if (RegExp(
      r'\b(income|pemasukan|gaji|salary|bonus|thr|komisi|dividen|refund|cashback|masuk)\b',
    ).hasMatch(lower)) {
      return const MerchantCategoryVisual(
        icon: Icons.arrow_downward_rounded,
        color: Color(0xFF22C55E),
      );
    }

    // 18. Cash / ATM
    if (RegExp(r'\b(cash|tunai|atm|tarik tunai)\b').hasMatch(lower)) {
      return const MerchantCategoryVisual(
        icon: Icons.payments_rounded,
        color: Color(0xFF16A34A),
      );
    }

    // 19. Transfer / Internal Move
    if (RegExp(r'\b(transfer|kirim|pindah|vault|pocket|topup|top up|isi saldo)\b')
        .hasMatch(lower)) {
      return const MerchantCategoryVisual(
        icon: Icons.swap_horiz_rounded,
        color: Color(0xFF0EA5E9),
      );
    }

    // 20. General transaction fallback when category is explicitly supplied
    if (category != null && category.trim().isNotEmpty) {
      return const MerchantCategoryVisual(
        icon: Icons.receipt_long_rounded,
        color: Color(0xFF64748B),
      );
    }

    return null;
  }

  static AwesomeIcon? iconForCategoryOrMerchant(String name, String? category) {
    final lower = '${name.toLowerCase()} ${(category ?? '').toLowerCase()}';
    if (lower.contains('apple') || lower.contains('tech')) return AwesomeIcon.devices;
    if (lower.contains('coffee') || lower.contains('starbucks') || lower.contains('kopi')) {
      return AwesomeIcon.coffee;
    }
    if (lower.contains('food') || lower.contains('grocer') || lower.contains('dining') || lower.contains('makan')) {
      return AwesomeIcon.bag;
    }
    if (lower.contains('uber') || lower.contains('transport') || lower.contains('transit') || lower.contains('bensin')) {
      return AwesomeIcon.car;
    }
    if (lower.contains('airbnb') || lower.contains('travel') || lower.contains('flight')) {
      return AwesomeIcon.airplane;
    }
    if (lower.contains('cloud') || lower.contains('saas') || lower.contains('spotify') || lower.contains('sub')) {
      return AwesomeIcon.repeat;
    }
    if (lower.contains('freelance') || lower.contains('studio') || lower.contains('salary') || lower.contains('income')) {
      return AwesomeIcon.arrowDown;
    }
    if (lower.contains('cash') || lower.contains('tunai')) return AwesomeIcon.money;
    if (lower.contains('transfer') || lower.contains('vault') || lower.contains('pocket')) {
      return AwesomeIcon.swap;
    }
    return null;
  }

  static Color tintForName(String name) {
    const palette = [
      Color(0xFF2563EB), // Royal Blue
      Color(0xFF7C3AED), // Vivid Violet
      Color(0xFF0D9488), // Deep Teal
      Color(0xFFD97706), // Warm Amber
      Color(0xFFDB2777), // Vibrant Rose
      Color(0xFF059669), // Emerald Green
      Color(0xFF4F46E5), // Indigo
      Color(0xFFE11D48), // Crimson
    ];
    final hash = name.codeUnits.fold<int>(0, (acc, c) => (acc * 31 + c) & 0x7FFFFFFF);
    return palette[hash % palette.length];
  }

  String get _initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'A';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1)).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    final visual = visualFor(name, category);
    final igArt = iconGraphikForTransaction(name, category);
    final duotoneIcon = iconForCategoryOrMerchant(name, category);
    final accent = visual?.color ?? tintForName(name);
    final useCustomBg = backgroundColor != null;
    final fg = foregroundColor ??
        (visual != null
            ? visual.color
            : (accent.computeLuminance() > 0.55
                ? AstralithColors.obsidianBg
                : AstralithColors.pureWhite));
    final effectiveBorder = borderColor ??
        (visual != null
            ? visual.color.withOpacity(p.isDark ? 0.32 : 0.22)
            : p.border);

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: useCustomBg ? backgroundColor : null,
              gradient: useCustomBg
                  ? null
                  : (visual != null
                      ? LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            visual.color.withOpacity(p.isDark ? 0.22 : 0.14),
                            visual.color.withOpacity(p.isDark ? 0.08 : 0.05),
                          ],
                        )
                      : LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            accent,
                            accent.withOpacity(0.82),
                          ],
                        )),
              borderRadius: BorderRadius.circular(size * 0.34),
              border: Border.all(color: effectiveBorder, width: 1.0),
            ),
            alignment: Alignment.center,
            child: igArt != null
                ? IconGraphikImage(igArt, size: size * 0.62)
                : duotoneIcon != null
                    ? AstralithIcon(
                        duotoneIcon,
                        color: fg,
                        size: size * 0.48,
                      )
                    : visual != null
                        ? Icon(visual.icon, color: fg, size: size * 0.48)
                        : Text(
                            _initials,
                            style: TextStyle(
                              color: fg,
                              fontWeight: FontWeight.w700,
                              fontSize: size * 0.34,
                            ),
                          ),
          ),
          if (dotColor != null)
            Positioned(
              right: -1,
              bottom: -1,
              child: Container(
                width: size * 0.30,
                height: size * 0.30,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: p.surface,
                    width: 2,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
