import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Authentic Iconsax / AwesomeIcons SVG set sourced from
/// https://github.com/JonathanGech/awesome_icons (MIT License).
enum AwesomeIcon {
  home('home.svg'),
  homeLinear('home_linear.svg'),
  insights('insights.svg'),
  insightsLinear('insights_linear.svg'),
  cards('cards.svg'),
  cardsLinear('cards_linear.svg'),
  sparkle('sparkle.svg'),
  notification('notification.svg'),
  notificationBing('notification_bing.svg'),
  send('send.svg'),
  receive('receive.svg'),
  arrowUp('arrow_up.svg'),
  arrowDown('arrow_down.svg'),
  arrowLeft('arrow_left.svg'),
  arrowRight('arrow_right.svg'),
  swap('swap.svg'),
  search('search.svg'),
  filter('filter.svg'),
  wallet('wallet.svg'),
  walletAdd('wallet_add.svg'),
  cardSend('card_send.svg'),
  cardReceive('card_receive.svg'),
  snow('snow.svg'),
  receipt('receipt.svg'),
  settings('settings.svg'),
  wifi('wifi.svg'),
  eye('eye.svg'),
  eyeSlash('eye_slash.svg'),
  bag('bag.svg'),
  airplane('airplane.svg'),
  coffee('coffee.svg'),
  car('car.svg'),
  devices('devices.svg'),
  money('money.svg'),
  dollar('dollar.svg'),
  repeat('repeat.svg'),
  calculator('calculator.svg'),
  user('user.svg'),
  people('people.svg'),
  verify('verify.svg'),
  lock('lock.svg'),
  shieldTick('shield_tick.svg'),
  fingerprint('fingerprint.svg'),
  mail('mail.svg'),
  logout('logout.svg'),
  cloudSync('cloud_sync.svg'),
  exportDoc('export_doc.svg'),
  exportCsv('export_csv.svg'),
  translate('translate.svg'),
  global('global.svg'),
  trash('trash.svg'),
  edit('edit.svg'),
  note('note.svg'),
  addCircle('add_circle.svg'),
  minusCircle('minus_circle.svg'),
  tickCircle('tick_circle.svg'),
  closeCircle('close_circle.svg'),
  warning('warning.svg'),
  backspace('backspace.svg'),
  chartTrend('chart_trend.svg'),
  piggyBank('piggy_bank.svg'),
  calendarBill('calendar_bill.svg'),
  debtHandshake('debt_handshake.svg'),
  splitBill('split_bill.svg'),
  calendar('calendar.svg'),
  qrCode('qr_code.svg'),
  nfcWave('nfc_wave.svg'),
  palette('palette.svg'),
  autoTrack('auto_track.svg'),
  dailyLimit('daily_limit.svg'),
  appUpdate('app_update.svg'),
  tutorialBook('tutorial_book.svg'),
  moon('moon.svg'),
  sun('sun.svg'),
  themeAuto('theme_auto.svg'),
  historyClock('history_clock.svg'),
  chatNew('chat_new.svg'),
  scanReceipt('scan_receipt.svg'),
  copyText('copy_text.svg'),
  gallery('gallery.svg'),
  camera('camera.svg');

  const AwesomeIcon(this.fileName);
  final String fileName;

  String get assetPath => 'assets/awesome_icons/$fileName';
}

/// Fast, zero-flicker SVG icon renderer powered by flutter_svg + ColorFilter.
class AstralithIcon extends StatelessWidget {
  const AstralithIcon(
    this.icon, {
    super.key,
    this.size = 20,
    this.color,
  });

  final AwesomeIcon icon;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final effectiveColor = color ?? IconTheme.of(context).color ?? Colors.white;
    return SvgPicture.asset(
      icon.assetPath,
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(effectiveColor, BlendMode.srcIn),
    );
  }
}
