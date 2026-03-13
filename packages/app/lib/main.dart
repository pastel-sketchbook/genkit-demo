import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:genkit/genkit.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import 'theme.dart';
import 'trip_planner_screen.dart';

void main() {
  runApp(const GenkitDemoApp());
}

class GenkitDemoApp extends StatelessWidget {
  const GenkitDemoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Genkit Demo',
      debugShowCheckedModeBanner: false,
      theme: buildSketchbookTheme(Brightness.light),
      darkTheme: buildSketchbookTheme(Brightness.dark),
      home: const _AppShell(),
    );
  }
}

// ---------------------------------------------------------------------------
// App shell — bottom navigation between Chat and Trip Planner
// ---------------------------------------------------------------------------

class _AppShell extends StatefulWidget {
  const _AppShell();

  @override
  State<_AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<_AppShell> {
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    return PaperBackground(
      child: Scaffold(
        body: IndexedStack(
          index: _currentIndex,
          children: const [ChatScreen(), TripPlannerScreen()],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _currentIndex,
          onDestinationSelected: (i) => setState(() => _currentIndex = i),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.chat_bubble_outline),
              label: 'Chat',
            ),
            NavigationDestination(
              icon: Icon(Icons.flight_takeoff_outlined),
              label: 'Trip Planner',
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Chat screen
// ---------------------------------------------------------------------------

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  final _messages = <_ChatMessage>[];
  bool _isLoading = false;

  late final Genkit _ai;
  late final Model _remoteModel;

  @override
  void initState() {
    super.initState();
    _ai = Genkit();
    _remoteModel = _ai.defineRemoteModel(
      name: 'gemini-proxy',
      url: 'http://localhost:8080/api/gemini-model',
    );
  }

  Future<void> _sendMessage([String? prefill]) async {
    final text = (prefill ?? _controller.text).trim();
    if (text.isEmpty) return;

    _controller.clear();
    setState(() {
      _messages.add(
        _ChatMessage(role: _Role.user, text: text, time: DateTime.now()),
      );
      _isLoading = true;
    });
    _scrollToBottom();

    try {
      final response = await _ai.generate(model: _remoteModel, prompt: text);
      setState(() {
        _messages.add(
          _ChatMessage(
            role: _Role.model,
            text: response.text,
            time: DateTime.now(),
          ),
        );
      });
    } catch (e) {
      setState(() {
        _messages.add(
          _ChatMessage(
            role: _Role.model,
            text: 'Something went wrong. Please try again.',
            time: DateTime.now(),
            isError: true,
          ),
        );
      });
    } finally {
      setState(() => _isLoading = false);
      _scrollToBottom();
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: colors.primaryContainer,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.auto_awesome_outlined,
                size: 18,
                color: colors.onPrimaryContainer,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              'Genkit Chat',
              style: GoogleFonts.dmSerifDisplay(
                fontWeight: FontWeight.w400,
                fontSize: 22,
                color: colors.onSurface,
              ),
            ),
          ],
        ),
        actions: [
          if (_messages.isNotEmpty)
            IconButton(
              tooltip: 'New chat',
              icon: const Icon(Icons.refresh),
              onPressed: () => setState(_messages.clear),
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: _messages.isEmpty
                ? _EmptyState(onSuggestionTap: _sendMessage)
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    itemCount: _messages.length + (_isLoading ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == _messages.length) {
                        return const _TypingIndicator();
                      }
                      final msg = _messages[index];
                      final showAvatar =
                          index == 0 || _messages[index - 1].role != msg.role;
                      return _MessageBubble(
                        message: msg,
                        showAvatar: showAvatar,
                      );
                    },
                  ),
          ),
          _InputBar(
            controller: _controller,
            isLoading: _isLoading,
            onSend: () => _sendMessage(),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Empty state
// ---------------------------------------------------------------------------

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onSuggestionTap});

  final ValueChanged<String> onSuggestionTap;

