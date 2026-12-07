import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/theme/astralith_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/haptics.dart';
import '../../core/utils/wallet_brand_registry.dart';
import '../../core/widgets/astralith_icon.dart';
import '../../core/widgets/wallet_brand_badge.dart';
import '../../data/models/transaction_record.dart';
import '../../data/models/wallet_card.dart';
import '../../services/astra_ai_engine.dart';
import '../../services/smart_quick_log_parser.dart';
import '../../state/astralith_providers.dart';

class AstraChatMessage {
  const AstraChatMessage({
    required this.id,
    required this.isUser,
    required this.text,
    required this.timestamp,
    this.pendingLog,
    this.logSaved = false,
    this.overrideCardId,
    this.overrideType,
    this.followUpPrompts = const [],
  });

  final String id;
  final bool isUser;
  final String text;
  final DateTime timestamp;
  final ParsedQuickLog? pendingLog;
  final bool logSaved;
  final String? overrideCardId;
  final TransactionType? overrideType;
  final List<String> followUpPrompts;

  AstraChatMessage copyWith({
    bool? logSaved,
    String? overrideCardId,
    TransactionType? overrideType,
  }) {
    return AstraChatMessage(
      id: id,
      isUser: isUser,
      text: text,
      timestamp: timestamp,
      pendingLog: pendingLog,
      logSaved: logSaved ?? this.logSaved,
      overrideCardId: overrideCardId ?? this.overrideCardId,
      overrideType: overrideType ?? this.overrideType,
      followUpPrompts: followUpPrompts,
    );
  }
}

class AstraChatSession {
  const AstraChatSession({
    required this.id,
    required this.title,
    required this.updatedAt,
    required this.messages,
  });

  final String id;
  final String title;
  final DateTime updatedAt;
  final List<AstraChatMessage> messages;
}

class AstraAiChatState {
  const AstraAiChatState({
    this.messages = const [],
    this.history = const [],
  });

  final List<AstraChatMessage> messages;
  final List<AstraChatSession> history;

  AstraAiChatState copyWith({
    List<AstraChatMessage>? messages,
    List<AstraChatSession>? history,
  }) {
    return AstraAiChatState(
      messages: messages ?? this.messages,
      history: history ?? this.history,
    );
  }
}

final astraAiChatProvider =
    NotifierProvider<AstraAiChatNotifier, AstraAiChatState>(
  AstraAiChatNotifier.new,
);

class AstraAiChatNotifier extends Notifier<AstraAiChatState> {
  @override
  AstraAiChatState build() => const AstraAiChatState();

  void addMessage(AstraChatMessage msg) {
    state = state.copyWith(messages: [...state.messages, msg]);
  }

  void updateMessage(
    String id,
    AstraChatMessage Function(AstraChatMessage old) updater,
  ) {
    state = state.copyWith(
      messages: [
        for (final m in state.messages)
          if (m.id == id) updater(m) else m,
      ],
    );
  }

  void startNewChat() {
    if (state.messages.isEmpty) return;
    final firstUser = state.messages.where((m) => m.isUser).firstOrNull;
    final title = firstUser?.text.trim() ?? 'Chat Astra AI';
    final session = AstraChatSession(
      id: 'sess_${DateTime.now().millisecondsSinceEpoch}',
      title: title.length > 42 ? '${title.substring(0, 42)}…' : title,
      updatedAt: DateTime.now(),
      messages: state.messages,
    );
    state = AstraAiChatState(
      messages: const [],
      history: [session, ...state.history.take(14)],
    );
  }

  void restoreSession(AstraChatSession session) {
    final nextHistory = state.history.where((s) => s.id != session.id).toList();
    if (state.messages.isNotEmpty) {
      final firstUser = state.messages.where((m) => m.isUser).firstOrNull;
      final title = firstUser?.text.trim() ?? 'Chat Astra AI';
      nextHistory.insert(
        0,
        AstraChatSession(
          id: 'sess_${DateTime.now().millisecondsSinceEpoch}',
          title: title.length > 42 ? '${title.substring(0, 42)}…' : title,
          updatedAt: DateTime.now(),
          messages: state.messages,
        ),
      );
    }
    state = AstraAiChatState(
      messages: session.messages,
      history: nextHistory.take(15).toList(),
    );
  }
}

