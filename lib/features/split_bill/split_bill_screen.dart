import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/theme/astralith_colors.dart';
import '../../core/theme/astralith_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/haptics.dart';
import '../../core/utils/thousands_input_formatter.dart';
import '../../core/widgets/ambient_aurora_backdrop.dart';
import '../../core/widgets/astralith_icon.dart';
import '../../core/widgets/smooth_segmented_control.dart';
import '../../data/models/debt_record.dart';
import '../../state/astralith_providers.dart';

class _SplitParticipant {
  _SplitParticipant({
    required this.name,
    this.isMe = false,
    double customAmount = 0,
  }) : amountCtrl = TextEditingController(
          text: customAmount > 0 ? customAmount.toStringAsFixed(0) : '',
        );

  String name;
  final bool isMe;
  final TextEditingController amountCtrl;

  double get customAmount =>
      ThousandsSeparatorInputFormatter.parse(amountCtrl.text) ?? 0;

  void dispose() => amountCtrl.dispose();
}

/// Smart Patungan / Split Bill Calculator with Tax/Service Charge,
/// WhatsApp/Chat summary sharing, and 1-tap auto-save to Piutang (Receivables).
class SplitBillScreen extends ConsumerStatefulWidget {
  const SplitBillScreen({
    super.key,
    this.initialTitle,
    this.initialAmount,
  });

  final String? initialTitle;
  final double? initialAmount;

  @override
  ConsumerState<SplitBillScreen> createState() => _SplitBillScreenState();
}

