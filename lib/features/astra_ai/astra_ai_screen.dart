import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/theme/astralith_colors.dart';
import '../../core/theme/astralith_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/haptics.dart';
import '../../core/utils/wallet_brand_registry.dart';
import '../../core/widgets/ambient_aurora_backdrop.dart';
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

final astraAiChatProvider =
    NotifierProvider<AstraAiChatNotifier, List<AstraChatMessage>>(
  AstraAiChatNotifier.new,
);

class AstraAiChatNotifier extends Notifier<List<AstraChatMessage>> {
  @override
  List<AstraChatMessage> build() => const [];

  void ensureWelcome({required String userName, required bool isId}) {
    if (state.isNotEmpty) return;
    final w = AstraAiEngine.welcome(userName: userName, isId: isId);
    state = [
      AstraChatMessage(
        id: 'welcome_${DateTime.now().millisecondsSinceEpoch}',
        isUser: false,
        text: w.text,
        timestamp: DateTime.now(),
        followUpPrompts: w.followUpPrompts,
      ),
    ];
  }

  void addMessage(AstraChatMessage msg) {
    state = [...state, msg];
  }

  void updateMessage(
    String id,
    AstraChatMessage Function(AstraChatMessage old) updater,
  ) {
    state = [
      for (final m in state)
        if (m.id == id) updater(m) else m,
    ];
  }

  void clear({required String userName, required bool isId}) {
    final w = AstraAiEngine.welcome(userName: userName, isId: isId);
    state = [
      AstraChatMessage(
        id: 'welcome_${DateTime.now().millisecondsSinceEpoch}',
        isUser: false,
        text: w.text,
        timestamp: DateTime.now(),
        followUpPrompts: w.followUpPrompts,
      ),
    ];
  }
}

/// Full-Screen Responsive Chat Interface with Astra AI (Astralith Personal Finance AI)
class AstraAiScreen extends ConsumerStatefulWidget {
  const AstraAiScreen({super.key});

  @override
  ConsumerState<AstraAiScreen> createState() => _AstraAiScreenState();
}

