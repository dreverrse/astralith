import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/astralith_colors.dart';
import '../../../core/theme/astralith_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/utils/thousands_input_formatter.dart';
import '../../../core/widgets/astralith_icon.dart';
import '../../../core/widgets/icongraphik_asset.dart';
import '../../../data/models/manual_asset.dart';
import '../../../state/astralith_providers.dart';

class WealthLineItem {
  const WealthLineItem({
    required this.id,
    required this.title,
    required this.valueDisplay,
    this.subtitle,
    this.onTap,
    this.onDelete,
  });

  final String id;
  final String title;
  final double valueDisplay;
  final String? subtitle;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;
}

class WealthCategoryGroup {
  const WealthCategoryGroup({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.totalDisplay,
    required this.gradient,
    required this.icon,
    required this.items,
    this.duotoneIcon,
    this.artIcon,
    this.sharePercent = 0,
    this.changePercent,
    this.isLiability = false,
    this.onAddTap,
    this.onViewAllOverride,
    this.emptyCtaLabel,
  });

  final String id;
  final String title;
  final String subtitle;
  final double totalDisplay;
  final List<Color> gradient;
  final IconData icon;
  final AwesomeIcon? duotoneIcon;
  final IconGraphikArt? artIcon;
  final List<WealthLineItem> items;
  final double sharePercent;
  final double? changePercent;
  final bool isLiability;
  final VoidCallback? onAddTap;
  final VoidCallback? onViewAllOverride;
  final String? emptyCtaLabel;
}

/// Apple Wallet-style Stacked Colored Accordion Wealth Deck (inspired by ref2 & ref3):
/// - Overlapping rounded gradient category cards with top shadow separation
/// - Right-aligned bold value + dark frosted badge (% share OR ↑/↓ change%)
/// - Tapping any card smoothly expands to show top 3 items + "Lihat X item" white pill + "+" button!
class WealthCardStack extends StatelessWidget {
  const WealthCardStack({
    super.key,
    required this.groups,
    required this.expandedGroupId,
    required this.showShareBadge,
    required this.isId,
    required this.formatAmount,
    required this.onToggleExpand,
    required this.onViewAllItems,
  });

  final List<WealthCategoryGroup> groups;
  final String? expandedGroupId;
  final bool showShareBadge;
  final bool isId;
  final String Function(double v, {bool compact}) formatAmount;
  final ValueChanged<String> onToggleExpand;
  final ValueChanged<WealthCategoryGroup> onViewAllItems;

