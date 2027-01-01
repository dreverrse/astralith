import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui';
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
import '../../core/widgets/astralith_icon.dart';
import '../../core/widgets/wallet_brand_badge.dart';
import '../../data/models/transaction_record.dart';
import '../../data/models/wallet_card.dart';
import '../../services/astra_ai_engine.dart';
import '../../services/smart_quick_log_parser.dart';
import '../../state/astralith_providers.dart';
import '../scanner/in_app_receipt_camera_screen.dart';
import '../scanner/receipt_scanner_sheet.dart';
import 'widgets/astra_visual_cards.dart';

class AstraChatMessage {
  const AstraChatMessage({
    required this.id,
    required this.isUser,
    required this.text,
    required this.timestamp,
    this.pendingLog,
    this.visuals = const [],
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
  final List<AstraVisualCard> visuals;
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
      visuals: visuals,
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
        'visuals': visuals.map((v) => v.toMap()).toList(),
      };

  factory AstraChatMessage.fromMap(Map<String, dynamic> map) =>
      AstraChatMessage(
        id: (map['id'] as String?) ?? '',
        isUser: (map['isUser'] as bool?) ?? false,
        text: (map['text'] as String?) ?? '',
        timestamp: DateTime.tryParse((map['timestamp'] as String?) ?? '') ??
            DateTime.now(),
        logSaved: (map['logSaved'] as bool?) ?? false,
        visuals: ((map['visuals'] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(AstraVisualCard.fromMap)
            .toList(),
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

  void removeLastAssistantMessage() {
    if (state.messages.isEmpty || state.messages.last.isUser) return;
    state = state.copyWith(
      messages: state.messages.sublist(0, state.messages.length - 1),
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

  Future<void> resetAll() async {
    state = const AstraAiChatState();
    try {
      await _storage.delete(key: _storageKey);
    } catch (_) {}
  }
}

/// Reusable cleanly-framed Astra AI emblem (ultra-minimal pure black circle).
class _AstraLogoMark extends StatelessWidget {
  const _AstraLogoMark({
    required this.size,
    this.borderOpacity = 0.14,
  });

  final double size;
  final double borderOpacity;

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.black,
        border: Border.all(
          color: p.isDark
              ? Colors.white.withOpacity(borderOpacity)
              : Colors.black.withOpacity(0.12),
          width: 1.0,
        ),
      ),
      child: ClipOval(
        child: Image.asset(
          'assets/images/astra_ai_icon.jpg',
          fit: BoxFit.cover,
          filterQuality: FilterQuality.high,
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
  bool _userScrolledUp = false;
  String? _streamingMessageId;
  final Set<String> _savingMessageIds = {};
  late List<_PromptSuggestion> _activeSuggestions;
  late int _greetingIndex;

  static const List<String> _greetingPoolId = [
    'Mau cek apa hari ini, {name}?',
    'Halo {name}, dompet aman?',
    'Ada pengeluaran baru, {name}?',
    'Yuk rapihin keuangan, {name}.',
    'Cek saldo atau jajan dulu, {name}?',
    'Siap bantu atur uangmu, {name}.',
    'Mau hitung-hitung apa nih, {name}?',
    'Cek arus kas hari ini yuk, {name}.',
    'Ada struk yang mau di-scan, {name}?',
    'Fokus hemat atau investasi, {name}?',
    'Tanya apa aja soal uangmu, {name}.',
    'Gimana kabar tabunganmu, {name}?',
  ];

  static const List<String> _greetingPoolEn = [
    'What are we checking today, {name}?',
    'Hey {name}, how are the wallets looking?',
    'Any new expenses to log, {name}?',
    'Let\'s keep your money tidy, {name}.',
    'Ready to plan your next move, {name}?',
    'Ask anything about your finances, {name}.',
    'Got a receipt to scan today, {name}?',
    'Saving mode or investing today, {name}?',
    'Want a quick cashflow check, {name}?',
    'How are your goals coming along, {name}?',
  ];

  static const List<_PromptSuggestion> _suggestionPool = [
    _PromptSuggestion(
      icon: AwesomeIcon.scanReceipt,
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
      icon: AwesomeIcon.chartTrend,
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
      icon: AwesomeIcon.calendarBill,
      color: AstralithColors.mintEmerald,
      labelId: 'Cek tagihan rutin & hutang/piutang',
      labelEn: 'Check bills & debts status',
      queryId: 'Cek jadwal tagihan rutin serta status hutang dan piutang saya',
      queryEn: 'Check my recurring bills, debts, and receivables status',
    ),
    _PromptSuggestion(
      icon: AwesomeIcon.piggyBank,
      color: AstralithColors.solarYellow,
      labelId: 'Simulasi target nabung Rp 10 juta',
      labelEn: 'Simulate 10M savings target',
      queryId: 'Buatkan simulasi realistis untuk target tabungan Rp 10 juta',
      queryEn: 'Build a realistic savings plan to reach my next savings goal',
    ),
    _PromptSuggestion(
      icon: AwesomeIcon.dailyLimit,
      color: AstralithColors.astralViolet,
      labelId: 'Cek batas pengeluaran harian',
      labelEn: 'Check daily spending limit',
      queryId: 'Berapa pengeluaran saya hari ini dan sisa batas amannya?',
      queryEn: 'How much did I spend today and what is my safe daily limit?',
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
      icon: AwesomeIcon.tickCircle,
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
    _greetingIndex = _rng.nextInt(_greetingPoolId.length);
    _scrollCtrl.addListener(_onScrollChanged);
  }

  void _onScrollChanged() {
    if (!_scrollCtrl.hasClients) return;
    final pos = _scrollCtrl.position;
    // If user manually scrolls up > 110px from bottom, respect their scroll
    // and pause auto-follow so the screen never fights them or jumps around!
    final distFromBottom = pos.maxScrollExtent - pos.pixels;
    final scrolledUp = distFromBottom > 110;
    if (scrolledUp != _userScrolledUp) {
      _userScrolledUp = scrolledUp;
    }
  }

  int _pickNextGreetingIndex(int current) {
    final len = _greetingPoolId.length;
    if (len <= 1) return 0;
    int next = _rng.nextInt(len);
    if (next == current) next = (next + 1 + _rng.nextInt(len - 1)) % len;
    return next;
  }

  String _currentGreeting({required bool isId, required String firstName}) {
    final pool = isId ? _greetingPoolId : _greetingPoolEn;
    final template = pool[_greetingIndex % pool.length];
    return template.replaceAll('{name}', firstName);
  }

  List<_PromptSuggestion> _pickRandomSuggestions({
    List<_PromptSuggestion> avoid = const [],
  }) {
    final avoidLabels = avoid.map((e) => e.labelId).toSet();
    final fresh = _suggestionPool
        .where((item) => !avoidLabels.contains(item.labelId))
        .toList();
    final source = fresh.length >= 3
        ? fresh
        : List<_PromptSuggestion>.from(_suggestionPool);
    source.shuffle(_rng);
    return source.take(3).toList();
  }

  void _regenerateWelcome() {
    AstralithHaptics.light();
    setState(() {
      _greetingIndex = _pickNextGreetingIndex(_greetingIndex);
      _activeSuggestions = _pickRandomSuggestions(avoid: _activeSuggestions);
    });
  }

  Future<void> _regenerateLastReply() async {
    if (_isThinking) return;
    final appState = ref.read(astralithProvider).valueOrNull;
    if (appState == null) return;

    final chatState = ref.read(astraAiChatProvider);
    final msgs = chatState.messages;
    if (msgs.isEmpty) return;

    // Find the last user message that triggered the latest assistant reply
    int lastUserIdx = -1;
    for (int i = msgs.length - 1; i >= 0; i--) {
      if (msgs[i].isUser) {
        lastUserIdx = i;
        break;
      }
    }
    if (lastUserIdx < 0) return;

    final lastUserText = msgs[lastUserIdx].text;
    final priorHistory = msgs
        .take(lastUserIdx)
        .map((m) => AstraConversationTurn(isUser: m.isUser, text: m.text))
        .toList();

    AstralithHaptics.light();
    final chatNotifier = ref.read(astraAiChatProvider.notifier);
    if (!msgs.last.isUser) {
      chatNotifier.removeLastAssistantMessage();
    }

    setState(() {
      _isThinking = true;
      _userScrolledUp = false;
    });
    _scrollToBottom(force: true);

    final holdings = ref.read(portfolioProvider);
    final marketSnap = ref.read(marketTickerProvider).snapshot;
    final privacy = ref.read(privacyModeProvider);
    final (standaloneEmergency, totalEmergency) = _emergencyTotals(appState);

    final reply = await AstraAiEngine.respondWithOpenRouter(
      userMessage: lastUserText,
      history: priorHistory,
      state: appState,
      holdings: holdings,
      marketSnapshot: marketSnap,
      standaloneEmergencyDisplay: standaloneEmergency,
      totalEmergencyDisplay: totalEmergency,
      privacyMode: privacy,
    );

    if (!mounted) return;
    final aiMsgId = 'ai_${DateTime.now().microsecondsSinceEpoch}';
    chatNotifier.addMessage(
      AstraChatMessage(
        id: aiMsgId,
        isUser: false,
        text: reply.text,
        timestamp: DateTime.now(),
        pendingLog: reply.pendingLog,
        visuals: reply.visuals,
        followUpPrompts: reply.followUpPrompts,
      ),
    );
    setState(() {
      _isThinking = false;
      _streamingMessageId = aiMsgId;
    });
    _scrollToBottom();
  }

  @override
  void dispose() {
    _scrollCtrl.removeListener(_onScrollChanged);
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  /// Rock-solid scroll-to-bottom without ANY overshoot (+160 bounce bug eliminated!).
  /// Never scrolls past maxScrollExtent, never bounces short conversations, and
  /// respects the user if they manually scrolled up to read earlier messages.
  void _scrollToBottom({bool force = false, bool instant = false}) {
    if (!force && _userScrolledUp) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollCtrl.hasClients) return;
      final pos = _scrollCtrl.position;
      final target = pos.maxScrollExtent;
      if (target <= 0) return;
      if ((target - pos.pixels).abs() < 2) return;
      if (instant) {
        _scrollCtrl.jumpTo(target);
      } else {
        _scrollCtrl.animateTo(
          target,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
        );
      }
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

  (double standaloneDisplay, double totalDisplay) _emergencyTotals(
    AstralithState appState,
  ) {
    final cfg = ref.read(emergencyFundProvider);
    final linkedCard =
        cfg.isLinkedToWallet ? appState.cardsById[cfg.linkedCardId!] : null;
    final standalone = cfg.standaloneBalanceInCurrency(
      appState.displayCurrency,
      hasActiveLinkedCard: linkedCard != null,
    );
    final total = linkedCard != null
        ? CurrencyFormatter.convert(
            amount: linkedCard.balance,
            fromCurrency: linkedCard.currency,
            toCurrency: appState.displayCurrency,
          )
        : standalone;
    return (standalone, total);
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
    setState(() {
      _isThinking = true;
      _userScrolledUp = false;
    });
    _scrollToBottom(force: true);

    final holdings = ref.read(portfolioProvider);
    final marketSnap = ref.read(marketTickerProvider).snapshot;
    final privacy = ref.read(privacyModeProvider);
    final (standaloneEmergency, totalEmergency) = _emergencyTotals(appState);

    final reply = await AstraAiEngine.respondWithOpenRouter(
      userMessage: text,
      history: priorHistory,
      state: appState,
      holdings: holdings,
      marketSnapshot: marketSnap,
      standaloneEmergencyDisplay: standaloneEmergency,
      totalEmergencyDisplay: totalEmergency,
      privacyMode: privacy,
    );

    if (!mounted) return;
    final aiMsgId = 'ai_${DateTime.now().microsecondsSinceEpoch}';
    chatNotifier.addMessage(
      AstraChatMessage(
        id: aiMsgId,
        isUser: false,
        text: reply.text,
        timestamp: DateTime.now(),
        pendingLog: reply.pendingLog,
        visuals: reply.visuals,
        followUpPrompts: reply.followUpPrompts,
      ),
    );

    setState(() {
      _isThinking = false;
      _streamingMessageId = aiMsgId;
    });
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
    final savedMsgId = 'ai_saved_${DateTime.now().microsecondsSinceEpoch}';
    ref.read(astraAiChatProvider.notifier).addMessage(
          AstraChatMessage(
            id: savedMsgId,
            isUser: false,
            text: isId
                ? 'Tersimpan! **${log.merchantName}** (${CurrencyFormatter.formatInline(log.amount, currency: appState.displayCurrency, languageCode: appState.user.languageCode)}) sudah dicatat ke **${effectiveCard.label}**.'
                : 'Saved! **${log.merchantName}** (${CurrencyFormatter.formatInline(log.amount, currency: appState.displayCurrency, languageCode: appState.user.languageCode)}) has been recorded to **${effectiveCard.label}**.',
            timestamp: DateTime.now(),
            followUpPrompts: isId
                ? const ['Ringkasan bulan ini', 'Batas harian saya']
                : const ['Monthly summary', 'My daily limit'],
          ),
        );
    setState(() => _streamingMessageId = savedMsgId);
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
              icon: AwesomeIcon.chartTrend,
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
              icon: AwesomeIcon.dailyLimit,
              color: AstralithColors.mintEmerald,
              label: 'Cek batas harian & tips hemat',
              query: 'Berapa sisa batas pengeluaran harian aman saya bulan ini?',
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
              icon: AwesomeIcon.chartTrend,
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
              icon: AwesomeIcon.dailyLimit,
              color: AstralithColors.mintEmerald,
              label: 'Check safe daily spending limit',
              query: 'What is my safe daily spending limit for this month?',
            ),
          ];

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      useSafeArea: true,
      builder: (ctx) {
        final p = AstralithPalette.of(ctx);
        return Container(
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(top: BorderSide(color: p.border)),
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
                        color: p.borderStrong,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    isId ? 'Perintah Cepat' : 'Quick Prompts',
                    style: TextStyle(
                      color: p.ink,
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ...prompts.map(
                    (pr) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _DarkSuggestionCard(
                        icon: pr.icon,
                        iconColor: pr.color,
                        label: pr.label,
                        onTap: () {
                          Navigator.of(ctx).pop();
                          _send(pr.query);
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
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
          final p = AstralithPalette.of(context);
          final history = sheetRef.watch(astraAiChatProvider).history;
          return Container(
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(28)),
              border: Border(top: BorderSide(color: p.border)),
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
                        color: p.borderStrong,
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
                          style: TextStyle(
                            color: p.ink,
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
                        style: TextStyle(
                          color: p.inkSecondary,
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
                            color: p.surfaceElevated,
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
                                  border: Border.all(color: p.border),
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
                                            style: TextStyle(
                                              color: p.ink,
                                              fontSize: 14,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${sess.messages.length} ${isId ? 'pesan' : 'messages'} · ${DateFormat('dd MMM, HH:mm').format(sess.updatedAt)}',
                                            style: TextStyle(
                                              color: p.inkSecondary,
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
    final p = AstralithPalette.of(context);
    final appState = ref.watch(astralithProvider).valueOrNull;
    final chatState = ref.watch(astraAiChatProvider);
    final messages = chatState.messages;

    if (appState == null) {
      return Scaffold(
        backgroundColor: p.bg,
        body: const Center(
          child: CircularProgressIndicator(color: AstralithColors.solarYellow),
        ),
      );
    }

    final isId = appState.user.languageCode == 'id';
    final firstName = appState.user.name.trim().split(' ').first;
    final hasText = _inputCtrl.text.trim().isNotEmpty;
    final headerTitle = messages.isEmpty
        ? 'Astra AI'
        : (chatState.activeTitle ?? 'Astra AI');
    final greetingText = _currentGreeting(isId: isId, firstName: firstName);

    final glassBarGradient = p.isDark
        ? const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xA61A1A20), Color(0xC00D0D11)],
          )
        : const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xD2FFFFFF), Color(0xB8F1F2F6)],
          );
    final glassBorderColor = p.isDark
        ? Colors.white.withOpacity(0.15)
        : Colors.black.withOpacity(0.08);
    final glassShadow = [
      BoxShadow(
        color: p.isDark
            ? const Color(0x88000000)
            : const Color(0x1B000000),
        blurRadius: 24,
        offset: const Offset(0, 8),
      ),
    ];

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: p.isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: p.bg,
        resizeToAvoidBottomInset: true,
        body: SafeArea(
          child: Stack(
            children: [
              // 1. Scrollable Welcome OR Active Chat (flows smoothly behind blurred top & bottom glass bars)
              Positioned.fill(
                child: messages.isEmpty && !_isThinking
                    ? LayoutBuilder(
                        builder: (context, constraints) {
                          return SingleChildScrollView(
                            physics: const BouncingScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(22, 68, 22, 82),
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                minHeight: math.max(
                                  0,
                                  constraints.maxHeight - 150,
                                ),
                              ),
                              child: Column(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const SizedBox(height: 16),

                                  // Ultra-Clean Hero: New Logo + Dynamic Random Greeting
                                  Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const _AstraLogoMark(
                                        size: 56,
                                        borderOpacity: 0.16,
                                      ),
                                      const SizedBox(height: 20),
                                      AnimatedSwitcher(
                                        duration:
                                            const Duration(milliseconds: 260),
                                        transitionBuilder: (child, anim) =>
                                            FadeTransition(
                                          opacity: anim,
                                          child: SlideTransition(
                                            position: Tween<Offset>(
                                              begin: const Offset(0, 0.08),
                                              end: Offset.zero,
                                            ).animate(
                                              CurvedAnimation(
                                                parent: anim,
                                                curve: Curves.easeOutCubic,
                                              ),
                                            ),
                                            child: child,
                                          ),
                                        ),
                                        child: Text(
                                          greetingText,
                                          key: ValueKey(greetingText),
                                          textAlign: TextAlign.center,
                                          style: AstralithTheme.displayStyle(
                                            color: p.ink,
                                            fontSize: 25,
                                            fontWeight: FontWeight.w700,
                                            height: 1.24,
                                            letterSpacing: -0.7,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      GestureDetector(
                                        onTap: _regenerateWelcome,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 6,
                                          ),
                                          decoration: BoxDecoration(
                                            color: p.surface,
                                            borderRadius:
                                                BorderRadius.circular(18),
                                            border: Border.all(color: p.border),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              AstralithIcon(
                                                AwesomeIcon.repeat,
                                                size: 12.5,
                                                color: p.inkSecondary,
                                              ),
                                              const SizedBox(width: 6),
                                              Text(
                                                isId
                                                    ? 'Sapaan & ide lain'
                                                    : 'Refresh ideas',
                                                style: TextStyle(
                                                  color: p.inkSecondary,
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),

                                  // Clean Minimal Prompt Chips above Composer
                                  Padding(
                                    padding: const EdgeInsets.only(
                                      top: 24,
                                      bottom: 6,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        for (int i = 0;
                                            i < _activeSuggestions.length;
                                            i++) ...[
                                          if (i > 0) const SizedBox(height: 8),
                                          _DarkSuggestionCard(
                                            icon: _activeSuggestions[i].icon,
                                            iconColor:
                                                _activeSuggestions[i].color,
                                            label: isId
                                                ? _activeSuggestions[i].labelId
                                                : _activeSuggestions[i].labelEn,
                                            onTap: () {
                                              final item =
                                                  _activeSuggestions[i];
                                              if (item.isScanReceipt) {
                                                _openScanReceipt(
                                                  appState.user.languageCode,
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
                        physics: const ClampingScrollPhysics(),
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        padding: const EdgeInsets.fromLTRB(18, 72, 18, 96),
                        itemCount: messages.length + (_isThinking ? 1 : 0),
                        itemBuilder: (context, idx) {
                          if (_isThinking && idx == messages.length) {
                            return _AnimatedThinkingRow(isId: isId);
                          }
                          final msg = messages[idx];
                          final isLast = idx == messages.length - 1;
                          final shouldStream =
                              !msg.isUser && msg.id == _streamingMessageId;
                          return _DarkChatMessageRow(
                            key: ValueKey(msg.id),
                            message: msg,
                            appState: appState,
                            isLastMessage: isLast,
                            isSaving: _savingMessageIds.contains(msg.id),
                            animateStream: shouldStream,
                            onStreamTick: () => _scrollToBottom(instant: true),
                            onStreamCompleted: () {
                              if (mounted && _streamingMessageId == msg.id) {
                                setState(() => _streamingMessageId = null);
                                _scrollToBottom();
                              }
                            },
                            userBubbleColor: p.pillActiveBg,
                            onTapPrompt: (pr) => _send(pr),
                            onRegenerate: (isLast && !msg.isUser && !_isThinking)
                                ? _regenerateLastReply
                                : null,
                            onCopy: !msg.isUser
                                ? () {
                                    AstralithHaptics.light();
                                    Clipboard.setData(
                                      ClipboardData(text: msg.text),
                                    );
                                    ScaffoldMessenger.of(context)
                                      ..hideCurrentSnackBar()
                                      ..showSnackBar(
                                        SnackBar(
                                          behavior: SnackBarBehavior.floating,
                                          duration:
                                              const Duration(milliseconds: 1400),
                                          content: Text(
                                            isId
                                                ? 'Jawaban disalin'
                                                : 'Copied to clipboard',
                                          ),
                                        ),
                                      );
                                  }
                                : null,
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

              // 2. Floating Adaptive Blur Glassmorph Top Navigation Bar
              Positioned(
                top: 8,
                left: 14,
                right: 14,
                child: RepaintBoundary(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(28),
                      boxShadow: glassShadow,
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(28),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                        child: Container(
                          height: 52,
                          padding: const EdgeInsets.symmetric(horizontal: 7),
                          decoration: BoxDecoration(
                            gradient: glassBarGradient,
                            borderRadius: BorderRadius.circular(28),
                            border: Border.all(
                              color: glassBorderColor,
                              width: 1.0,
                            ),
                          ),
                          child: Row(
                            children: [
                              _DarkCircleIconButton(
                                tooltip: isId ? 'Kembali' : 'Back',
                                onTap: () {
                                  AstralithHaptics.light();
                                  Navigator.of(context).pop();
                                },
                                child: AstralithIcon(
                                  AwesomeIcon.arrowLeft,
                                  size: 18,
                                  color: p.ink,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  headerTitle,
                                  textAlign: TextAlign.center,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AstralithTheme.displayStyle(
                                    color: p.ink,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.3,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              _DarkCircleIconButton(
                                tooltip: isId ? 'Chat Baru' : 'New Chat',
                                onTap: () {
                                  AstralithHaptics.light();
                                  ref
                                      .read(astraAiChatProvider.notifier)
                                      .startNewChat(isId: isId);
                                  setState(() {
                                    _greetingIndex =
                                        _pickNextGreetingIndex(_greetingIndex);
                                    _activeSuggestions = _pickRandomSuggestions(
                                      avoid: _activeSuggestions,
                                    );
                                  });
                                },
                                child: AstralithIcon(
                                  AwesomeIcon.chatNew,
                                  size: 17,
                                  color: p.ink,
                                ),
                              ),
                              const SizedBox(width: 6),
                              _DarkCircleIconButton(
                                tooltip: isId ? 'Riwayat Chat' : 'Chat History',
                                onTap: () => _openHistorySheet(isId: isId),
                                child: AstralithIcon(
                                  AwesomeIcon.historyClock,
                                  size: 17.5,
                                  color: p.ink,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              // 3. Floating Adaptive Blur Glassmorph Composer Pill Bar
              Positioned(
                left: 14,
                right: 14,
                bottom: 12,
                child: RepaintBoundary(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(28),
                      boxShadow: glassShadow,
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(28),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                        child: Container(
                          height: 54,
                          decoration: BoxDecoration(
                            gradient: glassBarGradient,
                            borderRadius: BorderRadius.circular(28),
                            border: Border.all(
                              color: glassBorderColor,
                              width: 1.0,
                            ),
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 7),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              // Scan Struk button (glass neutral circle)
                              Tooltip(
                                message: isId ? 'Scan Struk' : 'Scan Receipt',
                                child: Material(
                                  color: p.isDark
                                      ? Colors.white.withOpacity(0.10)
                                      : Colors.black.withOpacity(0.06),
                                  shape: const CircleBorder(),
                                  child: InkWell(
                                    customBorder: const CircleBorder(),
                                    onTap: () => _openScanReceipt(
                                      appState.user.languageCode,
                                    ),
                                    child: SizedBox(
                                      width: 38,
                                      height: 38,
                                      child: Center(
                                        child: AstralithIcon(
                                          AwesomeIcon.scanReceipt,
                                          size: 18,
                                          color: p.ink,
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
                                  style: TextStyle(
                                    color: p.ink,
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                  decoration: InputDecoration(
                                    hintText: isId
                                        ? 'Tanya Astra AI...'
                                        : 'Ask Astra AI...',
                                    hintMaxLines: 1,
                                    hintStyle: TextStyle(
                                      color: p.inkTertiary,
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
                              // Monogram-inspired (1537470026) morphing Quick Prompts <-> Send pill
                              AnimatedSwitcher(
                                duration: const Duration(milliseconds: 220),
                                switchInCurve: Curves.easeOutBack,
                                switchOutCurve: Curves.easeInCubic,
                                transitionBuilder: (child, anim) =>
                                    ScaleTransition(
                                  scale: Tween<double>(begin: 0.72, end: 1.0)
                                      .animate(anim),
                                  child: FadeTransition(
                                    opacity: anim,
                                    child: child,
                                  ),
                                ),
                                child: hasText
                                    ? Tooltip(
                                        key: const ValueKey('astra_send_btn'),
                                        message: isId ? 'Kirim' : 'Send',
                                        child: Material(
                                          color: p.pillActiveBg,
                                          shape: const CircleBorder(),
                                          child: InkWell(
                                            customBorder: const CircleBorder(),
                                            onTap: _isThinking
                                                ? null
                                                : () => _send(),
                                            child: SizedBox(
                                              width: 38,
                                              height: 38,
                                              child: Center(
                                                child: AstralithIcon(
                                                  AwesomeIcon.arrowUp,
                                                  size: 18,
                                                  color: p.pillActiveInk,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      )
                                    : Tooltip(
                                        key: const ValueKey('astra_prompt_btn'),
                                        message: isId
                                            ? 'Perintah Cepat'
                                            : 'Quick Prompts',
                                        child: Material(
                                          color: p.isDark
                                              ? Colors.white.withOpacity(0.10)
                                              : Colors.black.withOpacity(0.06),
                                          shape: const CircleBorder(),
                                          child: InkWell(
                                            customBorder: const CircleBorder(),
                                            onTap: () => _openQuickPromptsSheet(
                                              isId: isId,
                                            ),
                                            child: SizedBox(
                                              width: 38,
                                              height: 38,
                                              child: Center(
                                                child: AstralithIcon(
                                                  AwesomeIcon.sparkle,
                                                  size: 17,
                                                  color: p.inkSecondary,
                                                ),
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
                    ),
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

class _DarkCircleIconButton extends StatelessWidget {
  const _DarkCircleIconButton({
    required this.onTap,
    required this.child,
    this.tooltip,
  });

  final VoidCallback onTap;
  final Widget child;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    final btn = Material(
      color: p.isDark
          ? Colors.white.withOpacity(0.09)
          : Colors.black.withOpacity(0.05),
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
    if (tooltip == null) return btn;
    return Tooltip(message: tooltip!, child: btn);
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
    final p = AstralithPalette.of(context);
    return Material(
      color: p.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          height: 46,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: p.border, width: 1),
          ),
          child: Row(
            children: [
              AstralithIcon(icon, size: 17, color: iconColor),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: p.ink,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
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
      duration: const Duration(milliseconds: 1600),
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
    final p = AstralithPalette.of(context);
    final phrases = widget.isId ? _phrasesId : _phrasesEn;
    final label = phrases[_phraseIdx % phrases.length];

    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const _AstraLogoMark(size: 26, borderOpacity: 0.18),
          const SizedBox(width: 10),
          Flexible(
            child: AnimatedBuilder(
              animation: _ctrl,
              builder: (context, _) {
                final t = _ctrl.value;
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: p.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 260),
                          transitionBuilder: (child, anim) =>
                              FadeTransition(opacity: anim, child: child),
                          child: Text(
                            label,
                            key: ValueKey(label),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: p.inkSecondary,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: List.generate(3, (i) {
                          final wave =
                              math.sin((t * math.pi * 2) - (i * 0.85));
                          final dy = -2.5 * math.max(0.0, wave);
                          final opacity = 0.32 + 0.68 * (0.5 + 0.5 * wave);
                          return Padding(
                            padding: EdgeInsets.only(left: i == 0 ? 0 : 4),
                            child: Transform.translate(
                              offset: Offset(0, dy),
                              child: Container(
                                width: 5,
                                height: 5,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: p.ink.withOpacity(opacity),
                                ),
                              ),
                            ),
                          );
                        }),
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

class _DarkChatMessageRow extends StatefulWidget {
  const _DarkChatMessageRow({
    super.key,
    required this.message,
    required this.appState,
    required this.isLastMessage,
    required this.isSaving,
    required this.userBubbleColor,
    required this.onTapPrompt,
    required this.onToggleLogType,
    required this.onCycleWallet,
    required this.onConfirmLog,
    this.animateStream = false,
    this.onStreamTick,
    this.onStreamCompleted,
    this.onRegenerate,
    this.onCopy,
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
  final bool animateStream;
  final VoidCallback? onStreamTick;
  final VoidCallback? onStreamCompleted;
  final VoidCallback? onRegenerate;
  final VoidCallback? onCopy;

  @override
  State<_DarkChatMessageRow> createState() => _DarkChatMessageRowState();
}

class _DarkChatMessageRowState extends State<_DarkChatMessageRow>
    with SingleTickerProviderStateMixin {
  Timer? _streamTimer;
  late int _visibleChars;
  late bool _streamDone;
  late final AnimationController _enterCtrl;
  late final Animation<double> _enterFade;
  late final Animation<Offset> _enterSlide;

  @override
  void initState() {
    super.initState();
    _enterCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    );
    _enterFade = CurvedAnimation(parent: _enterCtrl, curve: Curves.easeOut);
    _enterSlide = Tween<Offset>(
      begin: const Offset(0, 0.04),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _enterCtrl, curve: Curves.easeOutCubic));
    _enterCtrl.forward();

    final fullLen = widget.message.text.length;
    if (widget.animateStream && !widget.message.isUser && fullLen > 0) {
      _visibleChars = 0;
      _streamDone = false;
      _startStreaming();
    } else {
      _visibleChars = fullLen;
      _streamDone = true;
    }
  }

  void _startStreaming() {
    final text = widget.message.text;
    final fullLen = text.length;
    // Dynamic ChatGPT/Claude-like cadence: short replies ~0.6-1.2s, long replies ~2.2-2.8s
    final step = math.max(3, (fullLen / 95).ceil());
    _streamTimer = Timer.periodic(const Duration(milliseconds: 20), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      int next = math.min(fullLen, _visibleChars + step);
      // Snap cleanly to word boundary when nearby so words glide smoothly without chopping
      if (next < fullLen) {
        final nextSpace = text.indexOf(' ', next);
        if (nextSpace != -1 && nextSpace - next <= 5) {
          next = nextSpace + 1;
        }
      }
      setState(() {
        _visibleChars = next;
        if (_visibleChars >= fullLen) {
          _streamDone = true;
          timer.cancel();
        }
      });
      widget.onStreamTick?.call();
      if (_streamDone) {
        widget.onStreamCompleted?.call();
      }
    });
  }

  void _finishStreamingNow() {
    if (_streamDone) return;
    _streamTimer?.cancel();
    setState(() {
      _visibleChars = widget.message.text.length;
      _streamDone = true;
    });
    widget.onStreamCompleted?.call();
  }

  @override
  void dispose() {
    _streamTimer?.cancel();
    _enterCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    final message = widget.message;
    final isId = widget.appState.user.languageCode == 'id';
    final isUser = message.isUser;
    final maxBubbleW = MediaQuery.sizeOf(context).width * 0.82;

    if (isUser) {
      return FadeTransition(
        opacity: _enterFade,
        child: SlideTransition(
          position: _enterSlide,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child: Align(
              alignment: Alignment.centerRight,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxBubbleW),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 15,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: widget.userBubbleColor,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(20),
                      topRight: Radius.circular(20),
                      bottomLeft: Radius.circular(20),
                      bottomRight: Radius.circular(6),
                    ),
                  ),
                  child: Text(
                    message.text,
                    style: TextStyle(
                      color: p.pillActiveInk,
                      fontSize: 14.3,
                      height: 1.44,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    final displayText = _streamDone
        ? message.text
        : message.text.substring(
            0,
            _visibleChars.clamp(0, message.text.length),
          );

    return FadeTransition(
      opacity: _enterFade,
      child: SlideTransition(
        position: _enterSlide,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Editorial ChatGPT/Claude-style assistant header (full width for body & charts!)
              Row(
                children: [
                  const _AstraLogoMark(size: 22, borderOpacity: 0.16),
                  const SizedBox(width: 8),
                  Text(
                    'Astra AI',
                    style: AstralithTheme.displayStyle(
                      color: p.ink,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.1,
                    ),
                  ),
                  if (!_streamDone) ...[
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: _finishStreamingNow,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: p.surfaceElevated,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: p.border),
                        ),
                        child: Text(
                          isId ? 'Tampilkan semua' : 'Show all',
                          style: TextStyle(
                            color: p.inkSecondary,
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),

              // Editorial Markdown Answer Body
              GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _streamDone ? null : _finishStreamingNow,
                child: _EditorialMarkdownBody(
                  text: displayText,
                  showCursor: !_streamDone,
                ),
              ),

              // Smooth staggered reveal for Visual Charts, Quick Log, Actions & Follow-ups
              AnimatedOpacity(
                opacity: _streamDone ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeOutCubic,
                child: _streamDone
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (message.visuals.isNotEmpty) ...[
                            const SizedBox(height: 14),
                            AstraVisualCardList(visuals: message.visuals),
                          ],
                          if (message.pendingLog != null) ...[
                            const SizedBox(height: 14),
                            _InlineDarkQuickLogCard(
                              message: message,
                              appState: widget.appState,
                              isSaving: widget.isSaving,
                              onToggleType: widget.onToggleLogType,
                              onCycleWallet: widget.onCycleWallet,
                              onConfirm: widget.onConfirmLog,
                            ),
                          ],
                          if (widget.onCopy != null ||
                              widget.onRegenerate != null) ...[
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                if (widget.onRegenerate != null)
                                  _MessageActionPill(
                                    icon: AwesomeIcon.repeat,
                                    label: isId ? 'Ulangi' : 'Regenerate',
                                    palette: p,
                                    onTap: widget.onRegenerate!,
                                  ),
                                if (widget.onRegenerate != null &&
                                    widget.onCopy != null)
                                  const SizedBox(width: 8),
                                if (widget.onCopy != null)
                                  _MessageActionPill(
                                    icon: AwesomeIcon.copyText,
                                    label: isId ? 'Salin' : 'Copy',
                                    palette: p,
                                    onTap: widget.onCopy!,
                                  ),
                              ],
                            ),
                          ],
                          if (widget.isLastMessage &&
                              message.followUpPrompts.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: message.followUpPrompts.map((prompt) {
                                return Material(
                                  color: p.surface,
                                  borderRadius: BorderRadius.circular(18),
                                  clipBehavior: Clip.antiAlias,
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(18),
                                    onTap: () => widget.onTapPrompt(prompt),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 7.5,
                                      ),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(18),
                                        border: Border.all(color: p.border),
                                      ),
                                      child: Text(
                                        prompt,
                                        style: TextStyle(
                                          color: p.ink,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                        ],
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MessageActionPill extends StatelessWidget {
  const _MessageActionPill({
    required this.icon,
    required this.label,
    required this.palette,
    required this.onTap,
  });

  final AwesomeIcon icon;
  final String label;
  final AstralithPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AstralithIcon(icon, size: 13.5, color: palette.inkSecondary),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  color: palette.inkSecondary,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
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
    final p = AstralithPalette.of(context);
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
        color: p.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: (message.logSaved
                  ? AstralithColors.vibrantGreen
                  : AstralithColors.solarYellowDeep)
              .withOpacity(0.40),
        ),
        boxShadow: p.cardShadow,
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
                          ? p.positiveGreen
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
                  style: TextStyle(
                    color: p.inkSecondary,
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
                      color: isIncome ? p.positiveGreen : p.ink,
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
                  style: TextStyle(
                    color: p.ink,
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
                        color: p.surfaceElevated,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: p.border),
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
                              style: TextStyle(
                                color: p.ink,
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
                  AstralithIcon(
                    AwesomeIcon.tickCircle,
                    size: 16,
                    color: p.positiveGreen,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    isId ? 'Transaksi Tersimpan' : 'Transaction Saved',
                    style: TextStyle(
                      color: p.positiveGreen,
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

/// Editorial Markdown Renderer inspired by ChatGPT & Claude:
/// Supports headings (#/##/###), aligned bullet & numbered lists, dividers (---),
/// inline **bold**, *italic*, `inline code/amount` pills, and a soft streaming cursor.
class _EditorialMarkdownBody extends StatelessWidget {
  const _EditorialMarkdownBody({
    required this.text,
    this.showCursor = false,
  });

  final String text;
  final bool showCursor;

  List<InlineSpan> _parseInline(
    String raw,
    AstralithPalette p, {
    bool isHeading = false,
  }) {
    final spans = <InlineSpan>[];
    final pattern = RegExp(r'\*\*([^*]+)\*\*|`([^`]+)`|\*([^*]+)\*');
    int last = 0;
    for (final m in pattern.allMatches(raw)) {
      if (m.start > last) {
        spans.add(TextSpan(text: raw.substring(last, m.start)));
      }
      if (m.group(1) != null) {
        spans.add(
          TextSpan(
            text: m.group(1),
            style: TextStyle(
              color: isHeading
                  ? p.ink
                  : (p.isDark ? AstralithColors.solarYellow : p.ink),
              fontWeight: FontWeight.w700,
            ),
          ),
        );
      } else if (m.group(2) != null) {
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 2),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
              decoration: BoxDecoration(
                color: p.surfaceElevated,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: p.border),
              ),
              child: Text(
                m.group(2)!,
                style: AstralithTheme.numericStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: p.ink,
                ),
              ),
            ),
          ),
        );
      } else if (m.group(3) != null) {
        spans.add(
          TextSpan(
            text: m.group(3),
            style: TextStyle(
              color: p.inkSecondary,
              fontStyle: FontStyle.italic,
            ),
          ),
        );
      }
      last = m.end;
    }
    if (last < raw.length) {
      spans.add(TextSpan(text: raw.substring(last)));
    }
    return spans;
  }

  WidgetSpan _cursorSpan(AstralithPalette p) {
    return WidgetSpan(
      alignment: PlaceholderAlignment.middle,
      child: Container(
        width: 7,
        height: 15,
        margin: const EdgeInsets.only(left: 3),
        decoration: BoxDecoration(
          color: p.isDark ? AstralithColors.solarYellow : p.ink,
          borderRadius: BorderRadius.circular(3.5),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    final rawLines = text.split('\n');
    final baseStyle = TextStyle(
      color: p.ink,
      fontSize: 14.6,
      height: 1.58,
      fontWeight: FontWeight.w400,
      letterSpacing: -0.05,
    );

    final blocks = <Widget>[];
    final headingRe = RegExp(r'^(#{1,3})\s+(.+)$');
    final bulletRe = RegExp(r'^\s*(?:[-•*]|\u2022)\s+(.+)$');
    final numberedRe = RegExp(r'^\s*(\d+)[.)]\s+(.+)$');
    final dividerRe = RegExp(r'^\s*[-—_]{3,}\s*$');

    // Identify last non-empty line index so cursor attaches cleanly at end of stream
    int lastContentLine = rawLines.length - 1;
    while (lastContentLine > 0 && rawLines[lastContentLine].trim().isEmpty) {
      lastContentLine--;
    }

    for (int i = 0; i < rawLines.length; i++) {
      final line = rawLines[i];
      final trimmed = line.trim();
      final isCursorLine = showCursor && i == lastContentLine;

      if (trimmed.isEmpty) {
        if (blocks.isNotEmpty) {
          blocks.add(const SizedBox(height: 8));
        }
        continue;
      }

      if (dividerRe.hasMatch(trimmed)) {
        blocks.add(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Divider(height: 1, color: p.divider),
          ),
        );
        continue;
      }

      final hMatch = headingRe.firstMatch(trimmed);
      if (hMatch != null) {
        final level = hMatch.group(1)!.length;
        final title = hMatch.group(2)!.trim();
        final spans = _parseInline(title, p, isHeading: true);
        if (isCursorLine) spans.add(_cursorSpan(p));
        blocks.add(
          Padding(
            padding: EdgeInsets.only(
              top: blocks.isEmpty ? 0 : 10,
              bottom: 4,
            ),
            child: RichText(
              text: TextSpan(
                style: AstralithTheme.displayStyle(
                  color: p.ink,
                  fontSize: level == 1 ? 17.5 : (level == 2 ? 16 : 15),
                  fontWeight: FontWeight.w700,
                  height: 1.35,
                  letterSpacing: -0.25,
                ),
                children: spans,
              ),
            ),
          ),
        );
        continue;
      }

      final bMatch = bulletRe.firstMatch(line);
      if (bMatch != null) {
        final body = bMatch.group(1)!.trim();
        final spans = _parseInline(body, p);
        if (isCursorLine) spans.add(_cursorSpan(p));
        blocks.add(
          Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 4, left: 2),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 9, right: 9),
                  child: Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      color: p.isDark
                          ? AstralithColors.solarYellow.withOpacity(0.85)
                          : p.inkSecondary,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                Expanded(
                  child: RichText(
                    text: TextSpan(style: baseStyle, children: spans),
                  ),
                ),
              ],
            ),
          ),
        );
        continue;
      }

      final nMatch = numberedRe.firstMatch(line);
      if (nMatch != null) {
        final numStr = nMatch.group(1)!;
        final body = nMatch.group(2)!.trim();
        final spans = _parseInline(body, p);
        if (isCursorLine) spans.add(_cursorSpan(p));
        blocks.add(
          Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 5),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 22,
                  child: Text(
                    '$numStr.',
                    style: AstralithTheme.numericStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: p.inkSecondary,
                    ),
                  ),
                ),
                Expanded(
                  child: RichText(
                    text: TextSpan(style: baseStyle, children: spans),
                  ),
                ),
              ],
            ),
          ),
        );
        continue;
      }

      final spans = _parseInline(trimmed, p);
      if (isCursorLine) spans.add(_cursorSpan(p));
      blocks.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 3),
          child: RichText(
            text: TextSpan(style: baseStyle, children: spans),
          ),
        ),
      );
    }

    if (blocks.isEmpty && showCursor) {
      return RichText(text: TextSpan(children: [_cursorSpan(p)]));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: blocks,
    );
  }
}
