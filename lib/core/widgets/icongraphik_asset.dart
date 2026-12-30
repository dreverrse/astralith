import 'package:flutter/material.dart';

/// Authentic unwatermarked IconGraphik Light & Dark PNG assets (Pocket, Fine-Line, Offset-Line).
enum IconGraphikArt {
  // Category & Feature Pocket Icons
  coffee('money-coffee-pocket'),
  eatingOut('money-eating-out-pocket'),
  groceries('money-groceries-pocket'),
  clothes('money-clothes-pocket'),
  fuel('money-fuel-pocket'),
  taxi('money-taxi-pocket'),
  electricity('money-electricity-pocket'),
  internet('money-internet-pocket'),
  phone('money-phone-pocket'),
  health('money-health-pocket'),
  education('money-education-pocket'),
  gifts('money-gifts-pocket'),
  holidays('money-holidays-pocket'),
  rent('money-rent-pocket'),
  subscriptions('money-subscriptions-pocket'),
  sports('money-sports-pocket'),
  pets('money-pets-pocket'),
  cashMachine('money-cash-machine-pocket'),
  cashback('money-cashback-pocket'),
  transaction('money-transaction-pocket'),
  bankCard('money-bank-card-pocket'),
  shares('money-shares-pocket'),
  savingsPot('money-savings-pot-pocket'),
  bill('money-bill-pocket'),
  loan('money-loan-pocket'),
  splitBill('money-split-a-bill-pocket'),
  budget('money-budget-pocket'),
  freezeCard('money-freeze-the-card-pocket'),
  snapReceipt('accounting-snap-a-receipt-pocket'),
  aiAgent('ai-agent-pocket'),

  // Editorial App State & Welcome Illustrations (Fine-Line / Offset-Line)
  illusFirstCard('money-first-card-offset-line'),
  illusNotifications('allow-notifications-fine-line'),
  illusSavingsPot('money-first-savings-pot-offset-line'),
  illusNoExpenses('accounting-no-expenses-fine-line');

  const IconGraphikArt(this.baseName);
  final String baseName;

  String assetPath({required bool isDark}) =>
      'assets/icongraphik/$baseName${isDark ? '-dark' : ''}.png';
}

/// Automatically renders the Dark or Light Mode variant of an IconGraphik asset.
class IconGraphikImage extends StatelessWidget {
  const IconGraphikImage(
    this.art, {
    super.key,
    this.size = 28,
    this.forceDark,
  });

  final IconGraphikArt art;
  final double size;
  final bool? forceDark;

  @override
  Widget build(BuildContext context) {
    final isDark =
        forceDark ?? (Theme.of(context).brightness == Brightness.dark);
    return Image.asset(
      art.assetPath(isDark: isDark),
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
    );
  }
}

