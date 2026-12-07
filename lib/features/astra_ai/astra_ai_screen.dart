import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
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
import '../scanner/in_app_receipt_camera_screen.dart';
import '../scanner/receipt_scanner_sheet.dart';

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

  Map<String, dynamic> toMap() => {
        'id': id,
        'isUser': isUser,
        'text': text,
        'timestamp': timestamp.toIso8601String(),
        'logSaved': logSaved,
      };

  factory AstraChatMessage.fromMap(Map<String, dynamic> map) =>
      AstraChatMessage(
        id: (map['id'] as String?) ?? '',
        isUser: (map['isUser'] as bool?) ?? false,
        text: (map['text'] as String?) ?? '',
        timestamp: DateTime.tryParse((map['timestamp'] as String?) ?? '') ??
            DateTime.now(),
        logSaved: (map['logSaved'] as bool?) ?? false,
      );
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

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'updatedAt': updatedAt.toIso8601String(),
        'messages': messages.map((m) => m.toMap()).toList(),
      };

  factory AstraChatSession.fromMap(Map<String, dynamic> map) {
    final rawMsgs = (map['messages'] as List?) ?? const [];
    return AstraChatSession(
      id: (map['id'] as String?) ?? '',
      title: (map['title'] as String?) ?? 'Chat',
      updatedAt: DateTime.tryParse((map['updatedAt'] as String?) ?? '') ??
          DateTime.now(),
      messages: rawMsgs
          .whereType<Map<String, dynamic>>()
          .map(AstraChatMessage.fromMap)
          .toList(),
    );
  }
}

class AstraAiChatState {
  const AstraAiChatState({
    this.activeTitle,
    this.messages = const [],
    this.history = const [],
  });

  final String? activeTitle;
  final List<AstraChatMessage> messages;
  final List<AstraChatSession> history;

  AstraAiChatState copyWith({
    String? activeTitle,
    bool clearActiveTitle = false,
    List<AstraChatMessage>? messages,
    List<AstraChatSession>? history,
  }) {
    return AstraAiChatState(
      activeTitle: clearActiveTitle ? null : (activeTitle ?? this.activeTitle),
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
  static const _storageKey = 'astralith_astra_ai_history_v1';
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(
      encryptedSharedPreferences: true,
      resetOnError: true,
    ),
  );

  @override
  AstraAiChatState build() {
    Future<void>.microtask(_loadPersistedHistory);
    return const AstraAiChatState();
  }

  Future<void> _loadPersistedHistory() async {
    try {
      final raw = await _storage.read(key: _storageKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw) as List<dynamic>;
      final loaded = decoded
          .whereType<Map<String, dynamic>>()
          .map(AstraChatSession.fromMap)
          .where((s) => s.messages.isNotEmpty)
          .toList();
      if (loaded.isNotEmpty) {
        state = state.copyWith(history: loaded);
      }
    } catch (_) {
      // Ignore storage read failures gracefully
    }
  }

  Future<void> _persistHistory(List<AstraChatSession> history) async {
    try {
      final payload = jsonEncode(history.map((s) => s.toMap()).toList());
      await _storage.write(key: _storageKey, value: payload);
    } catch (_) {
      // Ignore storage write failures gracefully
    }
  }

  void addMessage(AstraChatMessage msg, {String? derivedTitle}) {
    final nextTitle = state.activeTitle ?? derivedTitle;
    state = state.copyWith(
      activeTitle: nextTitle,
      messages: [...state.messages, msg],
    );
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

  Future<void> startNewChat({required bool isId}) async {
    if (state.messages.isEmpty) return;
    final firstUser = state.messages.where((m) => m.isUser).firstOrNull;
    final title = state.activeTitle ??
        AstraAiEngine.deriveChatTitle(firstUser?.text ?? '', isId: isId);
    final session = AstraChatSession(
      id: 'sess_${DateTime.now().millisecondsSinceEpoch}',
      title: title,
      updatedAt: DateTime.now(),
      messages: state.messages,
    );
    final nextHistory = [session, ...state.history.take(19)];
    state = AstraAiChatState(
      activeTitle: null,
      messages: const [],
      history: nextHistory,
    );
    await _persistHistory(nextHistory);
  }

  Future<void> restoreSession(
    AstraChatSession session, {
    required bool isId,
  }) async {
    final nextHistory =
        state.history.where((s) => s.id != session.id).toList();
    if (state.messages.isNotEmpty) {
      final firstUser = state.messages.where((m) => m.isUser).firstOrNull;
      final curTitle = state.activeTitle ??
          AstraAiEngine.deriveChatTitle(firstUser?.text ?? '', isId: isId);
      nextHistory.insert(
        0,
        AstraChatSession(
          id: 'sess_${DateTime.now().millisecondsSinceEpoch}',
          title: curTitle,
          updatedAt: DateTime.now(),
          messages: state.messages,
        ),
      );
    }
    final trimmed = nextHistory.take(20).toList();
    state = AstraAiChatState(
      activeTitle: session.title,
      messages: session.messages,
      history: trimmed,
    );
    await _persistHistory(trimmed);
  }

  Future<void> deleteSession(String sessionId) async {
    final nextHistory =
        state.history.where((s) => s.id != sessionId).toList();
    state = state.copyWith(history: nextHistory);
    await _persistHistory(nextHistory);
  }

  Future<void> clearAllHistory() async {
    state = state.copyWith(history: const []);
    await _persistHistory(const []);
  }
}

/// Reusable cleanly-framed Astra AI emblem (balanced scale, never over-zoomed).
class _AstraLogoMark extends StatelessWidget {
  const _AstraLogoMark({
    required this.size,
    this.borderOpacity = 0.18,
    this.showShadow = false,
  });

  final double size;
  final double borderOpacity;
  final bool showShadow;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFF0E0E11),
        border: Border.all(
          color: Colors.white.withOpacity(borderOpacity),
          width: 1.1,
        ),
        boxShadow: showShadow
            ? [
                BoxShadow(
                  color: Colors.black.withOpacity(0.50),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
                BoxShadow(
                  color: Colors.white.withOpacity(0.06),
                  blurRadius: 16,
                  spreadRadius: 1,
                ),
              ]
            : null,
      ),
      child: ClipOval(
        child: Transform.scale(
          scale: 1.45,
          child: Image.asset(
            'assets/images/astra_ai_icon.jpg',
            fit: BoxFit.cover,
            filterQuality: FilterQuality.high,
          ),
        ),
      ),
    );
  }
}

