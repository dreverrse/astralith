import 'package:flutter/material.dart';

enum WalletBrandCategory { cash, eWallet, crypto, bank }

class WalletBrand {
  const WalletBrand({
    required this.id,
    required this.displayName,
    required this.category,
    required this.keywords,
    required this.gradient,
    required this.foreground,
    required this.monogram,
    this.svgAsset,
    this.isCardPlateSvg = false,
  });

  final String id;
  final String displayName;
  final WalletBrandCategory category;
  final List<String> keywords;
  final List<Color> gradient;
  final Color foreground;
  final String monogram;

  /// Official SVG logo asset sourced from datatrans/payment-logos or hafidznoor/idn-finlogos.
  final String? svgAsset;

  /// True for 3:2 card-plate SVGs from datatrans/payment-logos (120x80 with own plate).
  final bool isCardPlateSvg;

  Color get primary => gradient.first;
  Color get secondary => gradient.last;

  String get categoryLabel => switch (category) {
        WalletBrandCategory.cash => 'UANG TUNAI / CASH',
        WalletBrandCategory.eWallet => 'E-WALLET',
        WalletBrandCategory.crypto => 'CRYPTO WALLET',
        WalletBrandCategory.bank => 'BANK & CARD',
      };
}

/// Comprehensive Brand Registry for Indonesian & Global E-Wallets, Digital Banks,
/// Card Networks, and Crypto Wallets — powered by official SVGs from
/// datatrans/payment-logos and hafidznoor/idn-finlogos.
abstract final class WalletBrandRegistry {
  static const List<WalletBrand> all = [
    // ==================== UANG TUNAI / CASH ====================
    WalletBrand(
      id: 'cash',
      displayName: 'Uang Tunai',
      category: WalletBrandCategory.cash,
      keywords: ['uang tunai', 'uang cash', 'tunai', 'cash', 'dompet tunai'],
      gradient: [Color(0xFF14B86E), Color(0xFF0B8A52), Color(0xFF07633B)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'CASH',
    ),
    WalletBrand(
      id: 'cash_daily',
      displayName: 'Kas Harian',
      category: WalletBrandCategory.cash,
      keywords: ['kas harian', 'petty cash', 'uang jajan', 'kas'],
      gradient: [Color(0xFF16A085), Color(0xFF0F766E), Color(0xFF0A4F4A)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'KAS',
    ),
    WalletBrand(
      id: 'cash_pocket',
      displayName: 'Dompet Saku',
      category: WalletBrandCategory.cash,
      keywords: ['dompet saku', 'uang saku', 'pocket cash'],
      gradient: [Color(0xFF22C55E), Color(0xFF15803D), Color(0xFF14532D)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'SAKU',
    ),
    WalletBrand(
      id: 'cash_stash',
      displayName: 'Celengan Cash',
      category: WalletBrandCategory.cash,
      keywords: ['celengan cash', 'celengan', 'brankas', 'tabungan cash', 'cash stash'],
      gradient: [Color(0xFF334155), Color(0xFF1E293B), Color(0xFF0F172A)],
      foreground: Color(0xFFFFE033),
      monogram: 'RP',
    ),

    // ==================== E-WALLETS (INDONESIA & GLOBAL) ====================
    WalletBrand(
      id: 'gopay',
      displayName: 'GoPay',
      category: WalletBrandCategory.eWallet,
      keywords: ['gopay', 'go-pay', 'go pay', 'gojek'],
      gradient: [Color(0xFF00AED6), Color(0xFF0095C2), Color(0xFF00779E)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'GP',
      svgAsset: 'assets/wallet_logos/gopay.svg',
    ),
    WalletBrand(
      id: 'shopeepay',
      displayName: 'ShopeePay',
      category: WalletBrandCategory.eWallet,
      keywords: ['shopeepay', 'shopee pay', 'shopee', 'spay'],
      gradient: [Color(0xFFFF6A3D), Color(0xFFEE4D2D), Color(0xFFD03116)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'S',
      svgAsset: 'assets/wallet_logos/shopeepay.svg',
    ),
    WalletBrand(
      id: 'dana',
      displayName: 'DANA',
      category: WalletBrandCategory.eWallet,
      keywords: ['dana'],
      gradient: [Color(0xFF28A4FF), Color(0xFF118EEA), Color(0xFF0A66C2)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'D',
      svgAsset: 'assets/wallet_logos/dana.svg',
    ),
    WalletBrand(
      id: 'ovo',
      displayName: 'OVO',
      category: WalletBrandCategory.eWallet,
      keywords: ['ovo'],
      gradient: [Color(0xFF7B5CF0), Color(0xFF4C3494), Color(0xFF331F6B)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'OVO',
      svgAsset: 'assets/wallet_logos/ovo.svg',
    ),
    WalletBrand(
      id: 'linkaja',
      displayName: 'LinkAja',
      category: WalletBrandCategory.eWallet,
      keywords: ['linkaja', 'link aja'],
      gradient: [Color(0xFFFF4246), Color(0xFFE82529), Color(0xFFB31217)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'LA',
      svgAsset: 'assets/wallet_logos/linkaja.svg',
    ),
    WalletBrand(
      id: 'paypal',
      displayName: 'PayPal',
      category: WalletBrandCategory.eWallet,
      keywords: ['paypal', 'pay pal'],
      gradient: [Color(0xFF009CDE), Color(0xFF005EA6), Color(0xFF003087)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'PP',
      svgAsset: 'assets/wallet_logos/paypal.svg',
      isCardPlateSvg: true,
    ),
    WalletBrand(
      id: 'applepay',
      displayName: 'Apple Pay',
      category: WalletBrandCategory.eWallet,
      keywords: ['apple pay', 'applepay', 'apple card'],
      gradient: [Color(0xFF343438), Color(0xFF1E1E22), Color(0xFF101012)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'AP',
      svgAsset: 'assets/wallet_logos/applepay.svg',
      isCardPlateSvg: true,
    ),
    WalletBrand(
      id: 'googlepay',
      displayName: 'Google Pay',
      category: WalletBrandCategory.eWallet,
      keywords: ['google pay', 'googlepay', 'gpay', 'g-pay'],
      gradient: [Color(0xFF4285F4), Color(0xFF1A73E8), Color(0xFF0F4C9C)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'G',
      svgAsset: 'assets/wallet_logos/googlepay.svg',
      isCardPlateSvg: true,
    ),
    WalletBrand(
      id: 'samsungpay',
      displayName: 'Samsung Pay',
      category: WalletBrandCategory.eWallet,
      keywords: ['samsung pay', 'samsungpay'],
      gradient: [Color(0xFF2855C8), Color(0xFF1428A0), Color(0xFF0B1663)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'SP',
      svgAsset: 'assets/wallet_logos/samsungpay.svg',
      isCardPlateSvg: true,
    ),
    WalletBrand(
      id: 'wise',
      displayName: 'Wise',
      category: WalletBrandCategory.eWallet,
      keywords: ['wise', 'transferwise'],
      gradient: [Color(0xFF9FE870), Color(0xFF6DD647), Color(0xFF163300)],
      foreground: Color(0xFF112600),
      monogram: 'W',
      svgAsset: 'assets/wallet_logos/wise.svg',
    ),
    WalletBrand(
      id: 'grabpay',
      displayName: 'GrabPay',
      category: WalletBrandCategory.eWallet,
      keywords: ['grabpay', 'grab pay', 'grab'],
      gradient: [Color(0xFF00D15F), Color(0xFF00B14F), Color(0xFF007E37)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'G',
      svgAsset: 'assets/wallet_logos/grabpay.svg',
    ),
    WalletBrand(
      id: 'astrapay',
      displayName: 'AstraPay',
      category: WalletBrandCategory.eWallet,
      keywords: ['astrapay', 'astra pay'],
      gradient: [Color(0xFF00AEEF), Color(0xFF006EB8), Color(0xFF00458B)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'AP',
      svgAsset: 'assets/wallet_logos/astrapay.svg',
    ),
    WalletBrand(
      id: 'isaku',
      displayName: 'i.Saku',
      category: WalletBrandCategory.eWallet,
      keywords: ['isaku', 'i.saku', 'i-saku'],
      gradient: [Color(0xFF1E88E5), Color(0xFF0D47A1), Color(0xFF082E6B)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'iS',
      svgAsset: 'assets/wallet_logos/isaku.svg',
    ),
    WalletBrand(
      id: 'doku',
      displayName: 'DOKU',
      category: WalletBrandCategory.eWallet,
      keywords: ['doku'],
      gradient: [Color(0xFFE53935), Color(0xFFC62828), Color(0xFF8E0000)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'DK',
      svgAsset: 'assets/wallet_logos/doku.svg',
    ),
    WalletBrand(
      id: 'flip',
      displayName: 'Flip',
      category: WalletBrandCategory.eWallet,
      keywords: ['flip'],
      gradient: [Color(0xFFFF7A45), Color(0xFFFD6542), Color(0xFFD94423)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'F',
      svgAsset: 'assets/wallet_logos/flip.svg',
    ),
    WalletBrand(
      id: 'qris',
      displayName: 'QRIS',
      category: WalletBrandCategory.eWallet,
      keywords: ['qris'],
      gradient: [Color(0xFFE53935), Color(0xFF2B2B30), Color(0xFF141418)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'QR',
      svgAsset: 'assets/wallet_logos/qris.svg',
    ),
    WalletBrand(
      id: 'alipay',
      displayName: 'Alipay',
      category: WalletBrandCategory.eWallet,
      keywords: ['alipay', 'ali pay'],
      gradient: [Color(0xFF3894FF), Color(0xFF1677FF), Color(0xFF0952B8)],
      foreground: Color(0xFFFFFFFF),
      monogram: '支',
      svgAsset: 'assets/wallet_logos/alipay.svg',
      isCardPlateSvg: true,
    ),
    WalletBrand(
      id: 'wechatpay',
      displayName: 'WeChat Pay',
      category: WalletBrandCategory.eWallet,
      keywords: ['wechat', 'weixin', 'wechat pay'],
      gradient: [Color(0xFF1ED773), Color(0xFF07C160), Color(0xFF048F46)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'WC',
      svgAsset: 'assets/wallet_logos/wechatpay.svg',
      isCardPlateSvg: true,
    ),
    WalletBrand(
      id: 'skrill',
      displayName: 'Skrill',
      category: WalletBrandCategory.eWallet,
      keywords: ['skrill'],
      gradient: [Color(0xFFAD2B7B), Color(0xFF811E68), Color(0xFF561045)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'Sk',
      svgAsset: 'assets/wallet_logos/skrill.svg',
      isCardPlateSvg: true,
    ),
    WalletBrand(
      id: 'klarna',
      displayName: 'Klarna',
      category: WalletBrandCategory.eWallet,
      keywords: ['klarna'],
      gradient: [Color(0xFFFFB3C7), Color(0xFFFF85A8), Color(0xFFD94A78)],
      foreground: Color(0xFF1A0B11),
      monogram: 'K',
      svgAsset: 'assets/wallet_logos/klarna.svg',
      isCardPlateSvg: true,
    ),
    WalletBrand(
      id: 'amazonpay',
      displayName: 'Amazon Pay',
      category: WalletBrandCategory.eWallet,
      keywords: ['amazon pay', 'amazonpay'],
      gradient: [Color(0xFFFFB84D), Color(0xFFFF9900), Color(0xFF232F3E)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'AZ',
      svgAsset: 'assets/wallet_logos/amazonpay.svg',
      isCardPlateSvg: true,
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
      id: 'payoneer',
      displayName: 'Payoneer',
      category: WalletBrandCategory.eWallet,
      keywords: ['payoneer'],
      gradient: [Color(0xFFFF5E3A), Color(0xFFFF2A54), Color(0xFF6B38FB)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'P',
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
      svgAsset: 'assets/wallet_logos/crypto_generic.svg',
      isCardPlateSvg: true,
    ),

    // ==================== INDONESIAN BANKS & GLOBAL CARD NETWORKS ====================
    WalletBrand(
      id: 'bca',
      displayName: 'BCA',
      category: WalletBrandCategory.bank,
      keywords: ['bca'],
      gradient: [Color(0xFF0077CC), Color(0xFF005BAA), Color(0xFF00386B)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'BCA',
      svgAsset: 'assets/wallet_logos/bca.svg',
    ),
    WalletBrand(
      id: 'blu',
      displayName: 'blu by BCA',
      category: WalletBrandCategory.bank,
      keywords: ['blu'],
      gradient: [Color(0xFF00C9E0), Color(0xFF009EC2), Color(0xFF006D8F)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'blu',
      svgAsset: 'assets/wallet_logos/blu.svg',
    ),
    WalletBrand(
      id: 'mandiri',
      displayName: 'Mandiri',
      category: WalletBrandCategory.bank,
      keywords: ['mandiri', 'livin'],
      gradient: [Color(0xFF005B9E), Color(0xFF003D79), Color(0xFF00254D)],
      foreground: Color(0xFFFFC928),
      monogram: 'M',
      svgAsset: 'assets/wallet_logos/mandiri.svg',
    ),
    WalletBrand(
      id: 'bri',
      displayName: 'BRI',
      category: WalletBrandCategory.bank,
      keywords: ['bri', 'brimo'],
      gradient: [Color(0xFF0072CE), Color(0xFF00529B), Color(0xFF003466)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'BRI',
      svgAsset: 'assets/wallet_logos/bri.svg',
    ),
    WalletBrand(
      id: 'bni',
      displayName: 'BNI',
      category: WalletBrandCategory.bank,
      keywords: ['bni', 'wondr'],
      gradient: [Color(0xFF00809D), Color(0xFF006278), Color(0xFFE85A24)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'BNI',
      svgAsset: 'assets/wallet_logos/bni.svg',
    ),
    WalletBrand(
      id: 'jago',
      displayName: 'Bank Jago',
      category: WalletBrandCategory.bank,
      keywords: ['jago'],
      gradient: [Color(0xFFFFB300), Color(0xFFF58220), Color(0xFF7B1FA2)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'J',
      svgAsset: 'assets/wallet_logos/jago.svg',
    ),
    WalletBrand(
      id: 'seabank',
      displayName: 'SeaBank',
      category: WalletBrandCategory.bank,
      keywords: ['seabank', 'sea bank'],
      gradient: [Color(0xFFFF7A45), Color(0xFFFF5722), Color(0xFFD84315)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'SB',
      svgAsset: 'assets/wallet_logos/seabank.svg',
    ),
    WalletBrand(
      id: 'jenius',
      displayName: 'Jenius',
      category: WalletBrandCategory.bank,
      keywords: ['jenius', 'btpn'],
      gradient: [Color(0xFF26C0FF), Color(0xFF00A4E4), Color(0xFF0072B5)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'J',
      svgAsset: 'assets/wallet_logos/jenius.svg',
    ),
    WalletBrand(
      id: 'bsi',
      displayName: 'BSI',
      category: WalletBrandCategory.bank,
      keywords: ['bsi', 'syariah'],
      gradient: [Color(0xFF00BEB5), Color(0xFF00A39D), Color(0xFF006F6B)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'BSI',
      svgAsset: 'assets/wallet_logos/bsi.svg',
    ),
    WalletBrand(
      id: 'allo',
      displayName: 'Allo Bank',
      category: WalletBrandCategory.bank,
      keywords: ['allo', 'allobank', 'allo bank'],
      gradient: [Color(0xFF9C27B0), Color(0xFF6A1B9A), Color(0xFF4A148C)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'AL',
      svgAsset: 'assets/wallet_logos/allo.svg',
    ),
    WalletBrand(
      id: 'superbank',
      displayName: 'Superbank',
      category: WalletBrandCategory.bank,
      keywords: ['superbank', 'super bank'],
      gradient: [Color(0xFF00E676), Color(0xFF00B248), Color(0xFF006024)],
      foreground: Color(0xFF052410),
      monogram: 'SB',
      svgAsset: 'assets/wallet_logos/superbank.svg',
    ),
    WalletBrand(
      id: 'krom',
      displayName: 'Krom Bank',
      category: WalletBrandCategory.bank,
      keywords: ['krom'],
      gradient: [Color(0xFFFFD600), Color(0xFFFFAB00), Color(0xFF212121)],
      foreground: Color(0xFF1A1604),
      monogram: 'KR',
      svgAsset: 'assets/wallet_logos/krom.svg',
    ),
    WalletBrand(
      id: 'neobank',
      displayName: 'Neobank',
      category: WalletBrandCategory.bank,
      keywords: ['neobank', 'neo bank', 'bnc'],
      gradient: [Color(0xFFFFD54F), Color(0xFFFFB300), Color(0xFFE65100)],
      foreground: Color(0xFF211602),
      monogram: 'NB',
      svgAsset: 'assets/wallet_logos/neobank.svg',
    ),
    WalletBrand(
      id: 'cimb',
      displayName: 'CIMB Niaga',
      category: WalletBrandCategory.bank,
      keywords: ['cimb', 'octo'],
      gradient: [Color(0xFFD50000), Color(0xFF9B0000), Color(0xFF5C0000)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'CM',
      svgAsset: 'assets/wallet_logos/cimb.svg',
    ),
    WalletBrand(
      id: 'permata',
      displayName: 'Permata',
      category: WalletBrandCategory.bank,
      keywords: ['permata'],
      gradient: [Color(0xFF009688), Color(0xFF00695C), Color(0xFF004D40)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'PM',
      svgAsset: 'assets/wallet_logos/permata.svg',
    ),
    WalletBrand(
      id: 'danamon',
      displayName: 'Danamon',
      category: WalletBrandCategory.bank,
      keywords: ['danamon'],
      gradient: [Color(0xFFFFA000), Color(0xFFE65100), Color(0xFFBF360C)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'DM',
      svgAsset: 'assets/wallet_logos/danamon.svg',
    ),
    WalletBrand(
      id: 'visa',
      displayName: 'Visa',
      category: WalletBrandCategory.bank,
      keywords: ['visa'],
      gradient: [Color(0xFF1A1F71), Color(0xFF243B9E), Color(0xFF0F1347)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'VISA',
      svgAsset: 'assets/wallet_logos/visa.svg',
      isCardPlateSvg: true,
    ),
    WalletBrand(
      id: 'mastercard',
      displayName: 'Mastercard',
      category: WalletBrandCategory.bank,
      keywords: ['mastercard', 'master card'],
      gradient: [Color(0xFFEB001B), Color(0xFFF79E1B), Color(0xFF241C1C)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'MC',
      svgAsset: 'assets/wallet_logos/mastercard.svg',
      isCardPlateSvg: true,
    ),
    WalletBrand(
      id: 'amex',
      displayName: 'American Express',
      category: WalletBrandCategory.bank,
      keywords: ['amex', 'american express'],
      gradient: [Color(0xFF2E77BC), Color(0xFF006FCF), Color(0xFF004282)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'AMEX',
      svgAsset: 'assets/wallet_logos/amex.svg',
      isCardPlateSvg: true,
    ),
    WalletBrand(
      id: 'jcb',
      displayName: 'JCB',
      category: WalletBrandCategory.bank,
      keywords: ['jcb'],
      gradient: [Color(0xFF0E4C96), Color(0xFF007B40), Color(0xFFCC0029)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'JCB',
      svgAsset: 'assets/wallet_logos/jcb.svg',
      isCardPlateSvg: true,
    ),
    WalletBrand(
      id: 'discover',
      displayName: 'Discover',
      category: WalletBrandCategory.bank,
      keywords: ['discover'],
      gradient: [Color(0xFFFF7A21), Color(0xFFE55C00), Color(0xFF231F20)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'DC',
      svgAsset: 'assets/wallet_logos/discover.svg',
      isCardPlateSvg: true,
    ),
    WalletBrand(
      id: 'unionpay',
      displayName: 'UnionPay',
      category: WalletBrandCategory.bank,
      keywords: ['unionpay', 'union pay'],
      gradient: [Color(0xFFE21836), Color(0xFF00447C), Color(0xFF007B84)],
      foreground: Color(0xFFFFFFFF),
      monogram: 'UP',
      svgAsset: 'assets/wallet_logos/unionpay.svg',
      isCardPlateSvg: true,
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

    // Pass 1: match specific E-Wallet, Crypto, and Bank brands first
    // (so labels like "OVO Cash" or "Cash App" resolve to OVO / Cash App, not generic Cash).
    final specific = _matchFrom(
      normalized,
      all.where((b) => b.category != WalletBrandCategory.cash),
    );
    if (specific != null) return specific;

    // Pass 2: match physical Cash / Tunai wallets
    return _matchFrom(
      normalized,
      all.where((b) => b.category == WalletBrandCategory.cash),
    );
  }

  static WalletBrand? _matchFrom(
    String normalized,
    Iterable<WalletBrand> candidates,
  ) {
    WalletBrand? bestBrand;
    int bestLen = -1;
    int bestIndex = 1 << 30;

    for (final brand in candidates) {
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