/// Resolves the best authentic IconGraphik Pocket icon for any transaction title/category.
IconGraphikArt? iconGraphikForTransaction(String name, String? category) {
  final lower = '${name.toLowerCase()} ${(category ?? '').toLowerCase()}';

  if (RegExp(
    r'\b(kopi|coffee|starbucks|kenangan|janji|fore|boba|teh|matcha|cafe|kafe|minum|es teh|chatime|mixue)\b',
  ).hasMatch(lower)) {
    return IconGraphikArt.coffee;
  }
  if (RegExp(
    r'\b(food|dining|makan|makanan|nasi|bakso|mie|ayam|sate|soto|warteg|padang|gofood|grabfood|shopeefood|resto|restaurant|lunch|dinner|breakfast|sarapan|jajan|snack|kfc|mcd|hokben|pizza|burger|sushi|roti|bakery|catering|kuliner)\b',
  ).hasMatch(lower)) {
    return IconGraphikArt.eatingOut;
  }
  if (RegExp(
    r'\b(baju|sepatu|skincare|kosmetik|parfum|fashion|uniqlo|zara|clothes|clothing)\b',
  ).hasMatch(lower)) {
    return IconGraphikArt.clothes;
  }
  if (RegExp(
    r'\b(shop|shopping|belanja|grocer|groceries|shopee|tokopedia|lazada|blibli|tiktok|indomaret|alfamart|alfamidi|supermarket|superindo|hypermart|mall)\b',
  ).hasMatch(lower)) {
    return IconGraphikArt.groceries;
  }
  if (RegExp(r'\b(bensin|pertamina|shell|bbm|fuel|spbu)\b').hasMatch(lower)) {
    return IconGraphikArt.fuel;
  }
  if (RegExp(
    r'\b(transport|uber|gojek|grab|maxim|parkir|tol|kereta|krl|mrt|lrt|bus|transjakarta|ojek|taksi|taxi|transit|commuter|service motor|bengkel)\b',
  ).hasMatch(lower)) {
    return IconGraphikArt.taxi;
  }
  if (RegExp(r'\b(wifi|internet|indihome|biznet)\b').hasMatch(lower)) {
    return IconGraphikArt.internet;
  }
  if (RegExp(r'\b(pulsa|kuota|paket data|telkomsel|indosat|axis|tri|smartfren|phone)\b')
      .hasMatch(lower)) {
    return IconGraphikArt.phone;
  }
  if (RegExp(r'\b(utilit|listrik|pln|air|pdam|tagihan|bill|bpjs|pajak)\b')
      .hasMatch(lower)) {
    return IconGraphikArt.electricity;
  }
  if (RegExp(r'\b(gym|fitness|olahraga|sport|sports|futsal|badminton)\b')
      .hasMatch(lower)) {
    return IconGraphikArt.sports;
  }
  if (RegExp(
    r'\b(health|kesehatan|obat|apotek|kimia farma|halodoc|dokter|klinik|rumah sakit|hospital|vitamin|dental|gigi)\b',
  ).hasMatch(lower)) {
    return IconGraphikArt.health;
  }
  if (RegExp(
    r'\b(kucing|anjing|pet|pets|anabul|petshop|vet|hewan)\b',
  ).hasMatch(lower)) {
    return IconGraphikArt.pets;
  }
  if (RegExp(
    r'\b(sub|subscription|langganan|netflix|spotify|youtube|disney|icloud|cloud|saas|chatgpt|claude|canva|notion|adobe|movie|cinema|bioskop|game|gaming|entertainment)\b',
  ).hasMatch(lower)) {
    return IconGraphikArt.subscriptions;
  }
  if (RegExp(
    r'\b(travel|airbnb|hotel|flight|pesawat|tiket|liburan|wisata|traveloka|garuda|holiday)\b',
  ).hasMatch(lower)) {
    return IconGraphikArt.holidays;
  }
  if (RegExp(
    r'\b(kos|kost|kontrakan|sewa|rent|rumah|apartemen|furniture|ikea|laundry)\b',
  ).hasMatch(lower)) {
    return IconGraphikArt.rent;
  }
  if (RegExp(
    r'\b(kuliah|sekolah|buku|gramedia|kursus|udemy|coursera|education|pendidikan|kampus|ukt|spp)\b',
  ).hasMatch(lower)) {
    return IconGraphikArt.education;
  }
  if (RegExp(
    r'\b(invest|investasi|saham|bibit|stockbit|ajaib|pluang|bareksa|crypto|btc|eth|emas|gold|reksadana|obligasi|pintu|indodax|binance)\b',
  ).hasMatch(lower)) {
    return IconGraphikArt.shares;
  }
  if (RegExp(
    r'\b(hadiah|gift|kado|donasi|sedekah|zakat|infaq|amal|charity|kitabisa)\b',
  ).hasMatch(lower)) {
    return IconGraphikArt.gifts;
  }
  if (RegExp(
    r'\b(income|pemasukan|gaji|salary|bonus|thr|komisi|dividen|refund|cashback|masuk|freelance)\b',
  ).hasMatch(lower)) {
    return IconGraphikArt.cashback;
  }
  if (RegExp(r'\b(cash|tunai|atm|tarik tunai)\b').hasMatch(lower)) {
    return IconGraphikArt.cashMachine;
  }
  if (RegExp(r'\b(transfer|kirim|pindah|vault|pocket|topup|top up|isi saldo)\b')
      .hasMatch(lower)) {
    return IconGraphikArt.transaction;
  }
  if (category != null && category.trim().isNotEmpty) {
    return IconGraphikArt.transaction;
  }
  return null;
}