/// Premium Obsidian Dark Chat Screen for Astra AI (OpenRouter LLM + In-App Receipt OCR
/// + Dynamic Contextual Header + Deletable Persistent Chat History).
class AstraAiScreen extends ConsumerStatefulWidget {
  const AstraAiScreen({super.key});

  @override
  ConsumerState<AstraAiScreen> createState() => _AstraAiScreenState();
}

class _AstraAiScreenState extends ConsumerState<AstraAiScreen> {
  final _inputCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final _focusNode = FocusNode();
  bool _isThinking = false;
  final Set<String> _savingMessageIds = {};

  static const Color _cardSurface = Color(0xFF161720);
  static const Color _elevatedSurface = Color(0xFF1E202C);
  static const Color _userBubbleSurface = Color(0xFF232534);

  @override
  void dispose() {
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollCtrl.hasClients) return;
      _scrollCtrl.animateTo(
        _scrollCtrl.position.maxScrollExtent + 160,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    });
  }

  Future<void> _openScanReceipt(String languageCode) async {
    AstralithHaptics.light();
    final nav = Navigator.of(context);
    final capturedPath = await nav.push<String>(
      MaterialPageRoute(
        builder: (_) => InAppReceiptCameraScreen(
          languageCode: languageCode,
        ),
      ),
    );
    if (capturedPath != null && capturedPath.isNotEmpty && mounted) {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => ReceiptScannerSheet(
          initialImagePath: capturedPath,
        ),
      );
    }
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _inputCtrl.text).trim();
    if (text.isEmpty || _isThinking) return;

    final appState = ref.read(astralithProvider).valueOrNull;
    if (appState == null) return;

    final isId = appState.user.languageCode == 'id';
    AstralithHaptics.light();
    if (preset == null) {
      _inputCtrl.clear();
    }

    final priorHistory = ref
        .read(astraAiChatProvider)
        .messages
        .map((m) => AstraConversationTurn(isUser: m.isUser, text: m.text))
        .toList();

    final chatNotifier = ref.read(astraAiChatProvider.notifier);
    final derivedTitle = AstraAiEngine.deriveChatTitle(text, isId: isId);
    chatNotifier.addMessage(
      AstraChatMessage(
        id: 'u_${DateTime.now().microsecondsSinceEpoch}',
        isUser: true,
        text: text,
        timestamp: DateTime.now(),
      ),
      derivedTitle: derivedTitle,
    );
    setState(() => _isThinking = true);
    _scrollToBottom();

    final holdings = ref.read(portfolioProvider);
    final marketSnap = ref.read(marketTickerProvider).snapshot;
    final privacy = ref.read(privacyModeProvider);

    final reply = await AstraAiEngine.respondWithOpenRouter(
      userMessage: text,
      history: priorHistory,
      state: appState,
      holdings: holdings,
      marketSnapshot: marketSnap,
      privacyMode: privacy,
    );

    if (!mounted) return;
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
                ? 'Tersimpan! **${log.merchantName}** (${CurrencyFormatter.formatInline(log.amount, currency: appState.displayCurrency, languageCode: appState.user.languageCode)}) sudah dicatat ke **${effectiveCard.label}**.'
                : 'Saved! **${log.merchantName}** (${CurrencyFormatter.formatInline(log.amount, currency: appState.displayCurrency, languageCode: appState.user.languageCode)}) has been recorded to **${effectiveCard.label}**.',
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
              icon: AwesomeIcon.edit,
              color: AstralithColors.solarYellow,
              label: 'Catat: Kopi 28rb pakai GoPay',
              query: 'Kopi 28rb pakai GoPay',
            ),
            (
              icon: AwesomeIcon.insights,
              color: AstralithColors.skyCyan,
              label: 'Analisis keuangan bulan ini',
              query: 'Analisis ringkasan keuangan bulan ini dan kasih saran',
            ),
            (
              icon: AwesomeIcon.wallet,
              color: AstralithColors.vibrantGreen,
              label: 'Cek saldo semua dompet & Net Worth',
              query: 'Cek saldo semua dompet dan total kekayaan bersih saya',
            ),
            (
              icon: AwesomeIcon.money,
              color: AstralithColors.warningAmber,
              label: 'Harga Emas & BTC real-time',
              query: 'Berapa harga emas, BTC, dan saham sekarang?',
            ),
            (
              icon: AwesomeIcon.calculator,
              color: AstralithColors.astralViolet,
              label: 'Simulasi: Aman beli barang 500rb?',
              query: 'Dengan keuangan saya sekarang, aman beli barang 500rb gak?',
            ),
            (
              icon: AwesomeIcon.sparkle,
              color: AstralithColors.mintEmerald,
              label: 'Cek Cosmic Rank & Streak saya',
              query: 'Cek rank kosmik, streak, dan misi saya sekarang',
            ),
          ]
        : const [
            (
              icon: AwesomeIcon.edit,
              color: AstralithColors.solarYellow,
              label: 'Log: Coffee 12 via GoPay',
              query: 'Coffee 12 via GoPay',
            ),
            (
              icon: AwesomeIcon.insights,
              color: AstralithColors.skyCyan,
              label: 'Analyze my monthly finances',
              query: 'Analyze my monthly financial summary and give tips',
            ),
            (
              icon: AwesomeIcon.wallet,
              color: AstralithColors.vibrantGreen,
              label: 'Check wallet balances & Net Worth',
              query: 'Check all my wallet balances and total net worth',
            ),
            (
              icon: AwesomeIcon.money,
              color: AstralithColors.warningAmber,
              label: 'Live Gold & BTC prices',
              query: 'What are the live Gold, BTC and stock prices right now?',
            ),
            (
              icon: AwesomeIcon.calculator,
              color: AstralithColors.astralViolet,
              label: 'Check: Can I afford 500?',
              query: 'Based on my finances, can I safely afford 500 right now?',
            ),
            (
              icon: AwesomeIcon.sparkle,
              color: AstralithColors.mintEmerald,
              label: 'Check Cosmic Rank & Streak',
              query: 'Check my cosmic rank, streak and weekly missions',
            ),
          ];

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      useSafeArea: true,
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF1A1B25), Color(0xFF101118)],
          ),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border(
            top: BorderSide(color: Colors.white.withOpacity(0.12)),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  isId ? 'Perintah Cepat' : 'Quick Prompts',
                  style: const TextStyle(
                    color: AstralithColors.pureWhite,
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                ...prompts.map(
                  (p) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _DarkSuggestionCard(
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
      ),
    );
  }

  void _openHistorySheet({required bool isId}) {
    AstralithHaptics.light();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      useSafeArea: true,
      builder: (ctx) => Consumer(
        builder: (context, sheetRef, _) {
          final history = sheetRef.watch(astraAiChatProvider).history;
          return Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF1A1B25), Color(0xFF101118)],
              ),
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(28)),
              border: Border(
                top: BorderSide(color: Colors.white.withOpacity(0.12)),
              ),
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
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          isId ? 'Riwayat Percakapan' : 'Chat History',
                          style: const TextStyle(
                            color: AstralithColors.pureWhite,
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      if (history.isNotEmpty)
                        GestureDetector(
                          onTap: () {
                            AstralithHaptics.medium();
                            sheetRef
                                .read(astraAiChatProvider.notifier)
                                .clearAllHistory();
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  AstralithColors.novaCoral.withOpacity(0.14),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              isId ? 'Hapus Semua' : 'Clear All',
                              style: const TextStyle(
                                color: AstralithColors.novaCoral,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (history.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 22),
                      child: Text(
                        isId
                            ? 'Belum ada riwayat chat. Tekan + di atas untuk menyimpan sesi saat ini dan memulai chat baru.'
                            : 'No previous chats yet. Tap + at top to archive current chat and start a new one.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AstralithColors.mutedDarkText,
                          fontSize: 13.5,
                        ),
                      ),
                    )
                  else
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: MediaQuery.sizeOf(context).height * 0.48,
                      ),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: history.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (_, idx) {
                          final sess = history[idx];
                          return Material(
                            color: _elevatedSurface,
                            borderRadius: BorderRadius.circular(16),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: () {
                                AstralithHaptics.light();
                                Navigator.of(ctx).pop();
                                sheetRef
                                    .read(astraAiChatProvider.notifier)
                                    .restoreSession(sess, isId: isId);
                              },
                              child: Container(
                                padding:
                                    const EdgeInsets.fromLTRB(14, 10, 8, 10),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: Colors.white.withOpacity(0.07),
                                  ),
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
                                              color: AstralithColors.pureWhite,
                                              fontSize: 14,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${sess.messages.length} ${isId ? 'pesan' : 'messages'} · ${DateFormat('dd MMM, HH:mm').format(sess.updatedAt)}',
                                            style: const TextStyle(
                                              color:
                                                  AstralithColors.mutedDarkText,
                                              fontSize: 11.5,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Material(
                                      color: Colors.transparent,
                                      shape: const CircleBorder(),
                                      child: InkWell(
                                        customBorder: const CircleBorder(),
                                        onTap: () {
                                          AstralithHaptics.light();
                                          sheetRef
                                              .read(
                                                astraAiChatProvider.notifier,
                                              )
                                              .deleteSession(sess.id);
                                        },
                                        child: Padding(
                                          padding: const EdgeInsets.all(8),
                                          child: AstralithIcon(
                                            AwesomeIcon.trash,
                                            size: 16,
                                            color: AstralithColors.novaCoral
                                                .withOpacity(0.85),
                                          ),
                                        ),
                                      ),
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
          );
        },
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
        backgroundColor: AstralithColors.obsidianBg,
        body: Center(
          child: CircularProgressIndicator(color: AstralithColors.solarYellow),
        ),
      );
    }

    final isId = appState.user.languageCode == 'id';
    final firstName = appState.user.name.trim().split(' ').first;
    final hasText = _inputCtrl.text.trim().isNotEmpty;
    final headerTitle = messages.isEmpty
        ? (isId ? 'Chat Baru' : 'New Chat')
        : (chatState.activeTitle ?? (isId ? 'Chat Baru' : 'New Chat'));

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AstralithColors.obsidianBg,
        resizeToAvoidBottomInset: true,
        body: Stack(
          children: [
            const Positioned.fill(
              child: AmbientAuroraBackdrop(
                primaryGlow: AstralithColors.astralViolet,
                secondaryGlow: AstralithColors.solarYellow,
                intensity: 0.11,
              ),
            ),
            SafeArea(
              child: Column(
                children: [
                  // 1. Minimalist Luxury Obsidian Top Bar: [×]   Dynamic Title (NO green dot!)   [+] [History]
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                    child: Row(
                      children: [
                        _DarkCircleIconButton(
                          onTap: () {
                            AstralithHaptics.light();
                            Navigator.of(context).pop();
                          },
                          child: const CustomPaint(
                            size: Size(13, 13),
                            painter: _MinimalCrossPainter(
                              color: AstralithColors.pureWhite,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            headerTitle,
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AstralithColors.pureWhite,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.2,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        _DarkCircleIconButton(
                          onTap: () {
                            AstralithHaptics.light();
                            ref
                                .read(astraAiChatProvider.notifier)
                                .startNewChat(isId: isId);
                          },
                          child: const CustomPaint(
                            size: Size(13, 13),
                            painter: _MinimalPlusPainter(
                              color: AstralithColors.pureWhite,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        _DarkCircleIconButton(
                          onTap: () => _openHistorySheet(isId: isId),
                          child: const AstralithIcon(
                            AwesomeIcon.repeat,
                            size: 16,
                            color: AstralithColors.pureWhite,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // 2. Main Body: Clean Luxury Editorial Welcome OR Active Chat
                  Expanded(
                    child: messages.isEmpty && !_isThinking
                        ? LayoutBuilder(
                            builder: (context, constraints) {
                              return SingleChildScrollView(
                                physics: const BouncingScrollPhysics(),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                ),
                                child: ConstrainedBox(
                                  constraints: BoxConstraints(
                                    minHeight: constraints.maxHeight,
                                  ),
                                  child: Column(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      const SizedBox(height: 12),

                                      // Clean Luxury Editorial Hero (custom logo, ZERO rainbow orb)
                                      Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const _AstraLogoMark(
                                            size: 66,
                                            borderOpacity: 0.22,
                                            showShadow: true,
                                          ),
                                          const SizedBox(height: 18),
                                          const Text(
                                            'ASTRALITH INTELLIGENCE',
                                            style: TextStyle(
                                              color: AstralithColors.solarYellow,
                                              fontSize: 10,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: 2.0,
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          Text(
                                            isId
                                                ? 'Ada yang bisa saya\nbantu, $firstName?'
                                                : 'How can I help\nyou today, $firstName?',
                                            textAlign: TextAlign.center,
                                            style: const TextStyle(
                                              color: AstralithColors.pureWhite,
                                              fontSize: 24,
                                              fontWeight: FontWeight.w800,
                                              height: 1.24,
                                              letterSpacing: -0.5,
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          Text(
                                            isId
                                                ? 'Analisis keuangan, scan struk belanja, atau catat transaksi langsung lewat chat.'
                                                : 'Financial insights, in-app receipt scanning & instant chat logging.',
                                            textAlign: TextAlign.center,
                                            style: const TextStyle(
                                              color:
                                                  AstralithColors.mutedDarkText,
                                              fontSize: 13,
                                              height: 1.4,
                                            ),
                                          ),
                                        ],
                                      ),

                                      // 3 Sleek Luxury Dark-Glass Action Cards above Composer
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          top: 26,
                                          bottom: 10,
                                        ),
                                        child: Column(
                                          children: [
                                            _DarkSuggestionCard(
                                              icon: AwesomeIcon.receipt,
                                              iconColor:
                                                  AstralithColors.solarYellow,
                                              label: isId
                                                  ? 'Scan struk belanja otomatis'
                                                  : 'Scan shopping receipt',
                                              onTap: () => _openScanReceipt(
                                                appState.user.languageCode,
                                              ),
                                            ),
                                            const SizedBox(height: 9),
                                            _DarkSuggestionCard(
                                              icon: AwesomeIcon.insights,
                                              iconColor:
                                                  AstralithColors.skyCyan,
                                              label: isId
                                                  ? 'Analisis keuangan bulan ini'
                                                  : 'Analyze monthly finances',
                                              onTap: () => _send(
                                                isId
                                                    ? 'Analisis ringkasan keuangan bulan ini dan kasih saran'
                                                    : 'Analyze my monthly financial summary and give tips',
                                              ),
                                            ),
                                            const SizedBox(height: 9),
                                            _DarkSuggestionCard(
                                              icon: AwesomeIcon.wallet,
                                              iconColor:
                                                  AstralithColors.vibrantGreen,
                                              label: isId
                                                  ? 'Cek saldo, Net Worth & harga emas'
                                                  : 'Check balances, Net Worth & gold',
                                              onTap: () => _send(
                                                isId
                                                    ? 'Cek saldo semua dompet, total kekayaan bersih, dan harga emas hari ini'
                                                    : 'Check my wallet balances, net worth, and live gold price',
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
                                return _DarkProcessingRow(isId: isId);
                              }
                              final msg = messages[idx];
                              final isLast = idx == messages.length - 1;
                              return _DarkChatMessageRow(
                                message: msg,
                                appState: appState,
                                isLastMessage: isLast,
                                isSaving: _savingMessageIds.contains(msg.id),
                                userBubbleColor: _userBubbleSurface,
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
                                  final nextCard = appState.cards[
                                      (curIdx + 1) % appState.cards.length];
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

                  // 3. Floating Luxury Dark-Glass Single-Line Pill Composer Bar (Left = Scan Struk)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                    child: Container(
                      height: 50,
                      decoration: BoxDecoration(
                        color: _cardSurface,
                        borderRadius: BorderRadius.circular(25),
                        border: Border.all(
                          color: Colors.white.withOpacity(0.11),
                          width: 1.0,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.35),
                            blurRadius: 20,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 7),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          // Scan Struk button (replaces + inside chat composer)
                          Tooltip(
                            message: isId ? 'Scan Struk' : 'Scan Receipt',
                            child: Material(
                              color:
                                  AstralithColors.solarYellow.withOpacity(0.13),
                              shape: const CircleBorder(),
                              child: InkWell(
                                customBorder: const CircleBorder(),
                                onTap: () => _openScanReceipt(
                                  appState.user.languageCode,
                                ),
                                child: const SizedBox(
                                  width: 36,
                                  height: 36,
                                  child: Center(
                                    child: AstralithIcon(
                                      AwesomeIcon.receipt,
                                      size: 17,
                                      color: AstralithColors.solarYellow,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _inputCtrl,
                              focusNode: _focusNode,
                              maxLines: 1,
                              textAlignVertical: TextAlignVertical.center,
                              textInputAction: TextInputAction.send,
                              onChanged: (_) => setState(() {}),
                              onSubmitted: (_) => _send(),
                              style: const TextStyle(
                                color: AstralithColors.pureWhite,
                                fontSize: 14.5,
                                fontWeight: FontWeight.w500,
                              ),
                              decoration: InputDecoration(
                                hintText: isId
                                    ? 'Tanya Astra AI...'
                                    : 'Ask Astra AI...',
                                hintMaxLines: 1,
                                hintStyle: TextStyle(
                                  color: Colors.white.withOpacity(0.40),
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w400,
                                ),
                                filled: false,
                                isCollapsed: true,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 12,
                                ),
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          if (hasText)
                            Material(
                              color: AstralithColors.solarYellow,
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
                                      color: AstralithColors.obsidianBg,
                                    ),
                                  ),
                                ),
                              ),
                            )
                          else
                            Material(
                              color: _elevatedSurface,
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
                                      painter: _SoundwaveBarsPainter(
                                        color: AstralithColors.solarYellow,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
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

class _DarkCircleIconButton extends StatelessWidget {
  const _DarkCircleIconButton({
    required this.onTap,
    required this.child,
  });

  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFF1A1B24),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white.withOpacity(0.09)),
          ),
          alignment: Alignment.center,
          child: child,
        ),
      ),
    );
  }
}

class _DarkSuggestionCard extends StatelessWidget {
  const _DarkSuggestionCard({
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
      color: const Color(0xFF151620),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withOpacity(0.08), width: 1),
          ),
          child: Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: iconColor.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: AstralithIcon(icon, size: 16, color: iconColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AstralithColors.pureWhite,
                    fontSize: 13.8,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              AstralithIcon(
                AwesomeIcon.arrowRight,
                size: 14,
                color: Colors.white.withOpacity(0.32),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DarkProcessingRow extends StatelessWidget {
  const _DarkProcessingRow({required this.isId});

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
            painter: _FourDotsPainter(color: AstralithColors.solarYellow),
          ),
          const SizedBox(width: 10),
          Text(
            isId ? 'Sedang berpikir ...' : 'Thinking ...',
            style: const TextStyle(
              color: AstralithColors.mutedDarkText,
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _DarkChatMessageRow extends StatelessWidget {
  const _DarkChatMessageRow({
    required this.message,
    required this.appState,
    required this.isLastMessage,
    required this.isSaving,
    required this.userBubbleColor,
    required this.onTapPrompt,
    required this.onToggleLogType,
    required this.onCycleWallet,
    required this.onConfirmLog,
  });

  final AstraChatMessage message;
  final AstralithState appState;
  final bool isLastMessage;
  final bool isSaving;
  final Color userBubbleColor;
  final ValueChanged<String> onTapPrompt;
  final VoidCallback onToggleLogType;
  final VoidCallback onCycleWallet;
  final VoidCallback onConfirmLog;

  @override
  Widget build(BuildContext context) {
    final isUser = message.isUser;
    final maxBubbleW = MediaQuery.sizeOf(context).width * 0.82;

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
                color: userBubbleColor,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(20),
                  topRight: Radius.circular(20),
                  bottomLeft: Radius.circular(20),
                  bottomRight: Radius.circular(6),
                ),
                border: Border.all(color: Colors.white.withOpacity(0.08)),
              ),
              child: Text(
                message.text,
                style: const TextStyle(
                  color: AstralithColors.pureWhite,
                  fontSize: 14.2,
                  height: 1.42,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 1, right: 10),
                child: _AstraLogoMark(size: 26, borderOpacity: 0.22),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _RichDarkChatText(text: message.text),
                    if (message.pendingLog != null) ...[
                      const SizedBox(height: 12),
                      _InlineDarkQuickLogCard(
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
              padding: const EdgeInsets.only(left: 36),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: message.followUpPrompts.map((prompt) {
                  return Material(
                    color: const Color(0xFF171822),
                    borderRadius: BorderRadius.circular(18),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => onTapPrompt(prompt),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.11),
                          ),
                        ),
                        child: Text(
                          prompt,
                          style: const TextStyle(
                            color: AstralithColors.pureWhite,
                            fontSize: 12,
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

class _InlineDarkQuickLogCard extends StatelessWidget {
  const _InlineDarkQuickLogCard({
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
        color: const Color(0xFF161722),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: (message.logSaved
                  ? AstralithColors.vibrantGreen
                  : AstralithColors.solarYellow)
              .withOpacity(0.35),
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
                        .withOpacity(0.16),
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
                          ? AstralithColors.vibrantGreen
                          : AstralithColors.pureWhite,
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
                    color: AstralithColors.pureWhite,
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
                        color: Colors.white.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: Colors.white.withOpacity(0.10),
                        ),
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
                                color: AstralithColors.pureWhite,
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
                color: AstralithColors.vibrantGreen.withOpacity(0.16),
                borderRadius: BorderRadius.circular(14),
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
                backgroundColor: AstralithColors.solarYellow,
                foregroundColor: AstralithColors.obsidianBg,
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
                        color: AstralithColors.obsidianBg,
                      ),
                    )
                  : Text(
                      isId ? 'Simpan Transaksi' : 'Save Transaction',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
            ),
        ],
      ),
    );
  }
}

class _RichDarkChatText extends StatelessWidget {
  const _RichDarkChatText({required this.text});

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
              color: AstralithColors.solarYellow,
              fontWeight: FontWeight.w700,
            ),
          ),
        );
      } else if (m.group(2) != null) {
        spans.add(
          TextSpan(
            text: m.group(2),
            style: TextStyle(
              color: Colors.white.withOpacity(0.75),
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
          color: Colors.white.withOpacity(0.92),
          fontSize: 14.2,
          height: 1.52,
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
      const Offset(2, 2),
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