/// Minimalist Pure-White Editorial Astra AI Chat Interface
/// Inspired by clean luxury AI assistant UX: glowing iridescent orb welcome,
/// crisp rounded suggestion pills, light-gray user bubbles, 4-dot Processing indicator,
/// and floating pill composer bar.
class AstraAiScreen extends ConsumerStatefulWidget {
  const AstraAiScreen({super.key});

  @override
  ConsumerState<AstraAiScreen> createState() => _AstraAiScreenState();
}

class _AstraAiScreenState extends ConsumerState<AstraAiScreen>
    with SingleTickerProviderStateMixin {
  final _inputCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final _focusNode = FocusNode();
  late final AnimationController _orbAnim;
  bool _isThinking = false;
  final Set<String> _savingMessageIds = {};

  static const Color _bgWhite = Color(0xFFFFFFFF);
  static const Color _surfaceGray = Color(0xFFF3F4F6);
  static const Color _borderSubtle = Color(0xFFE8EAEF);
  static const Color _inkPrimary = Color(0xFF141416);
  static const Color _inkMuted = Color(0xFF8E8E93);

  @override
  void initState() {
    super.initState();
    _orbAnim = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _orbAnim.dispose();
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollCtrl.hasClients) return;
      _scrollCtrl.animateTo(
        _scrollCtrl.position.maxScrollExtent + 140,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    });
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _inputCtrl.text).trim();
    if (text.isEmpty || _isThinking) return;

    final appState = ref.read(astralithProvider).valueOrNull;
    if (appState == null) return;

    AstralithHaptics.light();
    if (preset == null) {
      _inputCtrl.clear();
    }

    final chatNotifier = ref.read(astraAiChatProvider.notifier);
    chatNotifier.addMessage(
      AstraChatMessage(
        id: 'u_${DateTime.now().microsecondsSinceEpoch}',
        isUser: true,
        text: text,
        timestamp: DateTime.now(),
      ),
    );
    setState(() => _isThinking = true);
    _scrollToBottom();

    await Future<void>.delayed(const Duration(milliseconds: 360));
    if (!mounted) return;

    final holdings = ref.read(portfolioProvider);
    final marketSnap = ref.read(marketTickerProvider).snapshot;
    final privacy = ref.read(privacyModeProvider);

    final reply = AstraAiEngine.respond(
      userMessage: text,
      state: appState,
      holdings: holdings,
      marketSnapshot: marketSnap,
      privacyMode: privacy,
    );

    chatNotifier.addMessage(
      AstraChatMessage(
        id: 'ai_${DateTime.now().microsecondsSinceEpoch}',
        isUser: false,
        text: reply.text,
        timestamp: DateTime.now(),
        pendingLog: reply.pendingLog,
        followUpPrompts: reply.followUpPrompts,
      ),
    );

    if (!mounted) return;
    setState(() => _isThinking = false);
    _scrollToBottom();
  }

  Future<void> _confirmPendingLog(
    AstraChatMessage msg,
    AstralithState appState,
  ) async {
    final log = msg.pendingLog;
    if (log == null || msg.logSaved || _savingMessageIds.contains(msg.id)) {
      return;
    }

    final effectiveCard = msg.overrideCardId != null
        ? (appState.cardsById[msg.overrideCardId!] ?? log.matchedCard)
        : log.matchedCard;
    if (effectiveCard == null) {
      AstralithHaptics.error();
      return;
    }

    setState(() => _savingMessageIds.add(msg.id));
    AstralithHaptics.medium();

    final effectiveType = msg.overrideType ?? log.type;
    await ref.read(astralithProvider.notifier).commitTransaction(
          sourceCardId: effectiveCard.id,
          amountInDisplayCurrency: log.amount,
          type: effectiveType,
          merchantName: log.merchantName,
          category: log.category,
          note: 'Astra AI: ${log.rawText.trim()}',
        );

    if (!mounted) return;
    ref.read(astraAiChatProvider.notifier).updateMessage(
          msg.id,
          (old) => old.copyWith(logSaved: true),
        );
    setState(() => _savingMessageIds.remove(msg.id));
    AstralithHaptics.success();

    final isId = appState.user.languageCode == 'id';
    ref.read(astraAiChatProvider.notifier).addMessage(
          AstraChatMessage(
            id: 'ai_saved_${DateTime.now().microsecondsSinceEpoch}',
            isUser: false,
            text: isId
                ? 'Berhasil! **${log.merchantName}** (${CurrencyFormatter.formatInline(log.amount, currency: appState.displayCurrency, languageCode: appState.user.languageCode)}) sudah dicatat ke **${effectiveCard.label}**.'
                : 'Done! **${log.merchantName}** (${CurrencyFormatter.formatInline(log.amount, currency: appState.displayCurrency, languageCode: appState.user.languageCode)}) has been saved to **${effectiveCard.label}**.',
            timestamp: DateTime.now(),
            followUpPrompts: isId
                ? const ['Ringkasan bulan ini', 'Cek rank & streak saya']
                : const ['Monthly summary', 'My cosmic rank & streak'],
          ),
        );
    _scrollToBottom();
  }

  void _openQuickPromptsSheet({required bool isId}) {
    AstralithHaptics.light();
    final prompts = isId
        ? const [
            (
              icon: AwesomeIcon.send,
              color: Color(0xFF3B82F6),
              label: 'Catat: Kopi 28rb pakai GoPay',
              query: 'Kopi 28rb pakai GoPay',
            ),
            (
              icon: AwesomeIcon.insights,
              color: Color(0xFFD97706),
              label: 'Ringkasan keuangan bulan ini',
              query: 'Ringkasan bulan ini',
            ),
            (
              icon: AwesomeIcon.wallet,
              color: Color(0xFF10B981),
              label: 'Cek saldo semua dompet & Net Worth',
              query: 'Cek saldo semua dompet',
            ),
            (
              icon: AwesomeIcon.money,
              color: Color(0xFFEAB308),
              label: 'Harga Emas & BTC real-time',
              query: 'Harga emas & BTC sekarang',
            ),
            (
              icon: AwesomeIcon.calculator,
              color: Color(0xFF8B5CF6),
              label: 'Simulasi: Bisa beli barang 500rb?',
              query: 'Bisa beli barang 500rb gak?',
            ),
            (
              icon: AwesomeIcon.sparkle,
              color: Color(0xFF06B6D4),
              label: 'Cek Cosmic Rank & Streak saya',
              query: 'Cek rank & streak saya',
            ),
          ]
        : const [
            (
              icon: AwesomeIcon.send,
              color: Color(0xFF3B82F6),
              label: 'Log: Coffee 12 via GoPay',
              query: 'Coffee 12 via GoPay',
            ),
            (
              icon: AwesomeIcon.insights,
              color: Color(0xFFD97706),
              label: 'Monthly financial summary',
              query: 'Monthly summary',
            ),
            (
              icon: AwesomeIcon.wallet,
              color: Color(0xFF10B981),
              label: 'Check all wallet balances & Net Worth',
              query: 'Check all wallet balances',
            ),
            (
              icon: AwesomeIcon.money,
              color: Color(0xFFEAB308),
              label: 'Live Gold & BTC prices',
              query: 'Gold & BTC prices',
            ),
            (
              icon: AwesomeIcon.calculator,
              color: Color(0xFF8B5CF6),
              label: 'Check: Can I afford 500?',
              query: 'Can I afford 500?',
            ),
            (
              icon: AwesomeIcon.sparkle,
              color: Color(0xFF06B6D4),
              label: 'Check my Cosmic Rank & Streak',
              query: 'My cosmic rank & streak',
            ),
          ];

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      useSafeArea: true,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: _bgWhite,
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFDCDFE5),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                isId ? 'Perintah Cepat Astra AI' : 'Quick Astra AI Prompts',
                style: const TextStyle(
                  color: _inkPrimary,
                  fontSize: 16.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              ...prompts.map(
                (p) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _SuggestionPillCard(
                    icon: p.icon,
                    iconColor: p.color,
                    label: p.label,
                    onTap: () {
                      Navigator.of(ctx).pop();
                      _send(p.query);
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openHistorySheet({required bool isId}) {
    AstralithHaptics.light();
    final history = ref.read(astraAiChatProvider).history;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      useSafeArea: true,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: _bgWhite,
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFDCDFE5),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                isId ? 'Riwayat Percakapan' : 'Chat History',
                style: const TextStyle(
                  color: _inkPrimary,
                  fontSize: 16.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              if (history.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 22),
                  child: Text(
                    isId
                        ? 'Belum ada riwayat chat sebelumnya. Tekan + untuk memulai percakapan baru.'
                        : 'No previous sessions yet. Tap + to start a new chat.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: _inkMuted, fontSize: 13.5),
                  ),
                )
              else
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(context).height * 0.45,
                  ),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: history.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, idx) {
                      final sess = history[idx];
                      return Material(
                        color: _surfaceGray,
                        borderRadius: BorderRadius.circular(16),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () {
                            Navigator.of(ctx).pop();
                            ref
                                .read(astraAiChatProvider.notifier)
                                .restoreSession(sess);
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        sess.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: _inkPrimary,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${sess.messages.length} ${isId ? 'pesan' : 'messages'} · ${DateFormat('HH:mm').format(sess.updatedAt)}',
                                        style: const TextStyle(
                                          color: _inkMuted,
                                          fontSize: 11.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const AstralithIcon(
                                  AwesomeIcon.arrowRight,
                                  size: 16,
                                  color: _inkMuted,
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = ref.watch(astralithProvider).valueOrNull;
    final chatState = ref.watch(astraAiChatProvider);
    final messages = chatState.messages;

    if (appState == null) {
      return const Scaffold(
        backgroundColor: _bgWhite,
        body: Center(
          child: CircularProgressIndicator(color: _inkPrimary),
        ),
      );
    }

    final isId = appState.user.languageCode == 'id';
    final firstName = appState.user.name.trim().split(' ').first;
    final hasText = _inputCtrl.text.trim().isNotEmpty;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: _bgWhite,
        resizeToAvoidBottomInset: true,
        body: SafeArea(
          child: Column(
            children: [
              // 1. Minimalist Top Bar: [X]   Astra AI   [+] [History]
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                child: Row(
                  children: [
                    _TopCircleIconButton(
                      onTap: () {
                        AstralithHaptics.light();
                        Navigator.of(context).pop();
                      },
                      child: const CustomPaint(
                        size: Size(14, 14),
                        painter: _MinimalCrossPainter(color: _inkPrimary),
                      ),
                    ),
                    const Expanded(
                      child: Text(
                        'Astra AI',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: _inkPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ),
                    _TopCircleIconButton(
                      onTap: () {
                        AstralithHaptics.light();
                        ref.read(astraAiChatProvider.notifier).startNewChat();
                      },
                      child: const CustomPaint(
                        size: Size(14, 14),
                        painter: _MinimalPlusPainter(color: _inkPrimary),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _TopCircleIconButton(
                      onTap: () => _openHistorySheet(isId: isId),
                      child: const AstralithIcon(
                        AwesomeIcon.repeat,
                        size: 16,
                        color: _inkPrimary,
                      ),
                    ),
                  ],
                ),
              ),

              // 2. Main Body: Either Centered Orb Welcome State OR Active Chat Feed
              Expanded(
                child: messages.isEmpty && !_isThinking
                    ? LayoutBuilder(
                        builder: (context, constraints) {
                          return SingleChildScrollView(
                            physics: const BouncingScrollPhysics(),
                            padding: const EdgeInsets.symmetric(horizontal: 18),
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                minHeight: constraints.maxHeight,
                              ),
                              child: Column(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const SizedBox(height: 16),
                                  // Centered Iridescent Orb + Editorial Greeting
                                  Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      AnimatedBuilder(
                                        animation: _orbAnim,
                                        builder: (_, __) => _IridescentOrb(
                                          phase: _orbAnim.value,
                                          size: 82,
                                        ),
                                      ),
                                      const SizedBox(height: 22),
                                      Text(
                                        isId
                                            ? 'Ada yang bisa saya\nbantu, $firstName?'
                                            : 'What can I help\nyou with, $firstName?',
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          color: _inkPrimary,
                                          fontSize: 22,
                                          fontWeight: FontWeight.w700,
                                          height: 1.28,
                                          letterSpacing: -0.4,
                                        ),
                                      ),
                                    ],
                                  ),

                                  // 3 Clean Full-Width Suggestion Pills above Composer
                                  Padding(
                                    padding: const EdgeInsets.only(
                                      top: 28,
                                      bottom: 10,
                                    ),
                                    child: Column(
                                      children: [
                                        _SuggestionPillCard(
                                          icon: AwesomeIcon.send,
                                          iconColor: const Color(0xFF3B82F6),
                                          label: isId
                                              ? 'Catat transaksi cepat'
                                              : 'Log a quick expense',
                                          onTap: () => _send(
                                            isId
                                                ? 'Kopi 28rb pakai GoPay'
                                                : 'Coffee 12 via GoPay',
                                          ),
                                        ),
                                        const SizedBox(height: 10),
                                        _SuggestionPillCard(
                                          icon: AwesomeIcon.insights,
                                          iconColor: const Color(0xFFC26A46),
                                          label: isId
                                              ? 'Ringkasan keuangan bulan ini'
                                              : 'Monthly financial summary',
                                          onTap: () => _send(
                                            isId
                                                ? 'Ringkasan bulan ini'
                                                : 'Monthly summary',
                                          ),
                                        ),
                                        const SizedBox(height: 10),
                                        _SuggestionPillCard(
                                          icon: AwesomeIcon.wallet,
                                          iconColor: const Color(0xFF16A34A),
                                          label: isId
                                              ? 'Cek saldo & harga emas live'
                                              : 'Check balances & gold price',
                                          onTap: () => _send(
                                            isId
                                                ? 'Cek saldo semua dompet'
                                                : 'Check all wallet balances',
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      )
                    : ListView.builder(
                        controller: _scrollCtrl,
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
                        itemCount: messages.length + (_isThinking ? 1 : 0),
                        itemBuilder: (context, idx) {
                          if (_isThinking && idx == messages.length) {
                            return _MinimalProcessingRow(isId: isId);
                          }
                          final msg = messages[idx];
                          final isLast = idx == messages.length - 1;
                          return _MinimalChatMessageRow(
                            message: msg,
                            appState: appState,
                            isLastMessage: isLast,
                            isSaving: _savingMessageIds.contains(msg.id),
                            onTapPrompt: (p) => _send(p),
                            onToggleLogType: () {
                              final log = msg.pendingLog;
                              if (log == null || msg.logSaved) return;
                              AstralithHaptics.light();
                              final cur = msg.overrideType ?? log.type;
                              ref
                                  .read(astraAiChatProvider.notifier)
                                  .updateMessage(
                                    msg.id,
                                    (old) => old.copyWith(
                                      overrideType:
                                          cur == TransactionType.income
                                              ? TransactionType.expense
                                              : TransactionType.income,
                                    ),
                                  );
                            },
                            onCycleWallet: () {
                              final log = msg.pendingLog;
                              if (log == null ||
                                  msg.logSaved ||
                                  appState.cards.length <= 1) {
                                return;
                              }
                              AstralithHaptics.light();
                              final curId =
                                  msg.overrideCardId ?? log.matchedCard?.id;
                              final curIdx = appState.cards
                                  .indexWhere((c) => c.id == curId);
                              final nextCard = appState
                                  .cards[(curIdx + 1) % appState.cards.length];
                              ref
                                  .read(astraAiChatProvider.notifier)
                                  .updateMessage(
                                    msg.id,
                                    (old) => old.copyWith(
                                      overrideCardId: nextCard.id,
                                    ),
                                  );
                            },
                            onConfirmLog: () =>
                                _confirmPendingLog(msg, appState),
                          );
                        },
                      ),
              ),

              // 3. Floating Pure-White Pill Composer Bar (matches reference screenshot!)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                child: Container(
                  decoration: BoxDecoration(
                    color: _bgWhite,
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: _borderSubtle, width: 1.1),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x0E000000),
                        blurRadius: 18,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 5,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // Left "+" Quick Prompts trigger
                      Material(
                        color: Colors.transparent,
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => _openQuickPromptsSheet(isId: isId),
                          child: const SizedBox(
                            width: 36,
                            height: 36,
                            child: Center(
                              child: CustomPaint(
                                size: Size(14, 14),
                                painter: _MinimalPlusPainter(
                                  color: Color(0xFF52525B),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: TextField(
                          controller: _inputCtrl,
                          focusNode: _focusNode,
                          minLines: 1,
                          maxLines: 3,
                          textInputAction: TextInputAction.send,
                          onChanged: (_) => setState(() {}),
                          onSubmitted: (_) => _send(),
                          style: const TextStyle(
                            color: _inkPrimary,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w500,
                          ),
                          decoration: InputDecoration(
                            hintText: isId
                                ? 'Ada yang bisa saya bantu?'
                                : 'What can I help you with?',
                            hintStyle: const TextStyle(
                              color: _inkMuted,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w400,
                            ),
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 9,
                            ),
                            border: InputBorder.none,
                          ),
                        ),
                      ),
                      if (hasText)
                        Material(
                          color: _inkPrimary,
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: _isThinking ? null : () => _send(),
                            child: const SizedBox(
                              width: 36,
                              height: 36,
                              child: Center(
                                child: AstralithIcon(
                                  AwesomeIcon.send,
                                  size: 16,
                                  color: _bgWhite,
                                ),
                              ),
                            ),
                          ),
                        )
                      else
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Material(
                              color: Colors.transparent,
                              shape: const CircleBorder(),
                              child: InkWell(
                                customBorder: const CircleBorder(),
                                onTap: () {
                                  AstralithHaptics.light();
                                  _focusNode.requestFocus();
                                },
                                child: const SizedBox(
                                  width: 34,
                                  height: 34,
                                  child: Center(
                                    child: AstralithIcon(
                                      AwesomeIcon.sparkle,
                                      size: 16,
                                      color: Color(0xFF52525B),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Material(
                              color: _surfaceGray,
                              shape: const CircleBorder(),
                              child: InkWell(
                                customBorder: const CircleBorder(),
                                onTap: () => _openQuickPromptsSheet(isId: isId),
                                child: const SizedBox(
                                  width: 34,
                                  height: 34,
                                  child: Center(
                                    child: CustomPaint(
                                      size: Size(14, 14),
                                      painter: _SoundwaveBarsPainter(
                                        color: _inkPrimary,
                                      ),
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
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopCircleIconButton extends StatelessWidget {
  const _TopCircleIconButton({
    required this.onTap,
    required this.child,
  });

  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFF3F4F6),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 38,
          height: 38,
          child: Center(child: child),
        ),
      ),
    );
  }
}

class _IridescentOrb extends StatelessWidget {
  const _IridescentOrb({
    required this.phase,
    required this.size,
  });

  final double phase;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scale = 1.0 + (math.sin(phase * math.pi) * 0.035);
    return Transform.scale(
      scale: scale,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF38BDF8).withOpacity(0.24),
              blurRadius: 24,
              spreadRadius: 2,
            ),
            BoxShadow(
              color: const Color(0xFFA78BFA).withOpacity(0.18),
              blurRadius: 30,
              offset: const Offset(-6, -4),
            ),
          ],
          gradient: const RadialGradient(
            center: Alignment(0.28, -0.35),
            radius: 0.92,
            colors: [
              Color(0xFFFAD06C), // warm gold top-right
              Color(0xFFE0877B), // soft coral mid
              Color(0xFF8B72D6), // cosmic violet left
              Color(0xFF0E94B4), // ocean cyan-teal bottom
            ],
            stops: [0.0, 0.34, 0.68, 1.0],
          ),
        ),
        child: Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.white.withOpacity(0.26),
                Colors.transparent,
                const Color(0xFF0A6C8B).withOpacity(0.22),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SuggestionPillCard extends StatelessWidget {
  const _SuggestionPillCard({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.onTap,
  });

  final AwesomeIcon icon;
  final Color iconColor;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFFFFFFF),
      borderRadius: BorderRadius.circular(25),
      child: InkWell(
        borderRadius: BorderRadius.circular(25),
        onTap: onTap,
        child: Container(
          height: 50,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(25),
            border: Border.all(color: const Color(0xFFE9EBEF), width: 1),
          ),
          child: Row(
            children: [
              AstralithIcon(icon, size: 18, color: iconColor),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF1F2329),
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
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

class _MinimalProcessingRow extends StatelessWidget {
  const _MinimalProcessingRow({required this.isId});

  final bool isId;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CustomPaint(
            size: Size(12, 12),
            painter: _FourDotsPainter(color: Color(0xFF6B7280)),
          ),
          const SizedBox(width: 9),
          Text(
            isId ? 'Memproses ...' : 'Processing ...',
            style: const TextStyle(
              color: Color(0xFF8E8E93),
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _MinimalChatMessageRow extends StatelessWidget {
  const _MinimalChatMessageRow({
    required this.message,
    required this.appState,
    required this.isLastMessage,
    required this.isSaving,
    required this.onTapPrompt,
    required this.onToggleLogType,
    required this.onCycleWallet,
    required this.onConfirmLog,
  });

  final AstraChatMessage message;
  final AstralithState appState;
  final bool isLastMessage;
  final bool isSaving;
  final ValueChanged<String> onTapPrompt;
  final VoidCallback onToggleLogType;
  final VoidCallback onCycleWallet;
  final VoidCallback onConfirmLog;

  @override
  Widget build(BuildContext context) {
    final isUser = message.isUser;
    final maxBubbleW = MediaQuery.sizeOf(context).width * 0.84;

    if (isUser) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Align(
          alignment: Alignment.centerRight,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxBubbleW),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
              decoration: BoxDecoration(
                color: const Color(0xFFF3F4F6),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                message.text,
                style: const TextStyle(
                  color: Color(0xFF18181B),
                  fontSize: 14,
                  height: 1.4,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
      );
    }

    // Editorial clean AI response directly on white canvas
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 24,
                height: 24,
                margin: const EdgeInsets.only(top: 1, right: 10),
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.black,
                ),
                child: ClipOval(
                  child: Transform.scale(
                    scale: 2.08,
                    child: Image.asset(
                      'assets/images/astra_ai_icon.jpg',
                      fit: BoxFit.cover,
                      filterQuality: FilterQuality.high,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _RichLightChatText(text: message.text),
                    if (message.pendingLog != null) ...[
                      const SizedBox(height: 12),
                      _InlineLightQuickLogCard(
                        message: message,
                        appState: appState,
                        isSaving: isSaving,
                        onToggleType: onToggleLogType,
                        onCycleWallet: onCycleWallet,
                        onConfirm: onConfirmLog,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (isLastMessage && message.followUpPrompts.isNotEmpty) ...[
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.only(left: 34),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: message.followUpPrompts.map((prompt) {
                  return Material(
                    color: const Color(0xFFFFFFFF),
                    borderRadius: BorderRadius.circular(20),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () => onTapPrompt(prompt),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: const Color(0xFFE5E7EB)),
                        ),
                        child: Text(
                          prompt,
                          style: const TextStyle(
                            color: Color(0xFF27272A),
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _InlineLightQuickLogCard extends StatelessWidget {
  const _InlineLightQuickLogCard({
    required this.message,
    required this.appState,
    required this.isSaving,
    required this.onToggleType,
    required this.onCycleWallet,
    required this.onConfirm,
  });

  final AstraChatMessage message;
  final AstralithState appState;
  final bool isSaving;
  final VoidCallback onToggleType;
  final VoidCallback onCycleWallet;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    final log = message.pendingLog!;
    final isId = appState.user.languageCode == 'id';
    final effectiveType = message.overrideType ?? log.type;
    final isIncome = effectiveType == TransactionType.income;
    final WalletCard? effectiveCard = message.overrideCardId != null
        ? (appState.cardsById[message.overrideCardId!] ?? log.matchedCard)
        : log.matchedCard;
    final brand = effectiveCard != null
        ? WalletBrandRegistry.match(effectiveCard.label)
        : null;

    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F9FB),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: message.logSaved
              ? const Color(0xFFBBF7D0)
              : const Color(0xFFE5E7EB),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              GestureDetector(
                onTap: message.logSaved ? null : onToggleType,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3.5,
                  ),
                  decoration: BoxDecoration(
                    color: (isIncome
                            ? const Color(0xFF16A34A)
                            : const Color(0xFFEF4444))
                        .withOpacity(0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    isIncome
                        ? (isId ? 'PEMASUKAN ⇄' : 'INCOME ⇄')
                        : (isId ? 'PENGELUARAN ⇄' : 'EXPENSE ⇄'),
                    style: TextStyle(
                      color: isIncome
                          ? const Color(0xFF15803D)
                          : const Color(0xFFDC2626),
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  appState.strings.categoryLabel(log.category),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF6B7280),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 115),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    CurrencyFormatter.formatTransactionRow(
                      log.amount,
                      currency: appState.displayCurrency,
                      isIncome: isIncome,
                      languageCode: appState.user.languageCode,
                    ),
                    style: AstralithTheme.numericStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: isIncome
                          ? const Color(0xFF15803D)
                          : const Color(0xFF141416),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Row(
            children: [
              Expanded(
                child: Text(
                  log.merchantName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF141416),
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (effectiveCard != null) ...[
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 125),
                  child: GestureDetector(
                    onTap: message.logSaved ? null : onCycleWallet,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFFFF),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFE5E7EB)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (brand != null) ...[
                            WalletBrandBadge(brand: brand, size: 15),
                            const SizedBox(width: 5),
                          ],
                          Flexible(
                            child: Text(
                              effectiveCard.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFF18181B),
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 11),
          if (message.logSaved)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 9),
              decoration: BoxDecoration(
                color: const Color(0xFFDCFCE7),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const AstralithIcon(
                    AwesomeIcon.tickCircle,
                    size: 16,
                    color: Color(0xFF15803D),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    isId ? 'Transaksi Tersimpan' : 'Transaction Saved',
                    style: const TextStyle(
                      color: Color(0xFF15803D),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            )
          else
            ElevatedButton(
              onPressed: isSaving ? null : onConfirm,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF141416),
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 11),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: isSaving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      isId ? 'Simpan Transaksi' : 'Save Transaction',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
            ),
        ],
      ),
    );
  }
}

class _RichLightChatText extends StatelessWidget {
  const _RichLightChatText({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final spans = <TextSpan>[];
    final pattern = RegExp(r'\*\*([^*]+)\*\*|\*([^*]+)\*');
    int last = 0;
    for (final m in pattern.allMatches(text)) {
      if (m.start > last) {
        spans.add(TextSpan(text: text.substring(last, m.start)));
      }
      if (m.group(1) != null) {
        spans.add(
          TextSpan(
            text: m.group(1),
            style: const TextStyle(
              color: Color(0xFF09090B),
              fontWeight: FontWeight.w700,
            ),
          ),
        );
      } else if (m.group(2) != null) {
        spans.add(
          TextSpan(
            text: m.group(2),
            style: const TextStyle(
              color: Color(0xFF52525B),
              fontStyle: FontStyle.italic,
            ),
          ),
        );
      }
      last = m.end;
    }
    if (last < text.length) {
      spans.add(TextSpan(text: text.substring(last)));
    }

    return RichText(
      text: TextSpan(
        style: const TextStyle(
          color: Color(0xFF27272A),
          fontSize: 14.2,
          height: 1.5,
          fontWeight: FontWeight.w400,
        ),
        children: spans,
      ),
    );
  }
}

class _MinimalCrossPainter extends CustomPainter {
  const _MinimalCrossPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(2, 2),
      Offset(size.width - 2, size.height - 2),
      p,
    );
    canvas.drawLine(
      Offset(size.width - 2, 2),
      Offset(2, size.height - 2),
      p,
    );
  }

  @override
  bool shouldRepaint(covariant _MinimalCrossPainter old) => old.color != color;
}

class _MinimalPlusPainter extends CustomPainter {
  const _MinimalPlusPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round;
    final cx = size.width / 2;
    final cy = size.height / 2;
    canvas.drawLine(Offset(cx, 1.5), Offset(cx, size.height - 1.5), p);
    canvas.drawLine(Offset(1.5, cy), Offset(size.width - 1.5, cy), p);
  }

  @override
  bool shouldRepaint(covariant _MinimalPlusPainter old) => old.color != color;
}

class _FourDotsPainter extends CustomPainter {
  const _FourDotsPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = color;
    const r = 1.6;
    canvas.drawCircle(const Offset(3, 3), r, p);
    canvas.drawCircle(Offset(size.width - 3, 3), r, p);
    canvas.drawCircle(Offset(3, size.height - 3), r, p);
    canvas.drawCircle(Offset(size.width - 3, size.height - 3), r, p);
  }

  @override
  bool shouldRepaint(covariant _FourDotsPainter old) => old.color != color;
}

class _SoundwaveBarsPainter extends CustomPainter {
  const _SoundwaveBarsPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round;
    final cy = size.height / 2;
    final heights = [3.5, 6.0, 4.5, 2.8];
    final xs = [2.5, 5.5, 8.5, 11.5];
    for (int i = 0; i < 4; i++) {
      canvas.drawLine(
        Offset(xs[i], cy - heights[i]),
        Offset(xs[i], cy + heights[i]),
        p,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SoundwaveBarsPainter old) => old.color != color;
}
