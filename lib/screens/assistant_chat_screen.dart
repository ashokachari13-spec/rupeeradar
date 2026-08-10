import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/assistant/assistant_chat_session.dart';
import '../services/assistant/assistant_models.dart';

/// Full-screen offline chat UI for the RupeeRadar assistant.
class AssistantChatScreen extends StatefulWidget {
  const AssistantChatScreen({super.key});

  static const accent = Color(0xFF0A66C2);

  static Future<void> open(BuildContext context) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => const AssistantChatScreen(),
      ),
    );
  }

  @override
  State<AssistantChatScreen> createState() => _AssistantChatScreenState();
}

class _AssistantChatScreenState extends State<AssistantChatScreen> {
  final _session = AssistantChatSession.instance;
  final _controller = TextEditingController();
  final _scroll = ScrollController();
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    unawaited(_session.load().then((_) {
      if (!mounted) return;
      _session.ensureStarted();
      setState(() {});
      _scrollToEnd();
    }));
    _session.addListener(_onSessionChanged);
  }

  @override
  void dispose() {
    _session.removeListener(_onSessionChanged);
    _controller.dispose();
    _scroll.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onSessionChanged() {
    if (!mounted) return;
    setState(() {});
    if (_session.isBusy) _scrollToEnd();
  }

  void _send([String? preset]) {
    final text = (preset ?? _controller.text).trim();
    if (text.isEmpty || _session.isBusy) return;
    HapticFeedback.selectionClick();
    _controller.clear();

    _session.addUserMessage(text);
    _scrollToEnd();

    unawaited(() async {
      await _session.streamBotReply(text);
      if (mounted) _scrollToEnd();
    }());
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent + 80,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF0E1218) : const Color(0xFFF5F7FA);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final messages = _session.messages;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        titleSpacing: 0,
        title: const Row(
          children: [
            _BotAvatar(size: 34),
            SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'RupeeRadar Assistant',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                Text(
                  'Offline · no AI cloud',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              itemCount: messages.length,
              itemBuilder: (context, index) {
                final msg = messages[index];
                return _ChatBubble(
                  message: msg,
                  onSuggestion: _send,
                );
              },
            ),
          ),
          Material(
            color: isDark ? const Color(0xFF151A22) : Colors.white,
            elevation: 8,
            child: Padding(
              padding: EdgeInsets.fromLTRB(12, 10, 12, 10 + bottomInset),
              child: SafeArea(
                top: false,
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _controller,
                        focusNode: _focus,
                        textInputAction: TextInputAction.send,
                        minLines: 1,
                        maxLines: 4,
                        onSubmitted: (_) => _send(),
                        decoration: InputDecoration(
                          hintText: 'Ask about spending, income, budgets…',
                          filled: true,
                          fillColor: isDark
                              ? const Color(0xFF0E1218)
                              : const Color(0xFFF0F2F5),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(22),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Material(
                      color: AssistantChatScreen.accent,
                      shape: const CircleBorder(),
                      child: IconButton(
                        tooltip: 'Send',
                        onPressed: _send,
                        icon: const Icon(Icons.send_rounded, color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BotAvatar extends StatelessWidget {
  const _BotAvatar({this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _ChatbotBubblePainter()),
    );
  }
}

class _ChatBubble extends StatelessWidget {
  const _ChatBubble({
    required this.message,
    required this.onSuggestion,
  });

  final AssistantMessage message;
  final ValueChanged<String> onSuggestion;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isUser = message.isUser;

    final bubbleColor = isUser
        ? AssistantChatScreen.accent
        : (isDark ? const Color(0xFF1A2230) : Colors.white);
    final textColor = isUser
        ? Colors.white
        : theme.colorScheme.onSurface;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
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
                const _BotAvatar(size: 28),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: bubbleColor,
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(4),
                      topRight: const Radius.circular(4),
                      bottomLeft: Radius.circular(isUser ? 4 : 1),
                      bottomRight: Radius.circular(isUser ? 1 : 4),
                    ),
                    border: isUser
                        ? null
                        : Border.all(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.06)
                                : Colors.black.withValues(alpha: 0.06),
                          ),
                  ),
                  child: Text(
                    message.text.isEmpty && message.showCursor
                        ? '|'
                        : message.showCursor
                            ? '${message.text}|'
                            : message.text,
                    style: TextStyle(
                      color: textColor,
                      fontSize: 14,
                      height: 1.35,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (message.suggestions.isNotEmpty && !message.isStreaming) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final s in message.suggestions)
                  ActionChip(
                    label: Text(s, style: const TextStyle(fontSize: 12)),
                    onPressed: () => onSuggestion(s),
                    backgroundColor: isDark
                        ? const Color(0xFF1A2230)
                        : AssistantChatScreen.accent.withValues(alpha: 0.08),
                    side: BorderSide(
                      color: AssistantChatScreen.accent.withValues(alpha: 0.35),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Greeting bubble shown once when the app opens (above the FAB).
class AssistantIntroPopup extends StatelessWidget {
  const AssistantIntroPopup({
    super.key,
    required this.onDismiss,
    required this.onOpenChat,
  });

  final VoidCallback onDismiss;
  final VoidCallback onOpenChat;

  static const _blue = Color(0xFF2F7BFF);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onOpenChat,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 240),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(12, 12, 28, 12),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF151A22) : Colors.white,
                  // Sharp edges.
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: _blue, width: 1),
                  boxShadow: [
                    BoxShadow(
                      color: _blue.withValues(alpha: 0.22),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: const Text(
                  'Hi, I am your AI Assistant, how can I help you?',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    height: 1.3,
                  ),
                ),
              ),
              Positioned(
                top: 2,
                right: 2,
                child: IconButton(
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                  tooltip: 'Dismiss',
                  onPressed: onDismiss,
                  icon: Icon(
                    Icons.close,
                    size: 16,
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.55),
                  ),
                ),
              ),
              // Sharp pointer toward the FAB.
              Positioned(
                right: 22,
                bottom: -8,
                child: CustomPaint(
                  size: const Size(14, 8),
                  painter: _IntroTailPainter(
                    fill: isDark ? const Color(0xFF151A22) : Colors.white,
                    border: _blue,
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

class _IntroTailPainter extends CustomPainter {
  _IntroTailPainter({required this.fill, required this.border});

  final Color fill;
  final Color border;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width / 2, size.height)
      ..lineTo(size.width, 0)
      ..close();
    canvas.drawPath(path, Paint()..color = fill);
    canvas.drawPath(
      path,
      Paint()
        ..color = border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(covariant _IntroTailPainter oldDelegate) =>
      oldDelegate.fill != fill || oldDelegate.border != border;
}

/// Bottom-right floating chat button (modern-app style).
class AssistantFab extends StatelessWidget {
  const AssistantFab({super.key});

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () => AssistantChatScreen.open(context),
        child: const SizedBox(
          width: 58,
          height: 58,
          child: CustomPaint(painter: _ChatbotBubblePainter()),
        ),
      ),
    );
  }
}

/// Circular speech-bubble chatbot mark with an AI badge.
class _ChatbotBubblePainter extends CustomPainter {
  const _ChatbotBubblePainter();

  static const _blue = Color(0xFF2F7BFF);
  static const _faceOutline = Color(0xFF7EB6FF);
  static const _faceFill = Color(0xFF0B1220);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final minSide = w < h ? w : h;
    final cx = w / 2;
    final cy = h / 2;
    final r = minSide * 0.40;

    // Circular bubble.
    canvas.drawCircle(Offset(cx, cy), r, Paint()..color = _blue);

    // Soft tail (bottom-left).
    final tail = Path()
      ..moveTo(cx - r * 0.28, cy + r * 0.55)
      ..quadraticBezierTo(
        cx - r * 0.75,
        cy + r * 0.95,
        cx - r * 0.88,
        cy + r * 1.08,
      )
      ..quadraticBezierTo(
        cx - r * 0.45,
        cy + r * 0.88,
        cx - r * 0.08,
        cy + r * 0.72,
      )
      ..close();
    canvas.drawPath(tail, Paint()..color = _blue);

    // Robot face pill.
    final faceW = r * 1.15;
    final faceH = r * 0.62;
    final face = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(cx, cy - r * 0.02), width: faceW, height: faceH),
      Radius.circular(faceH / 2),
    );
    canvas.drawRRect(face, Paint()..color = _faceFill);
    canvas.drawRRect(
      face,
      Paint()
        ..color = _faceOutline
        ..style = PaintingStyle.stroke
        ..strokeWidth = minSide * 0.028,
    );

    // Eyes.
    final eyeY = cy - faceH * 0.1;
    final eyeR = faceH * 0.14;
    final eyeDx = faceW * 0.18;
    final eyePaint = Paint()..color = Colors.white;
    canvas.drawCircle(Offset(cx - eyeDx, eyeY), eyeR, eyePaint);
    canvas.drawCircle(Offset(cx + eyeDx, eyeY), eyeR, eyePaint);

    // Smile.
    final smile = Path()
      ..moveTo(cx - faceW * 0.09, cy + faceH * 0.1)
      ..quadraticBezierTo(
        cx,
        cy + faceH * 0.26,
        cx + faceW * 0.09,
        cy + faceH * 0.1,
      );
    canvas.drawPath(
      smile,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = minSide * 0.025
        ..strokeCap = StrokeCap.round,
    );

    // AI badge (top-right on the logo).
    final badgeR = minSide * 0.15;
    final badgeCenter = Offset(cx + r * 0.62, cy - r * 0.62);
    canvas.drawCircle(badgeCenter, badgeR, Paint()..color = Colors.white);
    canvas.drawCircle(
      badgeCenter,
      badgeR,
      Paint()
        ..color = _blue
        ..style = PaintingStyle.stroke
        ..strokeWidth = minSide * 0.02,
    );

    final tp = TextPainter(
      text: TextSpan(
        text: 'AI',
        style: TextStyle(
          color: _blue,
          fontSize: minSide * 0.13,
          fontWeight: FontWeight.w900,
          height: 1,
        ),
      ),
      textDirection: ui.TextDirection.ltr,
    )..layout();
    tp.paint(
      canvas,
      Offset(badgeCenter.dx - tp.width / 2, badgeCenter.dy - tp.height / 2),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
