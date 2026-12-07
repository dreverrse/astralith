import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../../core/theme/astralith_colors.dart';
import '../../../core/theme/astralith_theme.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/astralith_icon.dart';
import '../../../services/cosmic_rank_service.dart';

/// Custom High-Res Cosmic Rank Emblem Image with optional radial aura & locked state.
class CosmicRankEmblem extends StatelessWidget {
  const CosmicRankEmblem({
    super.key,
    required this.tier,
    required this.size,
    this.locked = false,
    this.showGlow = false,
  });

  final CosmicRankTier tier;
  final double size;
  final bool locked;
  final bool showGlow;

  static const ColorFilter _grayscaleFilter = ColorFilter.matrix(<double>[
    0.2126, 0.7152, 0.0722, 0, 0,
    0.2126, 0.7152, 0.0722, 0, 0,
    0.2126, 0.7152, 0.0722, 0, 0,
    0, 0, 0, 1, 0,
  ]);

  @override
  Widget build(BuildContext context) {
    Widget img = Image.asset(
      tier.iconAsset,
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      errorBuilder: (_, __, ___) => AstralithIcon(
        AwesomeIcon.sparkle,
        size: size * 0.6,
        color: tier.primaryColor,
      ),
    );

    if (locked) {
      img = Opacity(
        opacity: 0.42,
        child: ColorFiltered(
          colorFilter: _grayscaleFilter,
          child: img,
        ),
      );
    }

    if (!showGlow || locked) {
      return SizedBox(
        width: size,
        height: size,
        child: Center(child: img),
      );
    }

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size * 0.78,
            height: size * 0.78,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: tier.primaryColor.withOpacity(0.38),
                  blurRadius: size * 0.34,
                  spreadRadius: size * 0.03,
                ),
                BoxShadow(
                  color: tier.secondaryColor.withOpacity(0.24),
                  blurRadius: size * 0.52,
                ),
              ],
            ),
          ),
          img,
        ],
      ),
    );
  }
}

/// Compact Glowing Rank Badge displayed right underneath the User's Name on Home (replaces email).
class CosmicRankMiniPill extends StatelessWidget {
  const CosmicRankMiniPill({
    super.key,
    required this.progress,
    required this.languageCode,
    this.onTap,
  });