class _SplitBillScreenState extends ConsumerState<SplitBillScreen> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _totalCtrl;
  final TextEditingController _newPersonCtrl = TextEditingController();
  final List<_SplitParticipant> _participants = [];

  int _modeIdx = 0; // 0 = Bagi Rata (Equal), 1 = Per Orang (Custom)
  double _taxPct = 0;
  double _servicePct = 0;
  String? _selectedWalletLabel;
  bool _savingDebts = false;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.initialTitle ?? '');
    _totalCtrl = TextEditingController(
      text: widget.initialAmount != null && widget.initialAmount! > 0
          ? widget.initialAmount!.round().toString()
          : '',
    );
    _participants.addAll([
      _SplitParticipant(name: 'Saya', isMe: true),
      _SplitParticipant(name: 'Teman 1'),
      _SplitParticipant(name: 'Teman 2'),
    ]);
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _totalCtrl.dispose();
    _newPersonCtrl.dispose();
    for (final p in _participants) {
      p.dispose();
    }
    super.dispose();
  }

  double get _baseSubtotal {
    if (_modeIdx == 0) {
      return ThousandsSeparatorInputFormatter.parse(_totalCtrl.text) ?? 0;
    }
    double sum = 0;
    for (final p in _participants) {
      sum += p.customAmount;
    }
    return sum;
  }

  double get _grandTotal =>
      _baseSubtotal * (1 + (_taxPct / 100.0) + (_servicePct / 100.0));

  double _shareFor(_SplitParticipant p) {
    if (_participants.isEmpty) return 0;
    if (_modeIdx == 0) {
      return _grandTotal / _participants.length;
    }
    return p.customAmount * (1 + (_taxPct / 100.0) + (_servicePct / 100.0));
  }

  void _addParticipant([String? presetName]) {
    final raw = (presetName ?? _newPersonCtrl.text).trim();
    final name = raw.isEmpty ? 'Teman ${_participants.length}' : raw;
    AstralithHaptics.light();
    setState(() {
      _participants.add(_SplitParticipant(name: name));
      _newPersonCtrl.clear();
    });
  }

  String _buildShareText({
    required String displayCurrency,
    required String languageCode,
  }) {
    final isId = languageCode == 'id';
    final title = _titleCtrl.text.trim().isEmpty
        ? (isId ? 'Patungan' : 'Split Bill')
        : _titleCtrl.text.trim();
    String fmt(double v) => CurrencyFormatter.formatInline(
          v,
          currency: displayCurrency,
          languageCode: languageCode,
        );

    final buf = StringBuffer();
    buf.writeln('🧾 ${isId ? 'Rincian Patungan' : 'Split Bill'}: $title');
    buf.writeln('${isId ? 'Subtotal' : 'Subtotal'}: ${fmt(_baseSubtotal)}');
    if (_taxPct > 0 || _servicePct > 0) {
      buf.writeln(
        '${isId ? 'Pajak' : 'Tax'} ${_taxPct.toStringAsFixed(0)}% · Service ${_servicePct.toStringAsFixed(0)}%',
      );
    }
    buf.writeln('Total: ${fmt(_grandTotal)}');
    buf.writeln('');
    for (final p in _participants) {
      final share = _shareFor(p);
      buf.writeln('• ${p.name}: ${fmt(share)}');
    }
    if (_selectedWalletLabel != null && _selectedWalletLabel!.isNotEmpty) {
      buf.writeln('');
      buf.writeln(
        isId
            ? '💳 Transfer ke: $_selectedWalletLabel'
            : '💳 Pay via: $_selectedWalletLabel',
      );
    }
    buf.write('\n— Astralith');
    return buf.toString();
  }

  Future<void> _saveToReceivables({
    required bool isId,
  }) async {
    if (_grandTotal <= 0 || _savingDebts) {
      AstralithHaptics.error();
      return;
    }
    final others = _participants
        .where((p) => !p.isMe && _shareFor(p) > 0)
        .toList();
    if (others.isEmpty) {
      AstralithHaptics.error();
      return;
    }

    setState(() => _savingDebts = true);
    AstralithHaptics.medium();

    final title = _titleCtrl.text.trim().isEmpty
        ? (isId ? 'Patungan' : 'Split Bill')
        : _titleCtrl.text.trim();
    final notifier = ref.read(astralithProvider.notifier);
    for (final p in others) {
      await notifier.addDebtRecord(
        personName: p.name,
        type: DebtType.receivable,
        totalAmountDisplayCurrency: _shareFor(p),
        note: isId ? 'Patungan: $title' : 'Split bill: $title',
      );
    }

    if (!mounted) return;
    setState(() => _savingDebts = false);
    AstralithHaptics.success();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            isId
                ? '${others.length} tagihan patungan disimpan ke Hutang & Piutang!'
                : 'Saved ${others.length} split shares to Receivables!',
          ),
          behavior: SnackBarBehavior.floating,
          backgroundColor: AstralithColors.vibrantGreen,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(astralithProvider).valueOrNull;
    if (state == null) {
      return const Scaffold(
        backgroundColor: AstralithColors.obsidianBg,
        body: Center(
          child: CircularProgressIndicator(color: AstralithColors.solarYellow),
        ),
      );
    }

    final isId = state.user.languageCode == 'id';
    final displayCurrency = state.displayCurrency;
    _selectedWalletLabel ??=
        state.cards.isNotEmpty ? state.cards.first.label : null;

    String fmt(double v) => CurrencyFormatter.formatInline(
          v,
          currency: displayCurrency,
          languageCode: state.user.languageCode,
        );

    return Scaffold(
      backgroundColor: AstralithColors.obsidianBg,
      body: Stack(
        children: [
          const Positioned.fill(child: AmbientAuroraBackdrop()),
          SafeArea(
            child: Column(
              children: [
                // Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: () {
                          AstralithHaptics.light();
                          Navigator.of(context).pop();
                        },
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AstralithColors.glassFill,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AstralithColors.glassBorder,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: const AstralithIcon(
                            AwesomeIcon.arrowLeft,
                            size: 19,
                            color: AstralithColors.pureWhite,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isId ? 'Patungan / Split Bill' : 'Smart Split Bill',
                              style: const TextStyle(
                                color: AstralithColors.pureWhite,
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              isId
                                  ? 'Hitung adil + pajak, share WA & simpan ke Piutang'
                                  : 'Split fairly with tax, share to chat & save Receivables',
                              style: const TextStyle(
                                color: AstralithColors.mutedDarkText,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 36),
                    children: [
                      SmoothSegmentedControl(
                        labels: isId
                            ? const ['Bagi Rata', 'Per Orang']
                            : const ['Equal Split', 'Custom Split'],
                        selectedIndex: _modeIdx,
                        onChanged: (i) => setState(() => _modeIdx = i),
                      ),
                      const SizedBox(height: 14),

                      // Event Title & Total Input Card
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1A1A22),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.08),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            TextField(
                              controller: _titleCtrl,
                              style: const TextStyle(
                                color: AstralithColors.pureWhite,
                                fontWeight: FontWeight.w600,
                              ),
                              decoration: InputDecoration(
                                labelText: isId
                                    ? 'Nama Acara / Restoran'
                                    : 'Event / Restaurant Name',
                                hintText: isId
                                    ? 'Misal: Makan Malam Bareng'
                                    : 'e.g. Friday Dinner',
                                labelStyle: const TextStyle(
                                  color: AstralithColors.mutedDarkText,
                                ),
                                hintStyle: TextStyle(
                                  color: Colors.white.withOpacity(0.28),
                                ),
                                filled: true,
                                fillColor: const Color(0xFF121219),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                            ),
                            if (_modeIdx == 0) ...[
                              const SizedBox(height: 10),
                              TextField(
                                controller: _totalCtrl,
                                keyboardType: TextInputType.number,
                                inputFormatters: [
                                  ThousandsSeparatorInputFormatter(),
                                ],
                                onChanged: (_) => setState(() {}),
                                style: AstralithTheme.numericStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: AstralithColors.solarYellow,
                                ),
                                decoration: InputDecoration(
                                  labelText: isId
                                      ? 'Total Tagihan ($displayCurrency)'
                                      : 'Bill Subtotal ($displayCurrency)',
                                  labelStyle: const TextStyle(
                                    color: AstralithColors.mutedDarkText,
                                  ),
                                  filled: true,
                                  fillColor: const Color(0xFF121219),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14),
                                    borderSide: BorderSide.none,
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: 12),

                            // Tax & Service Quick Chips
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        isId ? 'Pajak (PPN/PB1)' : 'Tax',
                                        style: const TextStyle(
                                          color: AstralithColors.mutedDarkText,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 6,
                                        children: [0.0, 10.0, 11.0].map((v) {
                                          final sel = _taxPct == v;
                                          return GestureDetector(
                                            onTap: () {
                                              AstralithHaptics.light();
                                              setState(() => _taxPct = v);
                                            },
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 9,
                                                vertical: 5,
                                              ),
                                              decoration: BoxDecoration(
                                                color: sel
                                                    ? AstralithColors
                                                        .solarYellow
                                                    : Colors.white
                                                        .withOpacity(0.07),
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                              ),
                                              child: Text(
                                                '${v.toStringAsFixed(0)}%',
                                                style: TextStyle(
                                                  color: sel
                                                      ? AstralithColors
                                                          .obsidianBg
                                                      : AstralithColors
                                                          .pureWhite,
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                            ),
                                          );
                                        }).toList(),
                                      ),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Service',
                                        style: TextStyle(
                                          color: AstralithColors.mutedDarkText,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 6,
                                        children: [0.0, 5.0, 10.0].map((v) {
                                          final sel = _servicePct == v;
                                          return GestureDetector(
                                            onTap: () {
                                              AstralithHaptics.light();
                                              setState(() => _servicePct = v);
                                            },
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 9,
                                                vertical: 5,
                                              ),
                                              decoration: BoxDecoration(
                                                color: sel
                                                    ? AstralithColors.skyCyan
                                                    : Colors.white
                                                        .withOpacity(0.07),
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                              ),
                                              child: Text(
                                                '${v.toStringAsFixed(0)}%',
                                                style: TextStyle(
                                                  color: sel
                                                      ? AstralithColors
                                                          .obsidianBg
                                                      : AstralithColors
                                                          .pureWhite,
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                            ),
                                          );
                                        }).toList(),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),

                            // Optional Destination Wallet Picker for Share Summary
                            if (state.cards.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              Text(
                                isId
                                    ? 'Tujuan Transfer Teman (di pesan WA)'
                                    : 'Transfer To (included in share text)',
                                style: const TextStyle(
                                  color: AstralithColors.mutedDarkText,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 6),
                              SizedBox(
                                height: 32,
                                child: ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: state.cards.length,
                                  separatorBuilder: (_, __) =>
                                      const SizedBox(width: 6),
                                  itemBuilder: (_, idx) {
                                    final c = state.cards[idx];
                                    final sel = _selectedWalletLabel == c.label;
                                    return GestureDetector(
                                      onTap: () {
                                        AstralithHaptics.light();
                                        setState(
                                          () => _selectedWalletLabel = c.label,
                                        );
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: sel
                                              ? AstralithColors.pureWhite
                                              : Colors.white.withOpacity(0.07),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        child: Text(
                                          c.label,
                                          style: TextStyle(
                                            color: sel
                                                ? AstralithColors.obsidianBg
                                                : AstralithColors.pureWhite,
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),

                      // Participants Header + Quick Add
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              isId
                                  ? 'PESERTA (${_participants.length} ORANG)'
                                  : 'PARTICIPANTS (${_participants.length})',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AstralithColors.mutedDarkText,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.9,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: Text(
                                'Total: ${fmt(_grandTotal)}',
                                style: AstralithTheme.numericStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  color: AstralithColors.solarYellow,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      // Add person row
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _newPersonCtrl,
                              onSubmitted: (_) => _addParticipant(),
                              style: const TextStyle(
                                color: AstralithColors.pureWhite,
                                fontSize: 13.5,
                              ),
                              decoration: InputDecoration(
                                hintText: isId
                                    ? 'Tambah nama teman...'
                                    : 'Add friend name...',
                                hintStyle: TextStyle(
                                  color: Colors.white.withOpacity(0.32),
                                ),
                                filled: true,
                                fillColor: const Color(0xFF1A1A22),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 11,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          GestureDetector(
                            onTap: () => _addParticipant(),
                            child: Container(
                              height: 44,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 14),
                              decoration: BoxDecoration(
                                color: AstralithColors.solarYellow,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              alignment: Alignment.center,
                              child: const AstralithIcon(
                                AwesomeIcon.addCircle,
                                size: 20,
                                color: AstralithColors.obsidianBg,
                              ),
                            ),
                          ),
                        ],
                      ),

                      if (state.recipients.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 30,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: state.recipients.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(width: 6),
                            itemBuilder: (_, idx) {
                              final r = state.recipients[idx];
                              return GestureDetector(
                                onTap: () => _addParticipant(r.name),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.06),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Text(
                                    '+ ${r.name}',
                                    style: const TextStyle(
                                      color: AstralithColors.mutedDarkText,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],

                      const SizedBox(height: 12),

                      // Participant Rows
                      ...List.generate(_participants.length, (i) {
                        final p = _participants[i];
                        final share = _shareFor(p);
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1A1A22),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: p.isMe
                                  ? AstralithColors.solarYellow.withOpacity(0.32)
                                  : Colors.white.withOpacity(0.07),
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: (p.isMe
                                          ? AstralithColors.solarYellow
                                          : AstralithColors.skyCyan)
                                      .withOpacity(0.16),
                                  shape: BoxShape.circle,
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  p.name.isNotEmpty
                                      ? p.name[0].toUpperCase()
                                      : '?',
                                  style: TextStyle(
                                    color: p.isMe
                                        ? AstralithColors.solarYellow
                                        : AstralithColors.skyCyan,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      p.name,
                                      style: const TextStyle(
                                        color: AstralithColors.pureWhite,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    if (_modeIdx == 1) ...[
                                      const SizedBox(height: 5),
                                      SizedBox(
                                        height: 34,
                                        child: TextField(
                                          controller: p.amountCtrl,
                                          keyboardType: TextInputType.number,
                                          inputFormatters: [
                                            ThousandsSeparatorInputFormatter(),
                                          ],
                                          onChanged: (_) => setState(() {}),
                                          style: AstralithTheme.numericStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: AstralithColors.pureWhite,
                                          ),
                                          decoration: InputDecoration(
                                            hintText: isId
                                                ? 'Subtotal orang ini'
                                                : 'Person subtotal',
                                            hintStyle: TextStyle(
                                              color: Colors.white
                                                  .withOpacity(0.30),
                                              fontSize: 11.5,
                                            ),
                                            filled: true,
                                            fillColor: const Color(0xFF121219),
                                            contentPadding:
                                                const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 6,
                                            ),
                                            border: OutlineInputBorder(
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                              borderSide: BorderSide.none,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 112),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerRight,
                                  child: Text(
                                    fmt(share),
                                    style: AstralithTheme.numericStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w800,
                                      color: AstralithColors.pureWhite,
                                    ),
                                  ),
                                ),
                              ),
                              if (!p.isMe && _participants.length > 2) ...[
                                const SizedBox(width: 4),
                                GestureDetector(
                                  onTap: () {
                                    AstralithHaptics.light();
                                    setState(() {
                                      _participants.removeAt(i).dispose();
                                    });
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.all(5),
                                    child: AstralithIcon(
                                      AwesomeIcon.closeCircle,
                                      size: 16,
                                      color: Colors.white.withOpacity(0.38),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        );
                      }),

                      const SizedBox(height: 16),

                      // Action Buttons: Share WhatsApp + Save to Receivables
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: _grandTotal > 0
                                  ? () {
                                      AstralithHaptics.light();
                                      Share.share(
                                        _buildShareText(
                                          displayCurrency: displayCurrency,
                                          languageCode: state.user.languageCode,
                                        ),
                                      );
                                    }
                                  : null,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AstralithColors.solarYellow,
                                foregroundColor: AstralithColors.obsidianBg,
                                disabledBackgroundColor:
                                    Colors.white.withOpacity(0.10),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                              icon: const AstralithIcon(
                                AwesomeIcon.send,
                                size: 17,
                                color: AstralithColors.obsidianBg,
                              ),
                              label: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  isId ? 'Bagikan WA' : 'Share Bill',
                                  maxLines: 1,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: _grandTotal > 0 && !_savingDebts
                                  ? () => _saveToReceivables(isId: isId)
                                  : null,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF252634),
                                foregroundColor: AstralithColors.pureWhite,
                                disabledBackgroundColor:
                                    Colors.white.withOpacity(0.08),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                  side: BorderSide(
                                    color: AstralithColors.skyCyan
                                        .withOpacity(0.42),
                                  ),
                                ),
                              ),
                              icon: _savingDebts
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: AstralithColors.skyCyan,
                                      ),
                                    )
                                  : const AstralithIcon(
                                      AwesomeIcon.people,
                                      size: 17,
                                      color: AstralithColors.skyCyan,
                                    ),
                              label: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  isId ? 'Catat Piutang' : 'Save Owed',
                                  maxLines: 1,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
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
              ],
            ),
          ),
        ],
      ),
    );
  }
}
