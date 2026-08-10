import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'assistant_engine.dart';
import 'assistant_models.dart';

/// Chat history kept for 24 hours (local SharedPreferences).
class AssistantChatSession extends ChangeNotifier {
  AssistantChatSession._();
  static final AssistantChatSession instance = AssistantChatSession._();

  static const _storageKey = 'assistant_chat_history_v1';
  static const _retention = Duration(hours: 24);

  final AssistantEngine _engine = AssistantEngine();
  final List<AssistantMessage> _messages = [];
  DateTime? _startedAt;
  bool _busy = false;
  bool _loaded = false;

  List<AssistantMessage> get messages => List.unmodifiable(_messages);
  bool get isBusy => _busy;

  /// Load persisted history if still within 24 hours.
  Future<void> load() async {
    if (_loaded) {
      await _expireIfNeeded();
      return;
    }
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw == null) return;

      final map = jsonDecode(raw) as Map<String, dynamic>;
      final started =
          DateTime.tryParse(map['startedAt'] as String? ?? '') ?? DateTime.now();
      if (DateTime.now().difference(started) > _retention) {
        await prefs.remove(_storageKey);
        return;
      }

      final list = (map['messages'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map((e) => AssistantMessage.fromJson(Map<String, dynamic>.from(e)))
          .where((m) => m.text.trim().isNotEmpty || m.isUser)
          .toList();

      if (list.isEmpty) return;
      _startedAt = started;
      _messages
        ..clear()
        ..addAll(list);
      notifyListeners();
    } catch (_) {
      // Corrupt cache — start fresh.
      await clear();
      _loaded = true;
    }
  }

  Future<void> _expireIfNeeded() async {
    final start = _startedAt;
    if (start == null) return;
    if (DateTime.now().difference(start) <= _retention) return;
    await clear();
    _loaded = true;
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _startedAt ??= DateTime.now();
      // Drop incomplete streaming bubbles.
      final toSave = _messages
          .where((m) => !m.isStreaming && (m.isUser || m.text.trim().isNotEmpty))
          .map((m) => m.toJson())
          .toList();
      if (toSave.isEmpty) {
        await prefs.remove(_storageKey);
        return;
      }
      await prefs.setString(
        _storageKey,
        jsonEncode({
          'startedAt': _startedAt!.toIso8601String(),
          'messages': toSave,
        }),
      );
    } catch (_) {
      // Ignore disk errors — chat still works in memory.
    }
  }

  void ensureStarted() {
    if (_messages.isNotEmpty) return;
    _startedAt ??= DateTime.now();
    final starters = _engine.reply('hi').suggestions;
    _messages.add(
      AssistantMessage(
        id: 'welcome',
        text: _engine.welcomeMessage(),
        isUser: false,
        suggestions: starters.isNotEmpty
            ? starters
            : AssistantEngine.suggestedPrompts,
      ),
    );
    notifyListeners();
    unawaited(_persist());
  }

  void addUserMessage(String text) {
    ensureStarted();
    _messages.add(
      AssistantMessage(
        id: 'u-${DateTime.now().microsecondsSinceEpoch}',
        text: text,
        isUser: true,
      ),
    );
    notifyListeners();
    unawaited(_persist());
  }

  /// Instant reply (no typing). Prefer [streamBotReply] for chat UX.
  AssistantMessage addBotReply(String userText) {
    ensureStarted();
    final bot = _engine.reply(userText);
    _messages.add(bot);
    notifyListeners();
    unawaited(_persist());
    return bot;
  }

  /// ChatGPT-style typing: reveals the answer character-by-character.
  Future<void> streamBotReply(String userText) async {
    if (_busy) return;
    _busy = true;
    ensureStarted();

    final full = _engine.reply(userText);
    final id = 'a-${DateTime.now().microsecondsSinceEpoch}';

    // Brief "thinking" cursor bubble first.
    _messages.add(
      AssistantMessage(
        id: id,
        text: '',
        isUser: false,
        isStreaming: true,
        showCursor: true,
      ),
    );
    notifyListeners();
    await Future<void>.delayed(const Duration(milliseconds: 380));

    final fullText = full.text;
    var revealed = 0;
    // Longer answers stream a bit faster so waits don't feel endless.
    final delayMs = fullText.length > 220
        ? 10
        : fullText.length > 120
            ? 14
            : 18;

    while (revealed < fullText.length) {
      // Reveal 1–2 chars at a time for a natural cadence.
      final step = fullText.length > 180 ? 2 : 1;
      revealed = (revealed + step).clamp(0, fullText.length);
      final buffer = fullText.substring(0, revealed);
      final done = revealed >= fullText.length;
      _replaceById(
        id,
        AssistantMessage(
          id: id,
          text: buffer,
          isUser: false,
          isStreaming: !done,
          showCursor: !done,
          suggestions: done ? full.suggestions : const [],
        ),
      );
      final ch = buffer.isEmpty ? '' : buffer[buffer.length - 1];
      final pause = (ch == '.' || ch == '!' || ch == '?' || ch == '\n')
          ? delayMs + 70
          : (ch == ',' || ch == '•')
              ? delayMs + 30
              : delayMs;
      await Future<void>.delayed(Duration(milliseconds: pause));
    }

    _busy = false;
    notifyListeners();
    await _persist();
  }

  void _replaceById(String id, AssistantMessage message) {
    final index = _messages.indexWhere((m) => m.id == id);
    if (index < 0) {
      _messages.add(message);
    } else {
      _messages[index] = message;
    }
    notifyListeners();
  }

  /// Wipe conversation and storage.
  Future<void> clear() async {
    _busy = false;
    _startedAt = null;
    _messages.clear();
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_storageKey);
    } catch (_) {}
  }
}