  @override
  Widget build(BuildContext context) {
    if (groups.isEmpty) return const SizedBox.shrink();
    final p = AstralithPalette.of(context);

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(p.isDark ? 0.36 : 0.12),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(groups.length, (idx) {
            final g = groups[idx];
            final isFirst = idx == 0;
            final isLast = idx == groups.length - 1;
            final isExpanded = expandedGroupId == g.id;
            final topItems = g.items.take(3).toList();
            final prevBottomColor =
                isFirst ? Colors.transparent : groups[idx - 1].gradient.last;

            return Container(
              color: prevBottomColor,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.vertical(
                    top: const Radius.circular(24),
                    bottom: isLast
                        ? const Radius.circular(26)
                        : Radius.zero,
                  ),
                  onTap: () {
                    AstralithHaptics.light();
                    onToggleExpand(g.id);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOutCubic,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: g.gradient,
                      ),
                      borderRadius: BorderRadius.vertical(
                        top: const Radius.circular(24),
                        bottom: isLast
                            ? const Radius.circular(26)
                            : Radius.zero,
                      ),
                      border: Border(
                        top: BorderSide(
                          color: Colors.white.withOpacity(isFirst ? 0.18 : 0.24),
                          width: 0.9,
                        ),
                      ),
                      boxShadow: isFirst
                          ? null
                          : [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.24),
                                blurRadius: 12,
                                offset: const Offset(0, -4),
                              ),
                            ],
                    ),
                    padding: EdgeInsets.fromLTRB(
                      16,
                      16,
                      16,
                      isLast ? 18 : 20,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Card Header Row: Rounded Icon + Title/Subtitle + Value/Badge
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.18),
                                borderRadius: BorderRadius.circular(13),
                                border: Border.all(
                                  color: Colors.white.withOpacity(0.16),
                                ),
                              ),
                              alignment: Alignment.center,
                              child: g.artIcon != null
                                  ? IconGraphikImage(
                                      g.artIcon!,
                                      size: 26,
                                      forceDark: true,
                                    )
                                  : g.duotoneIcon != null
                                      ? AstralithIcon(
                                          g.duotoneIcon!,
                                          size: 20,
                                          color: Colors.white,
                                        )
                                      : Icon(
                                          g.icon,
                                          size: 20,
                                          color: Colors.white,
                                        ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    g.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AstralithTheme.displayStyle(
                                      color: Colors.white,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -0.2,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    g.subtitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Colors.white.withOpacity(0.76),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  g.isLiability && g.totalDisplay > 0
                                      ? '-${formatAmount(g.totalDisplay, compact: false)}'
                                      : formatAmount(
                                          g.totalDisplay,
                                          compact: false,
                                        ),
                                  style: AstralithTheme.numericStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                                if (!g.isLiability) ...[
                                  const SizedBox(height: 5),
                                  _CardMetricBadge(
                                    showShareBadge: showShareBadge,
                                    sharePercent: g.sharePercent,
                                    changePercent: g.changePercent,
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),

                        // Smooth Accordion Expansion (matches "Investasi" expanded card in ref2.jpg!)
                        AnimatedCrossFade(
                          duration: const Duration(milliseconds: 240),
                          sizeCurve: Curves.easeOutCubic,
                          crossFadeState: isExpanded
                              ? CrossFadeState.showSecond
                              : CrossFadeState.showFirst,
                          firstChild: const SizedBox.shrink(),
                          secondChild: Padding(
                            padding: const EdgeInsets.only(top: 16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (topItems.isEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: Text(
                                      isId
                                          ? 'Belum ada item di kategori ini. Ketuk + untuk menambah.'
                                          : 'No items in this category yet. Tap + to add.',
                                      style: TextStyle(
                                        color: Colors.white.withOpacity(0.78),
                                        fontSize: 12.5,
                                      ),
                                    ),
                                  )
                                else ...[
                                  for (final item in topItems)
                                    InkWell(
                                      borderRadius: BorderRadius.circular(10),
                                      onTap: item.onTap,
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 6,
                                        ),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                item.title,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color: Colors.white
                                                      .withOpacity(0.92),
                                                  fontSize: 13.5,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            Text(
                                              formatAmount(
                                                item.valueDisplay,
                                                compact: false,
                                              ),
                                              style:
                                                  AstralithTheme.numericStyle(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w700,
                                                color: Colors.white,
                                              ),
                                            ),
                                            if (item.onTap != null) ...[
                                              const SizedBox(width: 4),
                                              Icon(
                                                Icons.chevron_right_rounded,
                                                size: 16,
                                                color: Colors.white
                                                    .withOpacity(0.7),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ),
                                  const SizedBox(height: 12),
                                ],

                                // Bottom Pill Row:
                                // - When empty: single crisp white CTA button (NO duplicate '+' button!)
                                // - When populated: "Lihat X item" (view all/page) + optional '+' (quick add)
                                Row(
                                  children: [
                                    Expanded(
                                      child: ElevatedButton(
                                        onPressed: () {
                                          AstralithHaptics.light();
                                          if (g.items.isEmpty) {
                                            if (g.onAddTap != null) {
                                              g.onAddTap!();
                                            } else if (g.onViewAllOverride !=
                                                null) {
                                              g.onViewAllOverride!();
                                            } else {
                                              onViewAllItems(g);
                                            }
                                          } else if (g.onViewAllOverride !=
                                              null) {
                                            g.onViewAllOverride!();
                                          } else {
                                            onViewAllItems(g);
                                          }
                                        },
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: Colors.white,
                                          foregroundColor:
                                              const Color(0xFF111318),
                                          elevation: 0,
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 13,
                                          ),
                                          shape: const StadiumBorder(),
                                        ),
                                        child: Text(
                                          g.items.isEmpty
                                              ? (g.emptyCtaLabel ??
                                                  (g.onAddTap != null
                                                      ? (isId
                                                          ? '+ Tambah item'
                                                          : '+ Add item')
                                                      : (isId
                                                          ? 'Buka halaman'
                                                          : 'Open page')))
                                              : (isId
                                                  ? 'Lihat ${g.items.length} item'
                                                  : 'View ${g.items.length} items'),
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                    ),
                                    if (g.items.isNotEmpty &&
                                        g.onAddTap != null) ...[
                                      const SizedBox(width: 10),
                                      Material(
                                        color: Colors.white.withOpacity(0.18),
                                        shape: const CircleBorder(),
                                        child: InkWell(
                                          customBorder: const CircleBorder(),
                                          onTap: () {
                                            AstralithHaptics.light();
                                            g.onAddTap!();
                                          },
                                          child: Container(
                                            width: 46,
                                            height: 46,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: Colors.white
                                                    .withOpacity(0.32),
                                              ),
                                            ),
                                            alignment: Alignment.center,
                                            child: const Icon(
                                              Icons.add_rounded,
                                              size: 22,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}

class _CardMetricBadge extends StatelessWidget {
  const _CardMetricBadge({
    required this.showShareBadge,
    required this.sharePercent,
    this.changePercent,
  });

  final bool showShareBadge;
  final double sharePercent;
  final double? changePercent;

  @override
  Widget build(BuildContext context) {
    final String text;
    if (!showShareBadge && changePercent != null) {
      final arrow = changePercent! >= 0 ? '↑' : '↓';
      text = '$arrow ${changePercent!.abs().toStringAsFixed(1)}%';
    } else {
      final pctStr = sharePercent >= 10
          ? '${sharePercent.round()}%'
          : (sharePercent >= 0.1
              ? '${sharePercent.toStringAsFixed(1)}%'
              : '0%');
      text = pctStr;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.28),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: AstralithTheme.numericStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
    );
  }
}

/// Bottom sheet displaying all items inside a selected wealth category ("Lihat X item").
class WealthCategoryDetailSheet extends StatelessWidget {
  const WealthCategoryDetailSheet({
    super.key,
    required this.group,
    required this.isId,
    required this.formatAmount,
  });

  final WealthCategoryGroup group;
  final bool isId;
  final String Function(double v, {bool compact}) formatAmount;

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(top: BorderSide(color: p.borderStrong)),
      ),
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        MediaQuery.of(context).padding.bottom + 22,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.78,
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
                  color: p.borderStrong,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: group.gradient),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: group.artIcon != null
                      ? IconGraphikImage(
                          group.artIcon!,
                          size: 24,
                          forceDark: true,
                        )
                      : group.duotoneIcon != null
                          ? AstralithIcon(
                              group.duotoneIcon!,
                              size: 19,
                              color: Colors.white,
                            )
                          : Icon(group.icon, size: 19, color: Colors.white),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        group.title,
                        style: AstralithTheme.displayStyle(
                          color: p.ink,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        group.isLiability && group.totalDisplay > 0
                            ? '-${formatAmount(group.totalDisplay, compact: false)}'
                            : formatAmount(group.totalDisplay, compact: false),
                        style: AstralithTheme.numericStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: p.inkSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (group.onAddTap != null)
                  Material(
                    color: p.pillActiveBg,
                    borderRadius: BorderRadius.circular(16),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () {
                        Navigator.of(context).pop();
                        group.onAddTap!();
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        child: Text(
                          isId ? '+ Tambah' : '+ Add',
                          style: TextStyle(
                            color: p.pillActiveInk,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Divider(height: 1, color: p.divider),
            const SizedBox(height: 8),
            if (group.items.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 28),
                child: Text(
                  isId ? 'Belum ada aset di kategori ini.' : 'No assets yet.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: p.inkSecondary, fontSize: 13),
                ),
              )
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: group.items.length,
                  separatorBuilder: (_, __) => Divider(
                    height: 1,
                    color: p.divider,
                  ),
                  itemBuilder: (_, idx) {
                    final item = group.items[idx];
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 2,
                        vertical: 2,
                      ),
                      onTap: item.onTap == null
                          ? null
                          : () {
                              Navigator.of(context).pop();
                              item.onTap!();
                            },
                      title: Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: p.ink,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: item.subtitle != null
                          ? Text(
                              item.subtitle!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: p.inkSecondary,
                                fontSize: 12,
                              ),
                            )
                          : null,
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            formatAmount(item.valueDisplay, compact: false),
                            style: AstralithTheme.numericStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: p.ink,
                            ),
                          ),
                          if (item.onDelete != null) ...[
                            const SizedBox(width: 4),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              tooltip: isId ? 'Hapus Aset' : 'Delete Asset',
                              onPressed: () async {
                                AstralithHaptics.medium();
                                final confirmed = await showDialog<bool>(
                                  context: context,
                                  builder: (dialogCtx) => AlertDialog(
                                    backgroundColor: p.surface,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(24),
                                      side: BorderSide(color: p.borderStrong),
                                    ),
                                    title: Text(
                                      isId ? 'Hapus Aset?' : 'Delete Asset?',
                                      style: TextStyle(
                                        color: p.ink,
                                        fontSize: 18,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    content: Text(
                                      isId
                                          ? 'Yakin ingin menghapus "${item.title}" dari daftar asetmu?'
                                          : 'Remove "${item.title}" permanently from your assets?',
                                      style: TextStyle(
                                        color: p.inkSecondary,
                                        fontSize: 13.5,
                                        height: 1.45,
                                      ),
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.of(dialogCtx).pop(false),
                                        child: Text(
                                          isId ? 'Batal' : 'Cancel',
                                          style: TextStyle(
                                            color: p.inkSecondary,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      ElevatedButton(
                                        onPressed: () =>
                                            Navigator.of(dialogCtx).pop(true),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor:
                                              AstralithColors.errorRed,
                                          foregroundColor: Colors.white,
                                          elevation: 0,
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(14),
                                          ),
                                        ),
                                        child: Text(
                                          isId ? 'Hapus' : 'Delete',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                                if (confirmed != true) return;
                                item.onDelete!();
                                AstralithHaptics.success();
                                if (context.mounted) {
                                  Navigator.of(context).pop();
                                }
                              },
                              icon: const AstralithIcon(
                                AwesomeIcon.trash,
                                size: 15,
                                color: AstralithColors.novaCoral,
                              ),
                            ),
                          ] else if (item.onTap != null) ...[
                            const SizedBox(width: 4),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: p.inkTertiary,
                            ),
                          ],
                        ],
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

/// Modal Sheet for adding physical / custom wealth assets (Properti, Kendaraan, Gadget, Perhiasan, Aset Lain).
class AddManualAssetSheet extends ConsumerStatefulWidget {
  const AddManualAssetSheet({
    super.key,
    required this.displayCurrency,
    required this.isId,
    this.initialCategory = ManualAssetCategory.property,
  });

  final String displayCurrency;
  final bool isId;
  final ManualAssetCategory initialCategory;

  @override
  ConsumerState<AddManualAssetSheet> createState() =>
      _AddManualAssetSheetState();
}

class _AddManualAssetSheetState extends ConsumerState<AddManualAssetSheet> {
  late ManualAssetCategory _category;
  final _nameCtrl = TextEditingController();
  final _valueCtrl = TextEditingController();
  final _costCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _category = widget.initialCategory;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _valueCtrl.dispose();
    _costCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    final isId = widget.isId;

    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(top: BorderSide(color: p.borderStrong)),
      ),
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: p.borderStrong,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                isId ? 'Tambah Aset Fisik / Kekayaan' : 'Add Physical Asset',
                style: AstralithTheme.displayStyle(
                  color: p.ink,
                  fontSize: 18.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),

              // Category Pills
              SizedBox(
                height: 36,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: ManualAssetCategory.values.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 7),
                  itemBuilder: (_, idx) {
                    final cat = ManualAssetCategory.values[idx];
                    final active = _category == cat;
                    return GestureDetector(
                      onTap: () {
                        AstralithHaptics.light();
                        setState(() => _category = cat);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          gradient: active
                              ? LinearGradient(colors: cat.cardGradient)
                              : null,
                          color: active ? null : p.surfaceElevated,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: active ? Colors.transparent : p.border,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              cat.iconData,
                              size: 14,
                              color: active ? Colors.white : p.inkSecondary,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              cat.label(isId),
                              style: TextStyle(
                                color: active ? Colors.white : p.ink,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 14),

              TextField(
                controller: _nameCtrl,
                style: TextStyle(color: p.ink, fontWeight: FontWeight.w600),
                decoration: InputDecoration(
                  labelText: isId ? 'Nama Aset' : 'Asset Name',
                  hintText: isId
                      ? 'Mis. Rumah BSD, Honda HRV, MacBook Pro'
                      : 'e.g. Home, Car, MacBook Pro',
                  labelStyle: TextStyle(color: p.inkSecondary),
                  hintStyle: TextStyle(color: p.inkTertiary),
                  filled: true,
                  fillColor: p.surfaceElevated,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: p.border),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _valueCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: const [ThousandsSeparatorInputFormatter()],
                style: AstralithTheme.numericStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: p.ink,
                ),
                decoration: InputDecoration(
                  labelText:
                      '${isId ? 'Nilai Estimasi Sekarang' : 'Current Value'} (${widget.displayCurrency})',
                  labelStyle: TextStyle(color: p.inkSecondary),
                  filled: true,
                  fillColor: p.surfaceElevated,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: p.border),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _costCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: const [ThousandsSeparatorInputFormatter()],
                style: AstralithTheme.numericStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: p.ink,
                ),
                decoration: InputDecoration(
                  labelText:
                      '${isId ? 'Harga Beli / Modal (opsional)' : 'Purchase Price (optional)'} (${widget.displayCurrency})',
                  labelStyle: TextStyle(color: p.inkSecondary),
                  filled: true,
                  fillColor: p.surfaceElevated,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: p.border),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () async {
                  final name = _nameCtrl.text.trim();
                  final valDisp = ThousandsSeparatorInputFormatter.parse(
                        _valueCtrl.text,
                      ) ??
                      0;
                  if (name.isEmpty || valDisp <= 0) {
                    AstralithHaptics.error();
                    return;
                  }
                  final costDisp = ThousandsSeparatorInputFormatter.parse(
                        _costCtrl.text,
                      ) ??
                      valDisp;
                  final valIdr = CurrencyFormatter.convert(
                    amount: valDisp,
                    fromCurrency: widget.displayCurrency,
                    toCurrency: 'IDR',
                  );
                  final costIdr = CurrencyFormatter.convert(
                    amount: costDisp > 0 ? costDisp : valDisp,
                    fromCurrency: widget.displayCurrency,
                    toCurrency: 'IDR',
                  );
                  await ref.read(manualAssetsProvider.notifier).addAsset(
                        name: name,
                        category: _category,
                        currentValueIdr: valIdr,
                        costBasisIdr: costIdr,
                        note: _noteCtrl.text.trim(),
                      );
                  AstralithHaptics.success();
                  if (context.mounted) Navigator.of(context).pop();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: p.pillActiveBg,
                  foregroundColor: p.pillActiveInk,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                child: Text(
                  isId ? 'Simpan Aset' : 'Save Asset',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
