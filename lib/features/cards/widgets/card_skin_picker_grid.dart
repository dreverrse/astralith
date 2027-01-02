import 'package:flutter/material.dart';

import '../../../core/theme/astralith_colors.dart';
import '../../../core/theme/astralith_theme.dart';
import '../../../core/utils/haptics.dart';
import '../../../services/card_skin_catalog_service.dart';
import 'card_skin_backdrop.dart';

/// Sleek 2-column "Desain kartu" real bank card gallery backed by Astralith's
/// Hybrid CDN (bundled top Indonesian bank cards + on-demand CDN catalog).
class CardSkinPickerGrid extends StatefulWidget {
  const CardSkinPickerGrid({
    super.key,
    required this.selectedSkinId,
    required this.cardLabel,
    required this.isId,
    required this.palette,
    required this.onSelectSkin,
  });

  final String? selectedSkinId;
  final String cardLabel;
  final bool isId;
  final AstralithPalette palette;
  final ValueChanged<String?> onSelectSkin;

  @override
  State<CardSkinPickerGrid> createState() => _CardSkinPickerGridState();
}

class _CardSkinPickerGridState extends State<CardSkinPickerGrid> {
  final TextEditingController _searchCtrl = TextEditingController();
  CardSkinCategory _category = CardSkinCategory.all;
  String _query = '';
  bool _syncing = false;

  @override
  void initState() {
    super.initState();
    _syncCatalog();
  }

  Future<void> _syncCatalog() async {
    setState(() => _syncing = true);
    final needForce =
        CardSkinCatalogService.all.length <= CardSkinCatalogService.seedEntries.length;
    final updated = await CardSkinCatalogService.refreshFromCdn(force: needForce);
    if (!mounted) return;
    setState(() => _syncing = false);
    if (updated) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final isId = widget.isId;
    final results = CardSkinCatalogService.search(
      query: _query,
      category: _category,
      preferredCardLabel: widget.cardLabel,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Search box with crisp Search action & clear button (always stays above keyboard)
        Row(
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: p.surfaceElevated,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: p.border),
                ),
                child: TextField(
                  controller: _searchCtrl,
                  textInputAction: TextInputAction.search,
                  onChanged: (val) => setState(() => _query = val),
                  onSubmitted: (_) => FocusScope.of(context).unfocus(),
                  style: TextStyle(
                    color: p.ink,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                  decoration: InputDecoration(
                    hintText: isId
                        ? 'Cari BCA, Mandiri, GoPay, OVO, Jago, BRI...'
                        : 'Search BCA, Mandiri, GoPay, OVO, Jago, BRI...',
                    hintStyle: TextStyle(
                      color: p.inkTertiary,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      size: 18,
                      color: p.inkSecondary,
                    ),
                    suffixIcon: _query.isNotEmpty
                        ? IconButton(
                            icon: Icon(
                              Icons.close_rounded,
                              size: 16,
                              color: p.inkSecondary,
                            ),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _query = '');
                            },
                          )
                        : null,
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 11,
                    ),
                  ),
                ),
              ),
            ),
            if (MediaQuery.of(context).viewInsets.bottom > 60) ...[
              const SizedBox(width: 8),
              Material(
                color: p.pillActiveBg,
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () {
                    AstralithHaptics.light();
                    FocusScope.of(context).unfocus();
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 12,
                    ),
                    child: Text(
                      isId ? 'Cari' : 'Search',
                      style: TextStyle(
                        color: p.pillActiveInk,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 10),

        // Category filter chips + Default procedural option
        SizedBox(
          height: 34,
          child: ListView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            children: [
              ...CardSkinCategory.values.map((cat) {
                final active = _category == cat;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: GestureDetector(
                    onTap: () {
                      AstralithHaptics.light();
                      setState(() => _category = cat);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: active ? p.pillActiveBg : p.surfaceElevated,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: active ? Colors.transparent : p.border,
                        ),
                      ),
                      child: Text(
                        cat.label(isId),
                        style: TextStyle(
                          color: active ? p.pillActiveInk : p.inkSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                );
              }),
              if (widget.selectedSkinId != null)
                GestureDetector(
                  onTap: () {
                    AstralithHaptics.light();
                    widget.onSelectSkin(null);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: p.surfaceElevated,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: p.borderStrong),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.layers_clear_rounded,
                          size: 13,
                          color: p.inkSecondary,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          isId ? 'Kartu Polos' : 'Plain Card',
                          style: TextStyle(
                            color: p.inkSecondary,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Header count matching "Semua desain IDR (35)"
        Row(
          children: [
            Expanded(
              child: Text(
                isId
                    ? 'Semua desain (${results.length})'
                    : 'All designs (${results.length})',
                style: AstralithTheme.displayStyle(
                  color: p.ink,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (_syncing)
              SizedBox(
                width: 13,
                height: 13,
                child: CircularProgressIndicator(
                  strokeWidth: 1.8,
                  color: p.inkTertiary,
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),

        if (results.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Column(
              children: [
                Icon(
                  Icons.credit_card_off_rounded,
                  size: 32,
                  color: p.inkTertiary,
                ),
                const SizedBox(height: 8),
                Text(
                  isId
                      ? 'Desain kartu tidak ditemukan'
                      : 'No matching card design found',
                  style: TextStyle(
                    color: p.inkSecondary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          )
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: results.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 14,
              childAspectRatio: 1.24,
            ),
            itemBuilder: (context, idx) {
              final skin = results[idx];
              final selected = widget.selectedSkinId == skin.id;
              return GestureDetector(
                onTap: () {
                  AstralithHaptics.light();
                  FocusScope.of(context).unfocus();
                  widget.onSelectSkin(selected ? null : skin.id);
                },
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AspectRatio(
                      aspectRatio: kPhysicalCardAspectRatio,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(
                            color: selected
                                ? p.pillActiveBg
                                : (skin.isDarkSurface
                                    ? Colors.white.withOpacity(0.18)
                                    : Colors.black.withOpacity(0.12)),
                            width: selected ? 2.2 : 0.9,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(
                                selected ? 0.30 : 0.16,
                              ),
                              blurRadius: selected ? 12 : 6,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            CardSkinBackdrop(
                              skin: skin,
                              borderRadius: BorderRadius.circular(
                                selected ? 10.8 : 12,
                              ),
                              showSheen: false,
                            ),
                            if (selected)
                              Positioned(
                                top: 6,
                                right: 6,
                                child: Container(
                                  width: 22,
                                  height: 22,
                                  decoration: BoxDecoration(
                                    color: p.pillActiveBg,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: p.surface,
                                      width: 1.8,
                                    ),
                                  ),
                                  child: Icon(
                                    Icons.check_rounded,
                                    size: 13,
                                    color: p.pillActiveInk,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      skin.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: selected ? p.ink : p.inkSecondary,
                        fontSize: 12,
                        fontWeight:
                            selected ? FontWeight.w800 : FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }
}
