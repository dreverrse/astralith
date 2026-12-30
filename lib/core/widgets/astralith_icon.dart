import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../theme/astralith_colors.dart';
import '../theme/astralith_theme.dart';
import 'icongraphik_asset.dart';

/// Unified IconGraphik-inspired Bulk-Duotone & Outline SVG icon set for Astralith.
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

/// Fast, zero-flicker Duotone SVG icon renderer preserving multi-layer SVG fill-opacity.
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

/// IconGraphik-inspired Glass Layered Icon Badge:
/// Translucent colored glass plate + top specular hairline + crisp Duotone SVG inside.
class AstralithGlassIconBadge extends StatelessWidget {
  const AstralithGlassIconBadge({
    super.key,
    required this.icon,
    required this.accentColor,
    this.size = 40,
    this.iconSize,
    this.borderRadius = 13,
  });

  final AwesomeIcon icon;
  final Color accentColor;
  final double size;
  final double? iconSize;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            accentColor.withOpacity(p.isDark ? 0.28 : 0.20),
            accentColor.withOpacity(p.isDark ? 0.10 : 0.08),
          ],
        ),
        border: Border.all(
          color: accentColor.withOpacity(p.isDark ? 0.36 : 0.26),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: accentColor.withOpacity(p.isDark ? 0.16 : 0.10),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: AstralithIcon(
        icon,
        size: iconSize ?? (size * 0.50),
        color: accentColor,
      ),
    );
  }
}

/// Minimalist IconGraphik Glass Empty State Emblem for empty transactions, portfolio & inbox.
class AstralithGlassEmptyState extends StatelessWidget {
  const AstralithGlassEmptyState({
    super.key,
    required this.icon,
    required this.accentColor,
    required this.title,
    required this.subtitle,
    this.illustration,
    this.action,
  });

  final AwesomeIcon icon;
  final Color accentColor;
  final String title;
  final String subtitle;
  final IconGraphikArt? illustration;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (illustration != null)
            Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        accentColor.withOpacity(p.isDark ? 0.20 : 0.14),
                        accentColor.withOpacity(0.0),
                      ],
                    ),
                  ),
                ),
                IconGraphikImage(illustration!, size: 92),
              ],
            )
          else
            // Layered concentric frosted glass emblem
            Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: 78,
                  height: 78,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        accentColor.withOpacity(p.isDark ? 0.22 : 0.16),
                        accentColor.withOpacity(0.0),
                      ],
                    ),
                  ),
                ),
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        accentColor.withOpacity(p.isDark ? 0.26 : 0.18),
                        accentColor.withOpacity(p.isDark ? 0.08 : 0.06),
                      ],
                    ),
                    border: Border.all(
                      color: accentColor.withOpacity(p.isDark ? 0.38 : 0.28),
                      width: 1.1,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: AstralithIcon(
                    icon,
                    size: 27,
                    color: accentColor,
                  ),
                ),
              ],
            ),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: AstralithTheme.displayStyle(
              color: p.ink,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: p.inkSecondary,
              fontSize: 12.5,
              height: 1.42,
            ),
          ),
          if (action != null) ...[
            const SizedBox(height: 14),
            action!,
          ],
        ],
      ),
    );
  }
}
