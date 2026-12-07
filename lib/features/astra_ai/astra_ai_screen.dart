import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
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

class _PromptSuggestion {
  const _PromptSuggestion({
    required this.icon,
    required this.color,
    required this.labelId,
    required this.labelEn,
    required this.queryId,
    required this.queryEn,
    this.isScanReceipt = false,
  });

  final AwesomeIcon icon;
  final Color color;
  final String labelId;
  final String labelEn;
  final String queryId;
  final String queryEn;
  final bool isScanReceipt;
}

class _AstraAiScreenState extends ConsumerState<AstraAiScreen> {
  final _inputCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final _focusNode = FocusNode();
  final _rng = math.Random();
  bool _isThinking = false;
  final Set<String> _savingMessageIds = {};
  late List<_PromptSuggestion> _activeSuggestions;

  static const Color _cardSurface = Color(0xFF161720);
  static const Color _elevatedSurface = Color(0xFF1E202C);
  static const Color _userBubbleSurface = Color(0xFF232534);

  static const List<_PromptSuggestion> _suggestionPool = [
    _PromptSuggestion(
      icon: AwesomeIcon.receipt,
      color: AstralithColors.solarYellow,
      labelId: 'Scan struk belanja otomatis',
      labelEn: 'Scan shopping receipt',
      queryId: '',
      queryEn: '',
      isScanReceipt: true,
    ),
    _PromptSuggestion(
      icon: AwesomeIcon.insights,
      color: AstralithColors.skyCyan,
      labelId: 'Analisis keuangan bulan ini',
      labelEn: 'Analyze monthly finances',
      queryId: 'Analisis ringkasan keuangan bulan ini dan kasih saran',
      queryEn: 'Analyze my monthly financial summary and give tips',
    ),
    _PromptSuggestion(
      icon: AwesomeIcon.wallet,
      color: AstralithColors.vibrantGreen,
      labelId: 'Cek saldo dompet & Net Worth',
      labelEn: 'Check balances & Net Worth',
      queryId: 'Cek saldo semua dompet dan total kekayaan bersih saya',
      queryEn: 'Check all my wallet balances and total net worth',
    ),
    _PromptSuggestion(
      icon: AwesomeIcon.money,
      color: AstralithColors.warningAmber,
      labelId: 'Harga Emas, BTC & saham live',
      labelEn: 'Live Gold, BTC & stock prices',
      queryId: 'Berapa harga emas, BTC, dan saham live hari ini?',
      queryEn: 'What are the live Gold, BTC, and stock prices right now?',
    ),
    _PromptSuggestion(
      icon: AwesomeIcon.calculator,
      color: AstralithColors.astralViolet,
      labelId: 'Simulasi: Aman beli barang 500rb?',
      labelEn: 'Simulate: Safe to buy 500?',
      queryId: 'Dengan kondisi keuangan saya sekarang, aman beli barang 500rb?',
      queryEn: 'Based on my finances, is it safe to buy something for 500?',
    ),
    _PromptSuggestion(
      icon: AwesomeIcon.warning,
      color: AstralithColors.novaCoral,
      labelId: 'Pengeluaran paling boros bulan ini',
      labelEn: 'My biggest spending leaks',
      queryId: 'Kategori apa yang paling boros bulan ini dan gimana tekannya?',
      queryEn: 'Which spending category is draining me most this month?',
    ),
    _PromptSuggestion(
      icon: AwesomeIcon.note,
      color: AstralithColors.mintEmerald,
      labelId: 'Cek tagihan rutin & hutang/piutang',
      labelEn: 'Check bills & debts status',
      queryId: 'Cek jadwal tagihan rutin serta status hutang dan piutang saya',
      queryEn: 'Check my recurring bills, debts, and receivables status',
    ),
    _PromptSuggestion(
      icon: AwesomeIcon.dollar,
      color: AstralithColors.solarYellow,
      labelId: 'Simulasi target nabung Rp 10 juta',
      labelEn: 'Simulate 10M savings target',
      queryId: 'Buatkan simulasi realistis untuk target tabungan Rp 10 juta',
      queryEn: 'Build a realistic savings plan to reach my next savings goal',
    ),
    _PromptSuggestion(
      icon: AwesomeIcon.sparkle,
      color: AstralithColors.astralViolet,
      labelId: 'Cek Cosmic Rank, streak & misi',
      labelEn: 'Check Cosmic Rank & streak',
      queryId: 'Cek Cosmic Rank, streak harian, dan misi mingguan saya',
      queryEn: 'Check my Cosmic Rank, daily streak, and weekly missions',
    ),
    _PromptSuggestion(
      icon: AwesomeIcon.coffee,
      color: AstralithColors.warningAmber,
      labelId: 'Catat cepat: Kopi 28rb GoPay',
      labelEn: 'Quick log: Coffee 12 via GoPay',
      queryId: 'Kopi 28rb pakai GoPay',
      queryEn: 'Coffee 12 via GoPay',
    ),
    _PromptSuggestion(
      icon: AwesomeIcon.shieldTick,
      color: AstralithColors.mintEmerald,
      labelId: 'Batas aman belanja harian saya',
      labelEn: 'My safe daily spending limit',
      queryId: 'Berapa batas aman pengeluaran harian saya sampai akhir bulan?',
      queryEn: 'What is my safe daily spending limit until month end?',
    ),
    _PromptSuggestion(
      icon: AwesomeIcon.verify,
      color: AstralithColors.skyCyan,
      labelId: 'Tips hemat sesuai pola saya',
      labelEn: 'Personal saving tips for me',
      queryId: 'Kasih 3 tips hemat paling berdampak sesuai transaksi saya',
      queryEn: 'Give me 3 high-impact saving tips tailored to my transactions',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _activeSuggestions = _pickRandomSuggestions();
  }

  List<_PromptSuggestion> _pickRandomSuggestions({
    List<_PromptSuggestion> avoid = const [],
  }) {
    final avoidLabels = avoid.map((e) => e.labelId).toSet();
    final fresh = _suggestionPool
        .where((item) => !avoidLabels.contains(item.labelId))
        .toList();
    final source = fresh.length >= 3 ? fresh : List<_PromptSuggestion>.from(_suggestionPool);
    source.shuffle(_rng);
    return source.take(3).toList();
  }

  void _shuffleSuggestions() {
    AstralithHaptics.light();
    setState(() {
      _activeSuggestions = _pickRandomSuggestions(avoid: _activeSuggestions);
    });
  }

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
                            setState(() {
                              _activeSuggestions = _pickRandomSuggestions(
                                avoid: _activeSuggestions,
                              );
                            });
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

                                      // 3 Dynamic Random Suggestion Cards above Composer
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          top: 22,
                                          bottom: 10,
                                        ),
                                        child: Column(
                                          children: [
                                            Padding(
                                              padding: const EdgeInsets.only(
                                                left: 4,
                                                right: 2,
                                                bottom: 9,
                                              ),
                                              child: Row(
                                                children: [
                                                  Text(
                                                    isId
                                                        ? 'REKOMENDASI CHAT'
                                                        : 'SUGGESTED PROMPTS',
                                                    style: TextStyle(
                                                      color: Colors.white
                                                          .withOpacity(0.45),
                                                      fontSize: 10.5,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      letterSpacing: 1.2,
                                                    ),
                                                  ),
                                                  const Spacer(),
                                                  Material(
                                                    color: Colors.white
                                                        .withOpacity(0.06),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                      12,
                                                    ),
                                                    child: InkWell(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                        12,
                                                      ),
                                                      onTap:
                                                          _shuffleSuggestions,
                                                      child: Padding(
                                                        padding:
                                                            const EdgeInsets
                                                                .symmetric(
                                                          horizontal: 10,
                                                          vertical: 5,
                                                        ),
                                                        child: Row(
                                                          mainAxisSize:
                                                              MainAxisSize.min,
                                                          children: [
                                                            const AstralithIcon(
                                                              AwesomeIcon
                                                                  .repeat,
                                                              size: 12,
                                                              color: AstralithColors
                                                                  .solarYellow,
                                                            ),
                                                            const SizedBox(
                                                              width: 5,
                                                            ),
                                                            Text(
                                                              isId
                                                                  ? 'Acak'
                                                                  : 'Shuffle',
                                                              style:
                                                                  const TextStyle(
                                                                color: AstralithColors
                                                                    .pureWhite,
                                                                fontSize: 11,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w700,
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            for (int i = 0;
                                                i < _activeSuggestions.length;
                                                i++) ...[
                                              if (i > 0)
                                                const SizedBox(height: 9),
                                              _DarkSuggestionCard(
                                                icon: _activeSuggestions[i].icon,
                                                iconColor:
                                                    _activeSuggestions[i].color,
                                                label: isId
                                                    ? _activeSuggestions[i]
                                                        .labelId
                                                    : _activeSuggestions[i]
                                                        .labelEn,
                                                onTap: () {
                                                  final item =
                                                      _activeSuggestions[i];
                                                  if (item.isScanReceipt) {
                                                    _openScanReceipt(
                                                      appState
                                                          .user.languageCode,
                                                    );
                                                  } else {
                                                    _send(
                                                      isId
                                                          ? item.queryId
                                                          : item.queryEn,
                                                    );
                                                  }
                                                },
                                              ),
                                            ],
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
                                return _AnimatedThinkingRow(isId: isId);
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
                            Tooltip(
                              message: isId ? 'Kirim' : 'Send',
                              child: Material(
                                color: AstralithColors.solarYellow,
                                shape: const CircleBorder(),
                                child: InkWell(
                                  customBorder: const CircleBorder(),
                                  onTap: _isThinking ? null : () => _send(),
                                  child: const SizedBox(
                                    width: 36,
                                    height: 36,
                                    child: Center(
                                      child: CustomPaint(
                                        size: Size(17, 17),
                                        painter: _PaperPlaneSendPainter(
                                          color: AstralithColors.obsidianBg,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            )
                          else
                            Tooltip(
                              message:
                                  isId ? 'Perintah Cepat' : 'Quick Prompts',
                              child: Material(
                                color: AstralithColors.astralViolet
                                    .withOpacity(0.18),
                                shape: const CircleBorder(),
                                child: InkWell(
                                  customBorder: const CircleBorder(),
                                  onTap: () =>
                                      _openQuickPromptsSheet(isId: isId),
                                  child: Container(
                                    width: 36,
                                    height: 36,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: AstralithColors.astralViolet
                                            .withOpacity(0.38),
                                        width: 1,
                                      ),
                                    ),
                                    child: const Center(
                                      child: AstralithIcon(
                                        AwesomeIcon.sparkle,
                                        size: 17,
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

class _AnimatedThinkingRow extends StatefulWidget {
  const _AnimatedThinkingRow({required this.isId});

  final bool isId;

  @override
  State<_AnimatedThinkingRow> createState() => _AnimatedThinkingRowState();
}

class _AnimatedThinkingRowState extends State<_AnimatedThinkingRow>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  Timer? _phraseTimer;
  int _phraseIdx = 0;

  static const _phrasesId = [
    'Menganalisis keuanganmu',
    'Memeriksa saldo & pasar',
    'Merangkai insight terbaik',
  ];

  static const _phrasesEn = [
    'Analyzing your finances',
    'Checking balances & markets',
    'Crafting the best insight',
  ];

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat();
    _phraseTimer = Timer.periodic(const Duration(milliseconds: 2200), (_) {
      if (!mounted) return;
      setState(() => _phraseIdx = (_phraseIdx + 1) % _phrasesId.length);
    });
  }

  @override
  void dispose() {
    _phraseTimer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final phrases = widget.isId ? _phrasesId : _phrasesEn;
    final label = phrases[_phraseIdx % phrases.length];

    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Glowing orbiting cosmic halo around Astra AI emblem
          AnimatedBuilder(
            animation: _ctrl,
            builder: (context, child) {
              final pulse =
                  0.65 + 0.35 * math.sin(_ctrl.value * math.pi * 2);
              return SizedBox(
                width: 34,
                height: 34,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: AstralithColors.astralViolet
                                .withOpacity(0.28 * pulse),
                            blurRadius: 12,
                            spreadRadius: 1,
                          ),
                          BoxShadow(
                            color: AstralithColors.solarYellow
                                .withOpacity(0.18 * pulse),
                            blurRadius: 8,
                          ),
                        ],
                      ),
                    ),
                    Transform.rotate(
                      angle: _ctrl.value * math.pi * 2,
                      child: const CustomPaint(
                        size: Size(34, 34),
                        painter: _CosmicOrbitRingPainter(),
                      ),
                    ),
                    child!,
                  ],
                ),
              );
            },
            child: const _AstraLogoMark(size: 24, borderOpacity: 0.28),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: AnimatedBuilder(
              animation: _ctrl,
              builder: (context, _) {
                final t = _ctrl.value;
                const dotColors = [
                  AstralithColors.solarYellow,
                  AstralithColors.skyCyan,
                  AstralithColors.astralViolet,
                ];
                return Container(
                  padding: const EdgeInsets.fromLTRB(13, 10, 13, 9),
                  decoration: BoxDecoration(
                    color: const Color(0xFF161722),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: Color.lerp(
                        AstralithColors.astralViolet.withOpacity(0.26),
                        AstralithColors.solarYellow.withOpacity(0.30),
                        0.5 + 0.5 * math.sin(t * math.pi * 2),
                      )!,
                      width: 1,
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 320),
                              transitionBuilder: (child, anim) =>
                                  FadeTransition(opacity: anim, child: child),
                              child: Text(
                                label,
                                key: ValueKey(label),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AstralithColors.pureWhite,
                                  fontSize: 12.8,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 0.1,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 9),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: List.generate(3, (i) {
                              final phase =
                                  (t * math.pi * 2) - (i * 0.85);
                              final wave = math.sin(phase);
                              final dy = -3.2 * math.max(0.0, wave);
                              final scale =
                                  0.82 + 0.34 * math.max(0.0, wave);
                              final opacity =
                                  0.45 + 0.55 * (0.5 + 0.5 * wave);
                              return Padding(
                                padding: EdgeInsets.only(left: i == 0 ? 0 : 4),
                                child: Transform.translate(
                                  offset: Offset(0, dy),
                                  child: Transform.scale(
                                    scale: scale,
                                    child: Container(
                                      width: 5.5,
                                      height: 5.5,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: dotColors[i]
                                            .withOpacity(opacity),
                                        boxShadow: [
                                          BoxShadow(
                                            color: dotColors[i]
                                                .withOpacity(0.55 * opacity),
                                            blurRadius: 6,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ),
                        ],
                      ),
                      const SizedBox(height: 7),
                      // Fluid cosmic energy shimmer bar
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: SizedBox(
                          width: 148,
                          height: 2.5,
                          child: CustomPaint(
                            painter: _CosmicShimmerBarPainter(progress: t),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _CosmicOrbitRingPainter extends CustomPainter {
  const _CosmicOrbitRingPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..shader = const SweepGradient(
        colors: [
          Color(0x00FFE033),
          AstralithColors.solarYellow,
          AstralithColors.skyCyan,
          AstralithColors.astralViolet,
          Color(0x009B6BFF),
        ],
        stops: [0.0, 0.25, 0.55, 0.85, 1.0],
      ).createShader(rect);
    canvas.drawArc(
      rect.deflate(1.2),
      0,
      math.pi * 1.65,
      false,
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _CosmicOrbitRingPainter oldDelegate) => false;
}

class _CosmicShimmerBarPainter extends CustomPainter {
  const _CosmicShimmerBarPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final bgPaint = Paint()..color = Colors.white.withOpacity(0.08);
    canvas.drawRect(Offset.zero & size, bgPaint);

    final sweepX = -size.width * 0.5 + progress * (size.width * 2.0);
    final barRect = Rect.fromLTWH(
      sweepX - size.width * 0.35,
      0,
      size.width * 0.7,
      size.height,
    );
    final shimmerPaint = Paint()
      ..shader = const LinearGradient(
        colors: [
          Color(0x00FFE033),
          AstralithColors.solarYellow,
          AstralithColors.skyCyan,
          AstralithColors.astralViolet,
          Color(0x009B6BFF),
        ],
      ).createShader(barRect);
    canvas.drawRect(barRect, shimmerPaint);
  }

  @override
  bool shouldRepaint(covariant _CosmicShimmerBarPainter old) =>
      old.progress != progress;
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

class _PaperPlaneSendPainter extends CustomPainter {
  const _PaperPlaneSendPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    // Classic sleek paper-plane silhouette pointing upper-right
    final plane = Path()
      ..moveTo(w * 0.94, h * 0.08)
      ..lineTo(w * 0.06, h * 0.44)
      ..lineTo(w * 0.43, h * 0.58)
      ..lineTo(w * 0.80, h * 0.22)
      ..lineTo(w * 0.49, h * 0.64)
      ..lineTo(w * 0.63, h * 0.94)
      ..close();
    canvas.drawPath(plane, fill);
  }

  @override
  bool shouldRepaint(covariant _PaperPlaneSendPainter old) => old.color != color;
}