  static const _suggestions = [
    'Explain quantum computing in simple terms',
    'Write a haiku about Dart programming',
    'What can Genkit do?',
  ];

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: colors.primaryContainer,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Icon(
                Icons.auto_awesome_outlined,
                size: 32,
                color: colors.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'How can I help you today?',
              style: GoogleFonts.dmSerifDisplay(
                fontSize: 28,
                fontWeight: FontWeight.w400,
                color: colors.onSurface,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Powered by Gemini via Genkit',
              style: GoogleFonts.nunito(
                fontSize: 16,
                fontWeight: FontWeight.w400,
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 32),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: _suggestions
                  .map(
                    (s) => ActionChip(
                      label: Text(s),
                      avatar: Icon(
                        Icons.lightbulb_outline,
                        size: 18,
                        color: colors.primary,
                      ),
                      onPressed: () => onSuggestionTap(s),
                    ),
                  )
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Typing indicator (animated dots)
// ---------------------------------------------------------------------------

class _TypingIndicator extends StatefulWidget {
  const _TypingIndicator();

  @override
  State<_TypingIndicator> createState() => _TypingIndicatorState();
}

class _TypingIndicatorState extends State<_TypingIndicator> {
  int _dotCount = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 400), (_) {
      setState(() => _dotCount = (_dotCount + 1) % 4);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(left: 44, top: 4, bottom: 8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: colors.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(3, (i) {
              final isActive = i < _dotCount || _dotCount == 0 && i == 0;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.symmetric(horizontal: 2),
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: isActive
                      ? colors.onSurfaceVariant
                      : colors.onSurfaceVariant.withValues(alpha: 0.3),
                  shape: BoxShape.circle,
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Message bubble with avatar
// ---------------------------------------------------------------------------

enum _Role { user, model }

class _ChatMessage {
  const _ChatMessage({
    required this.role,
    required this.text,
    required this.time,
    this.isError = false,
  });

  final _Role role;
  final String text;
  final DateTime time;
  final bool isError;
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message, required this.showAvatar});

  final _ChatMessage message;
  final bool showAvatar;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isUser = message.role == _Role.user;

    final avatar = showAvatar
        ? CircleAvatar(
            radius: 16,
            backgroundColor: isUser ? colors.primary : colors.tertiaryContainer,
            child: Icon(
              isUser ? Icons.person_outline : Icons.auto_awesome_outlined,
              size: 16,
              color: isUser ? colors.onPrimary : colors.onTertiaryContainer,
            ),
          )
        : const SizedBox(width: 32);

    final textColor = message.isError
        ? colors.onErrorContainer
        : isUser
        ? colors.onPrimaryContainer
        : colors.onSurface;

    final bubble = Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      constraints: BoxConstraints(
        maxWidth: MediaQuery.sizeOf(context).width * 0.72,
      ),
      decoration: BoxDecoration(
        color: message.isError
            ? colors.errorContainer
            : isUser
            ? colors.primaryContainer
            : colors.surfaceContainerHighest,
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(18),
          topRight: const Radius.circular(18),
          bottomLeft: Radius.circular(isUser ? 18 : 4),
          bottomRight: Radius.circular(isUser ? 4 : 18),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isUser)
            SelectableText(
              message.text,
              style: GoogleFonts.nunito(
                color: textColor,
                fontSize: 16.5,
                height: 1.5,
                letterSpacing: -0.1,
              ),
            )
          else
            MarkdownBody(
              data: message.text,
              selectable: true,
              onTapLink: (_, href, _) {
                if (href != null) launchUrl(Uri.parse(href));
              },
              sizedImageBuilder: (config) =>
                  _ChatImage(uri: config.uri, alt: config.alt),
              styleSheet: _markdownStyle(context, textColor),
            ),
          const SizedBox(height: 4),
          Text(
            _formatTime(message.time),
            style: GoogleFonts.nunito(
              fontSize: 13,
              fontWeight: FontWeight.w400,
              color: colors.onSurfaceVariant.withValues(alpha: 0.6),
            ),
          ),
        ],
      ),
    );

    return Padding(
      padding: EdgeInsets.only(top: showAvatar ? 12 : 2, bottom: 2),
      child: Row(
        mainAxisAlignment: isUser
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: isUser
            ? [bubble, const SizedBox(width: 8), avatar]
            : [avatar, const SizedBox(width: 8), bubble],
      ),
    );
  }

  static String _formatTime(DateTime time) {
    final h = time.hour.toString().padLeft(2, '0');
    final m = time.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  static MarkdownStyleSheet _markdownStyle(
    BuildContext context,
    Color textColor,
  ) {
    final colors = Theme.of(context).colorScheme;
    final bodyStyle = GoogleFonts.nunito(
      color: textColor,
      fontSize: 16.5,
      height: 1.5,
      letterSpacing: -0.1,
    );
    final codeFont = GoogleFonts.jetBrainsMono(fontSize: 15, height: 1.5);

    return MarkdownStyleSheet(
      // Body text
      p: bodyStyle,
      listBullet: bodyStyle,

      // Headings — DM Serif Display
      h1: GoogleFonts.dmSerifDisplay(
        color: textColor,
        fontSize: 24,
        fontWeight: FontWeight.w400,
        height: 1.3,
      ),
      h2: GoogleFonts.dmSerifDisplay(
        color: textColor,
        fontSize: 21,
        fontWeight: FontWeight.w400,
        height: 1.3,
      ),
      h3: GoogleFonts.dmSerifDisplay(
        color: textColor,
        fontSize: 18.5,
        fontWeight: FontWeight.w400,
        height: 1.3,
      ),

      // Bold / italic
      strong: bodyStyle.copyWith(fontWeight: FontWeight.w600),
      em: bodyStyle.copyWith(fontStyle: FontStyle.italic),

      // Links
      a: bodyStyle.copyWith(
        color: colors.primary,
        decoration: TextDecoration.underline,
      ),

      // Inline code
      code: codeFont.copyWith(
        color: colors.onSurfaceVariant,
        backgroundColor: colors.surfaceContainerHigh,
      ),

      // Code blocks
      codeblockDecoration: BoxDecoration(
        color: colors.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(10),
      ),
      codeblockPadding: const EdgeInsets.all(12),
      codeblockAlign: WrapAlignment.start,

      // Block quote
      blockquoteDecoration: BoxDecoration(
        border: Border(left: BorderSide(color: colors.primary, width: 3)),
      ),
      blockquotePadding: const EdgeInsets.only(left: 12),

      // Table
      tableBorder: TableBorder.all(
        color: colors.outlineVariant,
        borderRadius: BorderRadius.circular(6),
      ),
      tableCellsPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),

      // Divider
      horizontalRuleDecoration: BoxDecoration(
        border: Border(top: BorderSide(color: colors.outlineVariant)),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Chat image — scotch-tape scrapbook style
// ---------------------------------------------------------------------------

/// Semi-transparent pastel colors for the scotch-tape effect.
const _tapeColors = [
  Color(0x77B8A0D0), // lavender
  Color(0x77D4A0B0), // rose
  Color(0x77A0C4B0), // sage
  Color(0x77E8C0A0), // peach
  Color(0x77A0C0D8), // sky
];

class _ChatImage extends StatelessWidget {
  const _ChatImage({required this.uri, this.alt});

  final Uri uri;
  final String? alt;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final seed = uri.toString().hashCode;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                // Image with shadow frame
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: [
                      BoxShadow(
                        color: colors.shadow.withValues(alpha: 0.15),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                      BoxShadow(
                        color: colors.shadow.withValues(alpha: 0.06),
                        blurRadius: 3,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 80),
                      child: Image.network(
                        uri.toString(),
                        fit: BoxFit.cover,
                        width: double.infinity,
                        loadingBuilder: (context, child, progress) {
                          if (progress == null) return child;
                          return Container(
                            height: 120,
                            decoration: BoxDecoration(
                              color: colors.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Center(
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                value: progress.expectedTotalBytes != null
                                    ? progress.cumulativeBytesLoaded /
                                          progress.expectedTotalBytes!
                                    : null,
                                color: colors.primary.withValues(alpha: 0.6),
                              ),
                            ),
                          );
                        },
                        errorBuilder: (_, _, _) => Container(
                          height: 80,
                          decoration: BoxDecoration(
                            color: colors.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Center(
                            child: Icon(
                              Icons.image_not_supported_outlined,
                              size: 20,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                // Tape #1 — top center
                Positioned(
                  top: -5,
                  left: 0,
                  right: 0,
                  child: Center(child: _ChatScotchTape(seed: seed, index: 0)),
                ),
                // Tape #2 — bottom right
                Positioned(
                  bottom: -4,
                  right: 10,
                  child: _ChatScotchTape(seed: seed, index: 1),
                ),
              ],
            ),
            if (alt != null && alt!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  alt!,
                  style: GoogleFonts.nunito(
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ChatScotchTape extends StatelessWidget {
  const _ChatScotchTape({required this.seed, required this.index});

  final int seed;
  final int index;

  @override
  Widget build(BuildContext context) {
    final colorIndex = ((seed >> (index * 4)) & 0xFF) % _tapeColors.length;
    final rotation = (((seed >> (index * 3 + 1)) & 0xF) - 7) * 0.03;

    return Transform.rotate(
      angle: rotation,
      child: Container(
        width: 56,
        height: 16,
        decoration: BoxDecoration(
          color: _tapeColors[colorIndex],
          borderRadius: BorderRadius.circular(2),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 2,
              offset: const Offset(0, 1),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Input bar
// ---------------------------------------------------------------------------

class _InputBar extends StatelessWidget {
  const _InputBar({
    required this.controller,
    required this.isLoading,
    required this.onSend,
  });

  final TextEditingController controller;
  final bool isLoading;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: colors.surface.withValues(alpha: 0.85),
        boxShadow: [
          BoxShadow(
            color: colors.shadow.withValues(alpha: 0.06),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  minLines: 1,
                  maxLines: 4,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => onSend(),
                  decoration: InputDecoration(
                    hintText: 'Message Gemini...',
                    filled: true,
                    fillColor: colors.surfaceContainerLowest.withValues(
                      alpha: 0.7,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide(
                        color: colors.outlineVariant,
                        width: 1,
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide(
                        color: colors.outlineVariant,
                        width: 1,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide(color: colors.primary, width: 1.5),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                child: IconButton.filled(
                  onPressed: isLoading ? null : onSend,
                  style: IconButton.styleFrom(
                    backgroundColor: colors.primary,
                    disabledBackgroundColor: colors.onSurface.withValues(
                      alpha: 0.12,
                    ),
                  ),
                  icon: Icon(
                    Icons.arrow_upward,
                    color: isLoading
                        ? colors.onSurface.withValues(alpha: 0.38)
                        : colors.onPrimary,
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