class _AstraAiScreenState extends ConsumerState<AstraAiScreen> {
  final _inputCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  bool _isThinking = false;
  final Set<String> _savingMessageIds = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final state = ref.read(astralithProvider).valueOrNull;
      if (state != null) {
        ref.read(astraAiChatProvider.notifier).ensureWelcome(
              userName: state.user.name,
              isId: state.user.languageCode == 'id',
            );
      }
    });
  }

  @override
  void dispose() {
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollCtrl.hasClients) return;
      _scrollCtrl.animateTo(
        _scrollCtrl.position.maxScrollExtent + 120,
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
    if (preset == null) _inputCtrl.clear();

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

    // Brief natural thinking pulse so replies feel conversational & responsive
    await Future<void>.delayed(const Duration(milliseconds: 240));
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
                ? '✅ **${log.merchantName}** (${CurrencyFormatter.formatInline(log.amount, currency: appState.displayCurrency, languageCode: appState.user.languageCode)}) berhasil dicatat ke **${effectiveCard.label}**! Streak harianmu juga langsung diperbarui.'
                : '✅ **${log.merchantName}** (${CurrencyFormatter.formatInline(log.amount, currency: appState.displayCurrency, languageCode: appState.user.languageCode)}) has been saved to **${effectiveCard.label}**!',
            timestamp: DateTime.now(),
            followUpPrompts: isId
                ? const ['Ringkasan bulan ini', 'Cek rank & streak saya']
                : const ['Monthly summary', 'My cosmic rank & streak'],
          ),
        );
    _scrollToBottom();
  }

  @override
  Widget build(BuildContext context) {
    final appState = ref.watch(astralithProvider).valueOrNull;
    final messages = ref.watch(astraAiChatProvider);

    if (appState == null) {
      return const Scaffold(
        backgroundColor: AstralithColors.obsidianBg,
        body: Center(
          child: CircularProgressIndicator(color: AstralithColors.solarYellow),
        ),
      );
    }

    final isId = appState.user.languageCode == 'id';

    return Scaffold(
      backgroundColor: AstralithColors.obsidianBg,
      resizeToAvoidBottomInset: true,
      body: Stack(
        children: [
          const Positioned.fill(
            child: AmbientAuroraBackdrop(
              primaryGlow: AstralithColors.astralViolet,
              secondaryGlow: AstralithColors.solarYellow,
              intensity: 0.14,
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                // 1. Top Astra AI Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
                  child: Row(
                    children: [
                      Material(
                        color: AstralithColors.glassFill,
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () {
                            AstralithHaptics.light();
                            Navigator.of(context).pop();
                          },
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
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
                      ),
                      const SizedBox(width: 10),
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              AstralithColors.solarYellow,
                              AstralithColors.astralViolet,
                            ],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: AstralithColors.astralViolet
                                  .withOpacity(0.35),
                              blurRadius: 14,
                            ),
                          ],
                        ),
                        alignment: Alignment.center,
                        child: const AstralithIcon(
                          AwesomeIcon.sparkle,
                          size: 20,
                          color: AstralithColors.obsidianBg,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Astra AI',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: AstralithColors.pureWhite,
                                fontSize: 17.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.2,
                              ),
                            ),
                            Row(
                              children: [
                                Container(
                                  width: 7,
                                  height: 7,
                                  decoration: const BoxDecoration(
                                    color: AstralithColors.vibrantGreen,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Expanded(
                                  child: Text(
                                    isId
                                        ? 'Asisten Keuangan · Privat & Instan'
                                        : 'Personal Finance AI · Private & Instant',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AstralithColors.mutedDarkText,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Tooltip(
                        message: isId ? 'Reset Chat' : 'Reset Chat',
                        child: Material(
                          color: AstralithColors.glassFill,
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () {
                              AstralithHaptics.light();
                              ref.read(astraAiChatProvider.notifier).clear(
                                    userName: appState.user.name,
                                    isId: isId,
                                  );
                            },
                            child: Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AstralithColors.glassBorder,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: const AstralithIcon(
                                AwesomeIcon.trash,
                                size: 16,
                                color: AstralithColors.mutedDarkText,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                Divider(height: 1, color: Colors.white.withOpacity(0.08)),

                // 2. Chat Messages Stream
                Expanded(
                  child: ListView.builder(
                    controller: _scrollCtrl,
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
                    itemCount: messages.length + (_isThinking ? 1 : 0),
                    itemBuilder: (context, idx) {
                      if (_isThinking && idx == messages.length) {
                        return _ThinkingBubble(isId: isId);
                      }
                      final msg = messages[idx];
                      final isLast = idx == messages.length - 1;
                      return _ChatBubbleRow(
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
                          ref.read(astraAiChatProvider.notifier).updateMessage(
                                msg.id,
                                (old) => old.copyWith(
                                  overrideType: cur == TransactionType.income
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
                          final curIdx =
                              appState.cards.indexWhere((c) => c.id == curId);
                          final nextCard = appState
                              .cards[(curIdx + 1) % appState.cards.length];
                          ref.read(astraAiChatProvider.notifier).updateMessage(
                                msg.id,
                                (old) => old.copyWith(
                                  overrideCardId: nextCard.id,
                                ),
                              );
                        },
                        onConfirmLog: () => _confirmPendingLog(msg, appState),
                      );
                    },
                  ),
                ),

                // 3. Bottom Composer Bar (always pinned smoothly above keyboard)
                Container(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF12121A).withOpacity(0.95),
                    border: Border(
                      top: BorderSide(color: Colors.white.withOpacity(0.08)),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _inputCtrl,
                          minLines: 1,
                          maxLines: 4,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _send(),
                          style: const TextStyle(
                            color: AstralithColors.pureWhite,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w500,
                          ),
                          decoration: InputDecoration(
                            hintText: isId
                                ? 'Tanya Astra AI atau catat transaksi...'
                                : 'Ask Astra AI or log a transaction...',
                            hintStyle: TextStyle(
                              color: Colors.white.withOpacity(0.38),
                              fontSize: 14,
                            ),
                            filled: true,
                            fillColor: const Color(0xFF1B1C26),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(22),
                              borderSide: BorderSide(
                                color: Colors.white.withOpacity(0.10),
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(22),
                              borderSide: BorderSide(
                                color: Colors.white.withOpacity(0.10),
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(22),
                              borderSide: BorderSide(
                                color: AstralithColors.solarYellow
                                    .withOpacity(0.65),
                                width: 1.3,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Material(
                        color: AstralithColors.solarYellow,
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: _isThinking ? null : () => _send(),
                          child: const SizedBox(
                            width: 46,
                            height: 46,
                            child: Center(
                              child: AstralithIcon(
                                AwesomeIcon.send,
                                size: 20,
                                color: AstralithColors.obsidianBg,
                              ),
                            ),
                          ),
                        ),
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

class _ChatBubbleRow extends StatelessWidget {
  const _ChatBubbleRow({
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

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment:
            isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment:
                isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (!isUser) ...[
                Container(
                  width: 28,
                  height: 28,
                  margin: const EdgeInsets.only(right: 8, bottom: 2),
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [
                        AstralithColors.solarYellow,
                        AstralithColors.astralViolet,
                      ],
                    ),
                  ),
                  alignment: Alignment.center,
                  child: const AstralithIcon(
                    AwesomeIcon.sparkle,
                    size: 14,
                    color: AstralithColors.obsidianBg,
                  ),
                ),
              ],
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxBubbleW),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    gradient: isUser
                        ? const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              AstralithColors.solarYellow,
                              Color(0xFFE9BA24),
                            ],
                          )
                        : const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Color(0xFF1E1F2A), Color(0xFF161721)],
                          ),
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(18),
                      topRight: const Radius.circular(18),
                      bottomLeft: Radius.circular(isUser ? 18 : 6),
                      bottomRight: Radius.circular(isUser ? 6 : 18),
                    ),
                    border: isUser
                        ? null
                        : Border.all(color: Colors.white.withOpacity(0.09)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _RichChatText(
                        text: message.text,
                        baseColor: isUser
                            ? AstralithColors.obsidianBg
                            : AstralithColors.pureWhite,
                        boldColor: isUser
                            ? AstralithColors.obsidianBg
                            : AstralithColors.solarYellow,
                      ),
                      if (message.pendingLog != null) ...[
                        const SizedBox(height: 11),
                        _InlineQuickLogCard(
                          message: message,
                          appState: appState,
                          isSaving: isSaving,
                          onToggleType: onToggleLogType,
                          onCycleWallet: onCycleWallet,
                          onConfirm: onConfirmLog,
                        ),
                      ],
                      const SizedBox(height: 4),
                      Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          DateFormat('HH:mm').format(message.timestamp),
                          style: TextStyle(
                            color: isUser
                                ? AstralithColors.obsidianBg.withOpacity(0.60)
                                : AstralithColors.mutedDarkText,
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          // Quick follow-up suggestion chips under the latest AI reply
          if (!isUser && isLastMessage && message.followUpPrompts.isNotEmpty) ...[
            const SizedBox(height: 9),
            Padding(
              padding: const EdgeInsets.only(left: 36),
              child: Wrap(
                spacing: 7,
                runSpacing: 7,
                children: message.followUpPrompts.map((prompt) {
                  return Material(
                    color: Colors.white.withOpacity(0.07),
                    borderRadius: BorderRadius.circular(16),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => onTapPrompt(prompt),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: AstralithColors.solarYellow.withOpacity(0.32),
                          ),
                        ),
                        child: Text(
                          prompt,
                          style: const TextStyle(
                            color: AstralithColors.pureWhite,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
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

class _InlineQuickLogCard extends StatelessWidget {
  const _InlineQuickLogCard({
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
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: const Color(0xFF11121A),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: (message.logSaved
                  ? AstralithColors.vibrantGreen
                  : AstralithColors.solarYellow)
              .withOpacity(0.38),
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
                            ? AstralithColors.vibrantGreen
                            : AstralithColors.novaCoral)
                        .withOpacity(0.18),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    isIncome
                        ? (isId ? 'PEMASUKAN ⇄' : 'INCOME ⇄')
                        : (isId ? 'PENGELUARAN ⇄' : 'EXPENSE ⇄'),
                    style: TextStyle(
                      color: isIncome
                          ? AstralithColors.vibrantGreen
                          : AstralithColors.novaCoral,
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
                    color: AstralithColors.mutedDarkText,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 112),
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
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: isIncome
                          ? AstralithColors.vibrantGreen
                          : AstralithColors.pureWhite,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  log.merchantName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AstralithColors.pureWhite,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (effectiveCard != null) ...[
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 120),
                  child: GestureDetector(
                    onTap: message.logSaved ? null : onCycleWallet,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (brand != null) ...[
                            WalletBrandBadge(brand: brand, size: 15),
                            const SizedBox(width: 4),
                          ],
                          Flexible(
                            child: Text(
                              effectiveCard.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AstralithColors.pureWhite,
                                fontSize: 11,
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
          const SizedBox(height: 10),
          if (message.logSaved)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: AstralithColors.vibrantGreen.withOpacity(0.16),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const AstralithIcon(
                    AwesomeIcon.tickCircle,
                    size: 16,
                    color: AstralithColors.vibrantGreen,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    isId ? 'Transaksi Tersimpan' : 'Transaction Saved',
                    style: const TextStyle(
                      color: AstralithColors.vibrantGreen,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            )
          else
            ElevatedButton(
              onPressed: isSaving ? null : onConfirm,
              style: ElevatedButton.styleFrom(
                backgroundColor: AstralithColors.solarYellow,
                foregroundColor: AstralithColors.obsidianBg,
                padding: const EdgeInsets.symmetric(vertical: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(11),
                ),
              ),
              child: isSaving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AstralithColors.obsidianBg,
                      ),
                    )
                  : Text(
                      isId ? 'Simpan Transaksi' : 'Save Transaction',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
            ),
        ],
      ),
    );
  }
}

class _ThinkingBubble extends StatelessWidget {
  const _ThinkingBubble({required this.isId});

  final bool isId;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            margin: const EdgeInsets.only(right: 8),
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [
                  AstralithColors.solarYellow,
                  AstralithColors.astralViolet,
                ],
              ),
            ),
            alignment: Alignment.center,
            child: const AstralithIcon(
              AwesomeIcon.sparkle,
              size: 14,
              color: AstralithColors.obsidianBg,
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFF1A1B25),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withOpacity(0.08)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(
                  width: 12,
                  height: 12,
                  child: CircularProgressIndicator(
                    strokeWidth: 1.8,
                    color: AstralithColors.solarYellow,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  isId ? 'Astra AI sedang menganalisis...' : 'Astra AI thinking...',
                  style: const TextStyle(
                    color: AstralithColors.mutedDarkText,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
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

/// Lightweight markdown renderer supporting **bold** and *italic* cleanly inside chat bubbles.
class _RichChatText extends StatelessWidget {
  const _RichChatText({
    required this.text,
    required this.baseColor,
    required this.boldColor,
  });

  final String text;
  final Color baseColor;
  final Color boldColor;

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
            style: TextStyle(
              color: boldColor,
              fontWeight: FontWeight.w800,
            ),
          ),
        );
      } else if (m.group(2) != null) {
        spans.add(
          TextSpan(
            text: m.group(2),
            style: TextStyle(
              color: baseColor.withOpacity(0.86),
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
        style: TextStyle(
          color: baseColor,
          fontSize: 13.5,
          height: 1.42,
          fontWeight: FontWeight.w500,
        ),
        children: spans,
      ),
    );
  }
}
