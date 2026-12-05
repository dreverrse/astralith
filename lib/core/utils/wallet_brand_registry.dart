import 'package:flutter/material.dart';

enum WalletBrandCategory { eWallet, crypto, bank }

class WalletBrand {
  const WalletBrand({
    required this.id,
    required this.displayName,
    required this.category,
    required this.keywords,
    required this.gradient,
    required this.foreground,
    required this.monogram,
    this.badgeBg,
  });

  final String id;
  final String displayName;
  final WalletBrandCategory category;
  final List<String> keywords;
  final List<Color> gradient;
  final Color foreground;
  final String monogram;
  final Color? badgeBg;

  Color get primary => gradient.first;
  Color get secondary => gradient.last;

  String get categoryLabel => switch (category) {
        WalletBrandCategory.eWallet => 'E-WALLET',
        WalletBrandCategory.crypto => 'CRYPTO WALLET',
        WalletBrandCategory.bank => 'DIGITAL BANK',
      };
}

/// Comprehensive Brand Registry for Indonesian & Global E-Wallets, Digital Banks,
/// and Crypto Wallets. Automatically matches card labels as the user types.
abstract final class WalletBrandRegistry {
  static const List<WalletBrand> all = [
    // ==================== E-WALLETS (INDONESIA & GLOBAL) ====================
    WalletBrand(
      id: 'gopay',
      displayName: 'GoPay',
      category: WalletBrandCategory.eWallet,
      keywords: ['gopay', 'go-pay', 'go pay', 'gojek'],
      gradient: [Color(0xFF00AED6), Color(0xFF0095C2), Color(0xFF00779E)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'GP',
    ),
    WalletBrand(
      id: 'shopeepay',
      displayName: 'ShopeePay',
      category: WalletBrandCategory.eWallet,
      keywords: ['shopeepay', 'shopee pay', 'shopee', 'spay'],
      gradient: [Color(0xFFFF6A3D), Color(0xFFEE4D2D), Color(0xFFD03116)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'S',
    ),
    WalletBrand(
      id: 'dana',
      displayName: 'DANA',
      category: WalletBrandCategory.eWallet,
      keywords: ['dana'],
      gradient: [Color(0xFF28A4FF), Color(0xFF118EEA), Color(0xFF0A66C2)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'D',
    ),
    WalletBrand(
      id: 'ovo',
      displayName: 'OVO',
      category: WalletBrandCategory.eWallet,
      keywords: ['ovo'],
      gradient: [Color(0xFF7B5CF0), Color(0xFF4C3494), Color(0xFF331F6B)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'OVO',
    ),
    WalletBrand(
      id: 'linkaja',
      displayName: 'LinkAja',
      category: WalletBrandCategory.eWallet,
      keywords: ['linkaja', 'link aja'],
      gradient: [Color(0xFFFF4246), Color(0xFFE82529), Color(0xFFB31217)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'LA',
    ),
    WalletBrand(
      id: 'paypal',
      displayName: 'PayPal',
      category: WalletBrandCategory.eWallet,
      keywords: ['paypal', 'pay pal'],
      gradient: [Color(0xFF009CDE), Color(0xFF005EA6), Color(0xFF003087)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'PP',
    ),
    WalletBrand(
      id: 'applepay',
      displayName: 'Apple Pay',
      category: WalletBrandCategory.eWallet,
      keywords: ['apple pay', 'applepay', 'apple card'],
      gradient: [Color(0xFF343438), Color(0xFF1E1E22), Color(0xFF101012)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'AP',
    ),
    WalletBrand(
      id: 'googlepay',
      displayName: 'Google Pay',
      category: WalletBrandCategory.eWallet,
      keywords: ['google pay', 'googlepay', 'gpay', 'g-pay'],
      gradient: [Color(0xFF4285F4), Color(0xFF1A73E8), Color(0xFF0F4C9C)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'G',
    ),
    WalletBrand(
      id: 'wise',
      displayName: 'Wise',
      category: WalletBrandCategory.eWallet,
      keywords: ['wise', 'transferwise'],
      gradient: [Color(0xFF9FE870), Color(0xFF6DD647), Color(0xFF163300)],
      foreground: Color(0xFF112600),
      monogram: 'W',
    ),
    WalletBrand(
      id: 'revolut',
      displayName: 'Revolut',
      category: WalletBrandCategory.eWallet,
      keywords: ['revolut'],
      gradient: [Color(0xFF23272F), Color(0xFF0E3B7D), Color(0xFF0075EB)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'R',
    ),
    WalletBrand(
      id: 'grabpay',
      displayName: 'GrabPay',
      category: WalletBrandCategory.eWallet,
      keywords: ['grabpay', 'grab pay', 'grab'],
      gradient: [Color(0xFF00D15F), Color(0xFF00B14F), Color(0xFF007E37)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'G',
    ),
    WalletBrand(
      id: 'cashapp',
      displayName: 'Cash App',
      category: WalletBrandCategory.eWallet,
      keywords: ['cash app', 'cashapp'],
      gradient: [Color(0xFF00E639), Color(0xFF00D632), Color(0xFF009B24)],
      foreground: Color(0xFF04260B),
      monogram: '\$',
    ),
    WalletBrand(
      id: 'venmo',
      displayName: 'Venmo',
      category: WalletBrandCategory.eWallet,
      keywords: ['venmo'],
      gradient: [Color(0xFF33A3FF), Color(0xFF008CFF), Color(0xFF0062B8)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'V',
    ),
    WalletBrand(
      id: 'alipay',
      displayName: 'Alipay',
      category: WalletBrandCategory.eWallet,
      keywords: ['alipay', 'ali pay'],
      gradient: [Color(0xFF3894FF), Color(0xFF1677FF), Color(0xFF0952B8)],
      foreground: Color(0xFFFFFFFF),
      monogram: '支',
    ),
    WalletBrand(
      id: 'wechatpay',
      displayName: 'WeChat Pay',
      category: WalletBrandCategory.eWallet,
      keywords: ['wechat', 'weixin', 'wechat pay'],
      gradient: [Color(0xFF1ED773), Color(0xFF07C160), Color(0xFF048F46)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'WC',
    ),
    WalletBrand(
      id: 'astrapay',
      displayName: 'AstraPay',
      category: WalletBrandCategory.eWallet,
      keywords: ['astrapay', 'astra pay'],
      gradient: [Color(0xFF00AEEF), Color(0xFF006EB8), Color(0xFF00458B)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'AP',
    ),
    WalletBrand(
      id: 'flip',
      displayName: 'Flip',
      category: WalletBrandCategory.eWallet,
      keywords: ['flip'],
      gradient: [Color(0xFFFF7A45), Color(0xFFFD6542), Color(0xFFD94423)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'F',
    ),
    WalletBrand(
      id: 'payoneer',
      displayName: 'Payoneer',
      category: WalletBrandCategory.eWallet,
      keywords: ['payoneer'],
      gradient: [Color(0xFFFF5E3A), Color(0xFFFF2A54), Color(0xFF6B38FB)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'P',
    ),
    WalletBrand(
      id: 'skrill',
      displayName: 'Skrill',
      category: WalletBrandCategory.eWallet,
      keywords: ['skrill'],
      gradient: [Color(0xFFAD2B7B), Color(0xFF811E68), Color(0xFF561045)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'Sk',
    ),

    // ==================== CRYPTO WALLETS & COINS ====================
    WalletBrand(
      id: 'bitcoin',
      displayName: 'Bitcoin',
      category: WalletBrandCategory.crypto,
      keywords: ['bitcoin', 'btc'],
      gradient: [Color(0xFFFFB240), Color(0xFFF7931A), Color(0xFFC86800)],
      foreground: Color(0xFFFFFFFF),
      monogram: '₿',
    ),
    WalletBrand(
      id: 'ethereum',
      displayName: 'Ethereum',
      category: WalletBrandCategory.crypto,
      keywords: ['ethereum', 'eth', 'ether'],
      gradient: [Color(0xFF8CA4FF), Color(0xFF627EEA), Color(0xFF3A4EA8)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'Ξ',
    ),
    WalletBrand(
      id: 'solana',
      displayName: 'Solana',
      category: WalletBrandCategory.crypto,
      keywords: ['solana', 'sol'],
      gradient: [Color(0xFF9945FF), Color(0xFF5499D4), Color(0xFF14F195)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'SOL',
    ),
    WalletBrand(
      id: 'usdt',
      displayName: 'USDT Tether',
      category: WalletBrandCategory.crypto,
      keywords: ['usdt', 'tether'],
      gradient: [Color(0xFF39C498), Color(0xFF26A17B), Color(0xFF156E52)],
      foreground: Color(0xFFFFFFFF),
      monogram: '₮',
    ),
    WalletBrand(
      id: 'usdc',
      displayName: 'USDC',
      category: WalletBrandCategory.crypto,
      keywords: ['usdc', 'usd coin'],
      gradient: [Color(0xFF4796EB), Color(0xFF2775CA), Color(0xFF184D8C)],
      foreground: Color(0xFFFFFFFF),
      monogram: '\$',
    ),
    WalletBrand(
      id: 'metamask',
      displayName: 'MetaMask',
      category: WalletBrandCategory.crypto,
      keywords: ['metamask', 'meta mask'],
      gradient: [Color(0xFFFFA043), Color(0xFFF6851B), Color(0xFFC45208)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'MM',
    ),
    WalletBrand(
      id: 'phantom',
      displayName: 'Phantom',
      category: WalletBrandCategory.crypto,
      keywords: ['phantom'],
      gradient: [Color(0xFFAB9FF2), Color(0xFF7B6CE0), Color(0xFF4D3FA3)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'PH',
    ),
    WalletBrand(
      id: 'trustwallet',
      displayName: 'Trust Wallet',
      category: WalletBrandCategory.crypto,
      keywords: ['trust wallet', 'trustwallet', 'trust'],
      gradient: [Color(0xFF3B82FF), Color(0xFF0500FF), Color(0xFF1D3EB3)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'TW',
    ),
    WalletBrand(
      id: 'binance',
      displayName: 'Binance',
      category: WalletBrandCategory.crypto,
      keywords: ['binance', 'bnb'],
      gradient: [Color(0xFFFFD452), Color(0xFFF3BA2F), Color(0xFFC48B08)],
      foreground: Color(0xFF1B1504),
      monogram: 'BNB',
    ),
    WalletBrand(
      id: 'coinbase',
      displayName: 'Coinbase',
      category: WalletBrandCategory.crypto,
      keywords: ['coinbase'],
      gradient: [Color(0xFF2B75FF), Color(0xFF0052FF), Color(0xFF0035A8)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'C',
    ),
    WalletBrand(
      id: 'tonkeeper',
      displayName: 'TON Wallet',
      category: WalletBrandCategory.crypto,
      keywords: ['ton', 'tonkeeper'],
      gradient: [Color(0xFF33B8FF), Color(0xFF0098EA), Color(0xFF0068A8)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'TON',
    ),
    WalletBrand(
      id: 'okx',
      displayName: 'OKX',
      category: WalletBrandCategory.crypto,
      keywords: ['okx'],
      gradient: [Color(0xFF2D2D32), Color(0xFF18181B), Color(0xFF0A0A0C)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'OKX',
    ),
    WalletBrand(
      id: 'bybit',
      displayName: 'Bybit',
      category: WalletBrandCategory.crypto,
      keywords: ['bybit'],
      gradient: [Color(0xFF2A2A30), Color(0xFF1A1A1E), Color(0xFFD48D00)],
      foreground: Color(0xFFF7A600),
      monogram: 'BY',
    ),
    WalletBrand(
      id: 'indodax',
      displayName: 'Indodax',
      category: WalletBrandCategory.crypto,
      keywords: ['indodax'],
      gradient: [Color(0xFF2988FF), Color(0xFF1773E8), Color(0xFF0B4696)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'IDX',
    ),
    WalletBrand(
      id: 'pintu',
      displayName: 'Pintu',
      category: WalletBrandCategory.crypto,
      keywords: ['pintu'],
      gradient: [Color(0xFF3378FF), Color(0xFF0052FF), Color(0xFF0036AB)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'PT',
    ),
    WalletBrand(
      id: 'tokocrypto',
      displayName: 'Tokocrypto',
      category: WalletBrandCategory.crypto,
      keywords: ['tokocrypto', 'tko'],
      gradient: [Color(0xFF1AD6A4), Color(0xFF00B488), Color(0xFF007A5B)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'TKO',
    ),
    WalletBrand(
      id: 'ledger',
      displayName: 'Ledger',
      category: WalletBrandCategory.crypto,
      keywords: ['ledger', 'trezor', 'cold wallet'],
      gradient: [Color(0xFF36363D), Color(0xFF1E1E24), Color(0xFF111114)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'L',
    ),

    // ==================== DIGITAL & MAJOR BANKS ====================
    WalletBrand(
      id: 'bca',
      displayName: 'BCA',
      category: WalletBrandCategory.bank,
      keywords: ['bca'],
      gradient: [Color(0xFF0077CC), Color(0xFF005BAA), Color(0xFF00386B)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'BCA',
    ),
    WalletBrand(
      id: 'blu',
      displayName: 'blu by BCA',
      category: WalletBrandCategory.bank,
      keywords: ['blu'],
      gradient: [Color(0xFF00C9E0), Color(0xFF009EC2), Color(0xFF006D8F)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'blu',
    ),
    WalletBrand(
      id: 'mandiri',
      displayName: 'Mandiri',
      category: WalletBrandCategory.bank,
      keywords: ['mandiri', 'livin'],
      gradient: [Color(0xFF005B9E), Color(0xFF003D79), Color(0xFF00254D)],
      foreground: Color(0xFFFFC928),
      monogram: 'M',
    ),
    WalletBrand(
      id: 'bri',
      displayName: 'BRI',
      category: WalletBrandCategory.bank,
      keywords: ['bri', 'brimo'],
      gradient: [Color(0xFF0072CE), Color(0xFF00529B), Color(0xFF003466)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'BRI',
    ),
    WalletBrand(
      id: 'bni',
      displayName: 'BNI',
      category: WalletBrandCategory.bank,
      keywords: ['bni', 'wondr'],
      gradient: [Color(0xFF00809D), Color(0xFF006278), Color(0xFFE85A24)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'BNI',
    ),
    WalletBrand(
      id: 'jago',
      displayName: 'Bank Jago',
      category: WalletBrandCategory.bank,
      keywords: ['jago'],
      gradient: [Color(0xFFFFB300), Color(0xFFF58220), Color(0xFF7B1FA2)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'J',
    ),
    WalletBrand(
      id: 'seabank',
      displayName: 'SeaBank',
      category: WalletBrandCategory.bank,
      keywords: ['seabank', 'sea bank'],
      gradient: [Color(0xFFFF7A45), Color(0xFFFF5722), Color(0xFFD84315)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'SB',
    ),
    WalletBrand(
      id: 'jenius',
      displayName: 'Jenius',
      category: WalletBrandCategory.bank,
      keywords: ['jenius', 'btpn'],
      gradient: [Color(0xFF26C0FF), Color(0xFF00A4E4), Color(0xFF0072B5)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'J',
    ),
    WalletBrand(
      id: 'bsi',
      displayName: 'BSI',
      category: WalletBrandCategory.bank,
      keywords: ['bsi', 'syariah'],
      gradient: [Color(0xFF00BEB5), Color(0xFF00A39D), Color(0xFF006F6B)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'BSI',
    ),
  ];

  static List<WalletBrand> byCategory(WalletBrandCategory category) =>
      all.where((b) => b.category == category).toList();

  /// Matches a card/wallet label to a known E-Wallet, Crypto Wallet, or Bank brand.
  /// Prefers the longest keyword match (e.g. "Phantom SOL" -> Phantom over SOL),
  /// with earliest position as tie-breaker and word-boundary checks for short keywords.
  static WalletBrand? match(String label) {
    final normalized = label.trim().toLowerCase();
    if (normalized.isEmpty) return null;

    WalletBrand? bestBrand;
    int bestLen = -1;
    int bestIndex = 1 << 30;

    for (final brand in all) {
      for (final kw in brand.keywords) {
        int matchIdx = -1;
        if (kw.length <= 3) {
          final reg = RegExp('(^|[^a-z0-9])${RegExp.escape(kw)}([^a-z0-9]|\$)');
          final m = reg.firstMatch(normalized);
          if (m != null) matchIdx = m.start;
        } else {
          matchIdx = normalized.indexOf(kw);
        }

        if (matchIdx != -1) {
          if (kw.length > bestLen ||
              (kw.length == bestLen && matchIdx < bestIndex)) {
            bestLen = kw.length;
            bestIndex = matchIdx;
            bestBrand = brand;
          }
        }
      }
    }
    return bestBrand;
  }
}
