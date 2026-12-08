import 'package:astralith/core/utils/wallet_brand_registry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('WalletBrandRegistry', () {
    test('detects Indonesian and Global E-Wallets automatically', () {
      expect(WalletBrandRegistry.match('GoPay')?.id, 'gopay');
      expect(WalletBrandRegistry.match('My ShopeePay')?.id, 'shopeepay');
      expect(WalletBrandRegistry.match('DANA Wallet')?.id, 'dana');
      expect(WalletBrandRegistry.match('OVO Cash')?.id, 'ovo');
      expect(WalletBrandRegistry.match('Uang Tunai')?.id, 'cash');
      expect(WalletBrandRegistry.match('Cash')?.id, 'cash');
      expect(WalletBrandRegistry.match('Kas Harian')?.id, 'cash_daily');
      expect(WalletBrandRegistry.match('PayPal Business')?.id, 'paypal');
      expect(WalletBrandRegistry.match('Wise USD')?.id, 'wise');
      expect(WalletBrandRegistry.match('Revolut Metal')?.id, 'revolut');
    });

    test('detects Crypto Wallets and Coins automatically', () {
      expect(WalletBrandRegistry.match('Bitcoin Vault')?.id, 'bitcoin');
      expect(WalletBrandRegistry.match('BTC Cold')?.id, 'bitcoin');
      expect(WalletBrandRegistry.match('Ethereum')?.id, 'ethereum');
      expect(WalletBrandRegistry.match('Solana Main')?.id, 'solana');
      expect(WalletBrandRegistry.match('USDT TRC20')?.id, 'usdt');
      expect(WalletBrandRegistry.match('MetaMask')?.id, 'metamask');
      expect(WalletBrandRegistry.match('Phantom SOL')?.id, 'phantom');
      expect(WalletBrandRegistry.match('Trust Wallet')?.id, 'trustwallet');
      expect(WalletBrandRegistry.match('Binance Spot')?.id, 'binance');
      expect(WalletBrandRegistry.match('Indodax')?.id, 'indodax');
      expect(WalletBrandRegistry.match('Pintu Crypto')?.id, 'pintu');
    });

    test('detects Digital Banks and prevents short-keyword false positives', () {
      expect(WalletBrandRegistry.match('Bank BCA')?.id, 'bca');
      expect(WalletBrandRegistry.match('Bank Jago')?.id, 'jago');
      expect(WalletBrandRegistry.match('SeaBank')?.id, 'seabank');
      expect(WalletBrandRegistry.match('Livin Mandiri')?.id, 'mandiri');
      expect(WalletBrandRegistry.match('Visa Platinum')?.id, 'visa');
      expect(WalletBrandRegistry.match('Mastercard Debit')?.id, 'mastercard');
      expect(WalletBrandRegistry.match('Allo Bank')?.id, 'allo');
      expect(WalletBrandRegistry.match('Superbank')?.id, 'superbank');
      expect(WalletBrandRegistry.match('CIMB Niaga')?.id, 'cimb');

      // Official SVG asset paths exist on key global & Indonesian brands
      expect(WalletBrandRegistry.match('GoPay')?.svgAsset, 'assets/wallet_logos/gopay.svg');
      expect(WalletBrandRegistry.match('ShopeePay')?.svgAsset, 'assets/wallet_logos/shopeepay.svg');
      expect(WalletBrandRegistry.match('PayPal')?.svgAsset, 'assets/wallet_logos/paypal.svg');
      expect(WalletBrandRegistry.match('Visa')?.svgAsset, 'assets/wallet_logos/visa.svg');
      expect(WalletBrandRegistry.match('BCA')?.svgAsset, 'assets/wallet_logos/bca.svg');

      // Short keywords (bri, ton, eth, sol, ovo, bca) must not false-match inside unrelated words
      expect(WalletBrandRegistry.match('Fabric Store'), isNull);
      expect(WalletBrandRegistry.match('Button Pocket'), isNull);
      expect(WalletBrandRegistry.match('Digital card'), isNull);
    });
  });
}