  final CosmicRankProgress progress;
  final String languageCode;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isId = languageCode == 'id';
    final tier = progress.tier;
    final streakText = progress.currentStreakDays > 0
        ? (isId
            ? '${progress.currentStreakDays}h streak'
            : '${progress.currentStreakDays}d streak')
        : (isId
            ? '${progress.totalTransactions} catat'
            : '${progress.totalTransactions} logs');

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(5, 2, 7, 2),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    tier.primaryColor.withOpacity(0.20),
                    tier.secondaryColor.withOpacity(0.14),
                  ],
                ),
                borderRadius: BorderRadius.circular(9),
                border: Border.all(
                  color: tier.primaryColor.withOpacity(0.45),
                  width: 0.9,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CosmicRankEmblem(
                    tier: tier,
                    size: 16,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    tier.title,
                    style: TextStyle(
                      color: tier.primaryColor,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.7,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                streakText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: progress.currentStreakDays > 0
                      ? AstralithColors.solarYellow
                      : AstralithColors.mutedDarkText,
                  fontSize: 10.5,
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

/// Interactive Cosmic Rank Ladder Bottom Sheet (STARDUST -> SINGULARITY)
/// with High-Resolution Shareable Rank & Streak Poster Image export.
class CosmicRankSheet extends StatefulWidget {
  const CosmicRankSheet({
    super.key,
    required this.progress,
    required this.languageCode,
    this.userName = 'Astralith User',
  });

  final CosmicRankProgress progress;
  final String languageCode;
  final String userName;

  @override
  State<CosmicRankSheet> createState() => _CosmicRankSheetState();
}

class _CosmicRankSheetState extends State<CosmicRankSheet> {
  final GlobalKey _posterKey = GlobalKey();
  bool _isSharing = false;

  Future<void> _shareRankAsImage() async {
    if (_isSharing) return;
    AstralithHaptics.medium();
    setState(() => _isSharing = true);
    final isId = widget.languageCode == 'id';
    try {
      await Future<void>.delayed(const Duration(milliseconds: 40));
      final boundary = _posterKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) {
        throw StateError('Poster boundary not ready');
      }
      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        throw StateError('PNG encoding failed');
      }
      final pngBytes = byteData.buffer.asUint8List();
      final tempDir = await getTemporaryDirectory();
      final file = File(
        '${tempDir.path}/astralith_rank_${widget.progress.tier.name}_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await file.writeAsBytes(pngBytes, flush: true);

      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'image/png')],
        text: widget.progress.shareSummary(
          userName: widget.userName,
          isId: isId,
        ),
      );
    } catch (_) {
      // Fallback to text share if image capture fails on low-RAM devices
      await Share.share(
        widget.progress.shareSummary(
          userName: widget.userName,
          isId: isId,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final progress = widget.progress;
    final userName = widget.userName;
    final isId = widget.languageCode == 'id';
    final tier = progress.tier;
    final next = progress.nextTier;
    final screenH = MediaQuery.sizeOf(context).height;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        // Off-canvas high-res shareable Rank & Streak Poster Card (rendered for RepaintBoundary)
        Positioned(
          left: -2000,
          top: 0,
          child: IgnorePointer(
            child: RepaintBoundary(
              key: _posterKey,
              child: _CosmicRankSharePoster(
                progress: progress,
                userName: userName,
                isId: isId,
              ),
            ),
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: screenH * 0.88,
          maxWidth: 520,
        ),
        child: Container(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF191922), Color(0xFF0E0E13)],
            ),
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(AstralithTheme.sheetRadius),
            ),
            border: Border(
              top: BorderSide(color: tier.primaryColor.withOpacity(0.35)),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Pinned handle + header
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 16, 10),
                  child: Column(
                    children: [
                      Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.white24,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              isId ? 'Peringkat Streak Astralith' : 'Astralith Cosmic Rank',
                              style: const TextStyle(
                                color: AstralithColors.pureWhite,
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                              ),
                            ),
                          ),
                          Material(
                            color: Colors.white.withOpacity(0.07),
                            shape: const CircleBorder(),
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: () {
                                AstralithHaptics.light();
                                Navigator.of(context).pop();
                              },
                              child: const SizedBox(
                                width: 36,
                                height: 36,
                                child: Center(
                                  child: AstralithIcon(
                                    AwesomeIcon.closeCircle,
                                    size: 19,
                                    color: AstralithColors.mutedDarkText,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                Divider(height: 1, color: Colors.white.withOpacity(0.07)),

                Flexible(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 26),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Current Cosmic Medallion Hero Card
                        Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                Color.alphaBlend(
                                  tier.primaryColor.withOpacity(0.18),
                                  const Color(0xFF1E1E28),
                                ),
                                const Color(0xFF13131A),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: tier.primaryColor.withOpacity(0.40),
                            ),
                          ),
                          child: Column(
                            children: [
                              CosmicRankEmblem(
                                tier: tier,
                                size: 96,
                                showGlow: true,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                tier.title,
                                style: TextStyle(
                                  color: tier.primaryColor,
                                  fontSize: 22,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 1.6,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                tier.subtitle(isId: isId),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: AstralithColors.mutedDarkText,
                                  fontSize: 12.5,
                                ),
                              ),
                              const SizedBox(height: 16),

                              // 3 Mini Stat Pills
                              Row(
                                children: [
                                  Expanded(
                                    child: _RankStatTile(
                                      label: isId ? 'Streak Aktif' : 'Streak',
                                      value: isId
                                          ? '${progress.currentStreakDays} hr'
                                          : '${progress.currentStreakDays} d',
                                      color: AstralithColors.solarYellow,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: _RankStatTile(
                                      label: isId ? 'Terpanjang' : 'Best',
                                      value: isId
                                          ? '${progress.longestStreakDays} hr'
                                          : '${progress.longestStreakDays} d',
                                      color: AstralithColors.mintEmerald,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: _RankStatTile(
                                      label: isId ? 'Total Catat' : 'Logs',
                                      value: '${progress.totalTransactions}',
                                      color: AstralithColors.skyCyan,
                                    ),
                                  ),
                                ],
                              ),

                              if (next != null) ...[
                                const SizedBox(height: 14),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        isId
                                            ? 'Menuju ${next.title}'
                                            : 'Next: ${next.title}',
                                        style: const TextStyle(
                                          color: AstralithColors.pureWhite,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '${(progress.progressToNext * 100).round()}%',
                                      style: AstralithTheme.numericStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                        color: next.primaryColor,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: Container(
                                    height: 7,
                                    color: Colors.white.withOpacity(0.10),
                                    child: FractionallySizedBox(
                                      alignment: Alignment.centerLeft,
                                      widthFactor: progress.progressToNext
                                          .clamp(0.04, 1.0),
                                      child: Container(
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            colors: [
                                              tier.primaryColor,
                                              next.primaryColor,
                                            ],
                                          ),
                                          borderRadius:
                                              BorderRadius.circular(6),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                  Text(
                                    isId
                                        ? 'Capai ${next.requiredStreak} hari streak atau ${next.requiredTransactions} transaksi tercatat'
                                        : 'Reach ${next.requiredStreak}-day streak or ${next.requiredTransactions} logged transactions',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: AstralithColors.mutedDarkText,
                                      fontSize: 11,
                                    ),
                                  ),
                                ],

                                const SizedBox(height: 14),
                                // Streak Shield Status + Share Rank Row
                                Row(
                                  children: [
                                    Expanded(
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 8,
                                        ),
                                        decoration: BoxDecoration(
                                          color: (progress.shieldRemainingThisMonth > 0
                                                  ? AstralithColors.skyCyan
                                                  : AstralithColors.solarYellow)
                                              .withOpacity(0.12),
                                          borderRadius:
                                              BorderRadius.circular(13),
                                          border: Border.all(
                                            color: (progress.shieldRemainingThisMonth >
                                                        0
                                                    ? AstralithColors.skyCyan
                                                    : AstralithColors.solarYellow)
                                                .withOpacity(0.32),
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            AstralithIcon(
                                              AwesomeIcon.shieldTick,
                                              size: 16,
                                              color: progress
                                                          .shieldRemainingThisMonth >
                                                      0
                                                  ? AstralithColors.skyCyan
                                                  : AstralithColors.solarYellow,
                                            ),
                                            const SizedBox(width: 7),
                                            Expanded(
                                              child: Text(
                                                progress.shieldRemainingThisMonth >
                                                        0
                                                    ? (isId
                                                        ? 'Streak Shield Siap (1×/bln)'
                                                        : 'Streak Shield Ready (1×/mo)')
                                                    : (isId
                                                        ? 'Shield Melindungi Streakmu'
                                                        : 'Shield Active This Month'),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  color:
                                                      AstralithColors.pureWhite,
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    GestureDetector(
                                      onTap: _isSharing ? null : _shareRankAsImage,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 8,
                                        ),
                                        decoration: BoxDecoration(
                                          color: tier.primaryColor,
                                          borderRadius:
                                              BorderRadius.circular(13),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            if (_isSharing)
                                              const SizedBox(
                                                width: 14,
                                                height: 14,
                                                child: CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                  color: AstralithColors.obsidianBg,
                                                ),
                                              )
                                            else
                                              const AstralithIcon(
                                                AwesomeIcon.send,
                                                size: 14,
                                                color: AstralithColors.obsidianBg,
                                              ),
                                            const SizedBox(width: 5),
                                            Text(
                                              _isSharing
                                                  ? (isId ? 'Membuat...' : 'Saving...')
                                                  : (isId ? 'Bagikan Kartu' : 'Share Card'),
                                              style: const TextStyle(
                                                color:
                                                    AstralithColors.obsidianBg,
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),

                        if (progress.weeklyMissions.isNotEmpty) ...[
                          const SizedBox(height: 18),
                          Text(
                            isId ? 'MISI MINGGUAN' : 'WEEKLY MISSIONS',
                            style: const TextStyle(
                              color: AstralithColors.mutedDarkText,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.0,
                            ),
                          ),
                          const SizedBox(height: 10),
                          ...progress.weeklyMissions.map(
                            (m) => Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 11,
                              ),
                              decoration: BoxDecoration(
                                color: m.completed
                                    ? AstralithColors.vibrantGreen
                                        .withOpacity(0.11)
                                    : const Color(0xFF1A1A21),
                                borderRadius: BorderRadius.circular(15),
                                border: Border.all(
                                  color: m.completed
                                      ? AstralithColors.vibrantGreen
                                          .withOpacity(0.42)
                                      : Colors.white.withOpacity(0.07),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      AstralithIcon(
                                        m.completed
                                            ? AwesomeIcon.tickCircle
                                            : AwesomeIcon.sparkle,
                                        size: 16,
                                        color: m.completed
                                            ? AstralithColors.vibrantGreen
                                            : tier.primaryColor,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          m.title(isId: isId),
                                          style: const TextStyle(
                                            color: AstralithColors.pureWhite,
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        '${m.current.clamp(0, m.target)}/${m.target}',
                                        style: AstralithTheme.numericStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          color: m.completed
                                              ? AstralithColors.vibrantGreen
                                              : tier.primaryColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 7),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(4),
                                    child: LinearProgressIndicator(
                                      value: m.progress,
                                      minHeight: 5,
                                      backgroundColor:
                                          Colors.white.withOpacity(0.08),
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        m.completed
                                            ? AstralithColors.vibrantGreen
                                            : tier.primaryColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],

                        const SizedBox(height: 18),

                        Text(
                          isId ? 'TINGKATAN RANK' : 'COSMIC LADDER',
                          style: const TextStyle(
                            color: AstralithColors.mutedDarkText,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.0,
                          ),
                        ),
                        const SizedBox(height: 10),

                        // All 7 Tiers
                        ...CosmicRankTier.values.map((t) {
                          final unlocked = t.index <= tier.index;
                          final isCurrent = t == tier;
                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 11,
                            ),
                            decoration: BoxDecoration(
                              color: isCurrent
                                  ? t.primaryColor.withOpacity(0.12)
                                  : const Color(0xFF1A1A21),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: isCurrent
                                    ? t.primaryColor.withOpacity(0.55)
                                    : Colors.white.withOpacity(0.07),
                              ),
                            ),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 46,
                                  height: 46,
                                  child: Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      CosmicRankEmblem(
                                        tier: t,
                                        size: 44,
                                        locked: !unlocked,
                                        showGlow: isCurrent,
                                      ),
                                      if (!unlocked)
                                        Positioned(
                                          right: 0,
                                          bottom: 0,
                                          child: Container(
                                            width: 17,
                                            height: 17,
                                            decoration: BoxDecoration(
                                              color: const Color(0xFF14141B),
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: Colors.white
                                                    .withOpacity(0.18),
                                                width: 1,
                                              ),
                                            ),
                                            alignment: Alignment.center,
                                            child: const AstralithIcon(
                                              AwesomeIcon.lock,
                                              size: 9.5,
                                              color:
                                                  AstralithColors.mutedDarkText,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Flexible(
                                            child: Text(
                                              t.title,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: unlocked
                                                    ? t.primaryColor
                                                    : Colors.white
                                                        .withOpacity(0.45),
                                                fontSize: 13,
                                                fontWeight: FontWeight.w800,
                                                letterSpacing: 0.7,
                                              ),
                                            ),
                                          ),
                                          if (isCurrent) ...[
                                            const SizedBox(width: 6),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 6,
                                                vertical: 1.5,
                                              ),
                                              decoration: BoxDecoration(
                                                color: t.primaryColor,
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                              ),
                                              child: Text(
                                                isId ? 'SAAT INI' : 'CURRENT',
                                                style: const TextStyle(
                                                  color: AstralithColors
                                                      .obsidianBg,
                                                  fontSize: 8.5,
                                                  fontWeight: FontWeight.w900,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        t == CosmicRankTier.stardust
                                            ? t.subtitle(isId: isId)
                                            : (isId
                                                ? '${t.requiredStreak} hari streak · atau ${t.requiredTransactions} transaksi'
                                                : '${t.requiredStreak}d streak · or ${t.requiredTransactions} logs'),
                                        style: const TextStyle(
                                          color: AstralithColors.mutedDarkText,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (unlocked)
                                  AstralithIcon(
                                    AwesomeIcon.tickCircle,
                                    size: 18,
                                    color: t.primaryColor,
                                  ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
      ],
    );
  }
}

/// High-resolution Obsidian Cosmic Poster captured as PNG when sharing Rank & Streak.
class _CosmicRankSharePoster extends StatelessWidget {
  const _CosmicRankSharePoster({
    required this.progress,
    required this.userName,
    required this.isId,
  });

  final CosmicRankProgress progress;
  final String userName;
  final bool isId;

  @override
  Widget build(BuildContext context) {
    final tier = progress.tier;
    final cleanName = userName.trim().isEmpty ? 'Astralith User' : userName.trim();

    return Material(
      color: Colors.transparent,
      child: Container(
        width: 360,
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 22),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(32),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.alphaBlend(
                tier.primaryColor.withOpacity(0.24),
                const Color(0xFF141521),
              ),
              const Color(0xFF0A0B10),
              Color.alphaBlend(
                tier.secondaryColor.withOpacity(0.18),
                const Color(0xFF0D0E15),
              ),
            ],
          ),
          border: Border.all(
            color: tier.primaryColor.withOpacity(0.45),
            width: 1.5,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Brand Top Pill
            Row(
              children: [
                ClipOval(
                  child: Image.asset(
                    'assets/images/astralith_logo.jpg',
                    width: 24,
                    height: 24,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(width: 8),
                const Text(
                  'ASTRALITH',
                  style: TextStyle(
                    color: AstralithColors.pureWhite,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 2.2,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: tier.primaryColor.withOpacity(0.16),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: tier.primaryColor.withOpacity(0.42),
                    ),
                  ),
                  child: Text(
                    isId ? 'PERINGKAT STREAK' : 'COSMIC RANK',
                    style: TextStyle(
                      color: tier.primaryColor,
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.0,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 22),

            // Glowing Cosmic Emblem
            CosmicRankEmblem(
              tier: tier,
              size: 132,
              showGlow: true,
            ),

            const SizedBox(height: 14),

            Text(
              tier.title,
              style: TextStyle(
                color: tier.primaryColor,
                fontSize: 28,
                fontWeight: FontWeight.w900,
                letterSpacing: 2.4,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              tier.subtitle(isId: isId),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white.withOpacity(0.72),
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
              ),
            ),

            const SizedBox(height: 12),

            // User Name Badge
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.07),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white.withOpacity(0.12)),
              ),
              child: Text(
                cleanName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AstralithColors.pureWhite,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),

            const SizedBox(height: 20),

            // 3 Key Metric Cards
            Row(
              children: [
                Expanded(
                  child: _RankStatTile(
                    label: isId ? 'Streak Aktif' : 'Active Streak',
                    value: isId
                        ? '${progress.currentStreakDays} hr'
                        : '${progress.currentStreakDays} d',
                    color: AstralithColors.solarYellow,
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: _RankStatTile(
                    label: isId ? 'Terpanjang' : 'Best Streak',
                    value: isId
                        ? '${progress.longestStreakDays} hr'
                        : '${progress.longestStreakDays} d',
                    color: AstralithColors.mintEmerald,
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: _RankStatTile(
                    label: isId ? 'Total Catat' : 'Total Logs',
                    value: '${progress.totalTransactions}',
                    color: AstralithColors.skyCyan,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 18),

            // Footer watermark
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.04),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.white.withOpacity(0.07)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AstralithIcon(
                    AwesomeIcon.sparkle,
                    size: 13,
                    color: tier.primaryColor,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    isId
                        ? 'Catat Uang Cerdas · Astralith App'
                        : 'Smart Finance Tracker · Astralith App',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.60),
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.3,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RankStatTile extends StatelessWidget {
  const _RankStatTile({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: AstralithTheme.numericStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AstralithColors.mutedDarkText,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
