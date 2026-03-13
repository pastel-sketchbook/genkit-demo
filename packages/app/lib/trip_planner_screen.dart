import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:genkit/client.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

/// Trip Planner screen — calls the backend `planTrip` flow via
/// [defineRemoteAction], demonstrating type-safe flows, tool calling,
/// and structured input.
class TripPlannerScreen extends StatefulWidget {
  const TripPlannerScreen({super.key});

  @override
  State<TripPlannerScreen> createState() => _TripPlannerScreenState();
}

class _TripPlannerScreenState extends State<TripPlannerScreen> {
  final _destinationController = TextEditingController();
  int _days = 3;
  bool _isLoading = false;
  String? _itinerary;
  String? _error;

  /// Remote action pointing at the server's `planTrip` flow.
  /// Input: `{"destination": "...", "days": N}`
  /// Output: a Markdown-formatted itinerary string.
  final _tripPlannerAction =
      defineRemoteAction<Map<String, dynamic>, String, void, void>(
        url: 'http://localhost:8080/api/planTrip',
      );

  Future<void> _planTrip() async {
    final destination = _destinationController.text.trim();
    if (destination.isEmpty) return;

    setState(() {
      _isLoading = true;
      _itinerary = null;
      _error = null;
    });

    try {
      final result = await _tripPlannerAction(
        input: {'destination': destination, 'days': _days},
      );
      setState(() => _itinerary = result);
    } catch (e) {
      setState(() => _error = 'Failed to plan trip. Is the server running?');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _destinationController.dispose();
    _tripPlannerAction.dispose();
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
                color: colors.tertiaryContainer,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.flight_takeoff_outlined,
                size: 18,
                color: colors.onTertiaryContainer,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              'Trip Planner',
              style: GoogleFonts.dmSerifDisplay(
                fontWeight: FontWeight.w400,
                fontSize: 22,
                color: colors.onSurface,
              ),
            ),
          ],
        ),
      ),
      body: _itinerary != null
          ? _ItineraryResult(
              itinerary: _itinerary!,
              onReset: () => setState(() => _itinerary = null),
            )
          : _PlannerForm(
              destinationController: _destinationController,
              days: _days,
              isLoading: _isLoading,
              error: _error,
              onDaysChanged: (d) => setState(() => _days = d),
              onSubmit: _planTrip,
            ),
    );
  }
}

// ---------------------------------------------------------------------------
// Planner form
// ---------------------------------------------------------------------------

class _PlannerForm extends StatelessWidget {
  const _PlannerForm({
    required this.destinationController,
    required this.days,
    required this.isLoading,
    required this.error,
    required this.onDaysChanged,
    required this.onSubmit,
  });

  final TextEditingController destinationController;
  final int days;
  final bool isLoading;
  final String? error;
  final ValueChanged<int> onDaysChanged;
  final VoidCallback onSubmit;

  static const _quickPicks = [
    ('Tokyo', Icons.temple_buddhist_outlined),
    ('Paris', Icons.museum_outlined),
    ('New York', Icons.location_city_outlined),
    ('Bali', Icons.beach_access_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Hero icon
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: colors.tertiaryContainer,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Icon(
                  Icons.flight_takeoff_outlined,
                  size: 32,
                  color: colors.onTertiaryContainer,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Plan your next adventure',
                style: GoogleFonts.dmSerifDisplay(
                  fontSize: 28,
                  fontWeight: FontWeight.w400,
                  color: colors.onSurface,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Powered by Genkit flows + tool calling',
                style: GoogleFonts.nunito(
                  fontSize: 16,
                  fontWeight: FontWeight.w400,
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 32),

              // Destination input
              TextField(
                controller: destinationController,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => onSubmit(),
                decoration: InputDecoration(
                  labelText: 'Destination',
                  hintText: 'Where do you want to go?',
                  prefixIcon: const Icon(Icons.place_outlined),
                  filled: true,
                  fillColor: colors.surfaceContainerLowest.withValues(
                    alpha: 0.7,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(
                      color: colors.outlineVariant,
                      width: 1,
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(
                      color: colors.outlineVariant,
                      width: 1,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: colors.primary, width: 1.5),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Quick-pick chips
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: _quickPicks
                    .map(
                      (pick) => ActionChip(
                        avatar: Icon(pick.$2, size: 18, color: colors.primary),
                        label: Text(pick.$1),
                        onPressed: () {
                          destinationController.text = pick.$1;
                        },
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 24),

              // Days selector
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Duration:',
                    style: GoogleFonts.nunito(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: colors.onSurface,
                    ),
                  ),
                  const SizedBox(width: 12),
                  _DayChip(
                    label: '3 days',
                    selected: days == 3,
                    onTap: () => onDaysChanged(3),
                  ),
                  const SizedBox(width: 8),
                  _DayChip(
                    label: '5 days',
                    selected: days == 5,
                    onTap: () => onDaysChanged(5),
                  ),
                  const SizedBox(width: 8),
                  _DayChip(
                    label: '7 days',
                    selected: days == 7,
                    onTap: () => onDaysChanged(7),
                  ),
                ],
              ),
              const SizedBox(height: 32),

              // Submit button
              SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton.icon(
                  onPressed: isLoading ? null : onSubmit,
                  icon: isLoading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.auto_awesome_outlined),
                  label: Text(isLoading ? 'Planning...' : 'Plan my trip'),
                ),
              ),

              // Error message
              if (error != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colors.errorContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.error_outline, color: colors.onErrorContainer),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          error!,
                          style: GoogleFonts.nunito(
                            color: colors.onErrorContainer,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Day chip
// ---------------------------------------------------------------------------

class _DayChip extends StatelessWidget {
  const _DayChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
    );
  }
}

// ---------------------------------------------------------------------------
// Itinerary result
// ---------------------------------------------------------------------------

class _ItineraryResult extends StatelessWidget {
  const _ItineraryResult({required this.itinerary, required this.onReset});

  final String itinerary;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final bodyStyle = GoogleFonts.nunito(
      color: colors.onSurface,
      fontSize: 16.5,
      height: 1.5,
      letterSpacing: -0.1,
    );
    final codeFont = GoogleFonts.jetBrainsMono(fontSize: 15, height: 1.5);

    return Column(
      children: [
        Expanded(
          child: Markdown(
            data: itinerary,
            selectable: true,
            onTapLink: (_, href, _) {
              if (href != null) launchUrl(Uri.parse(href));
            },
            sizedImageBuilder: (config) =>
                _ItineraryImage(uri: config.uri, alt: config.alt),
            styleSheet: MarkdownStyleSheet(
              p: bodyStyle,
              listBullet: bodyStyle,
              h1: GoogleFonts.dmSerifDisplay(
                color: colors.onSurface,
                fontSize: 24,
                fontWeight: FontWeight.w400,
                height: 1.3,
              ),
              h2: GoogleFonts.dmSerifDisplay(
                color: colors.onSurface,
                fontSize: 21,
                fontWeight: FontWeight.w400,
                height: 1.3,
              ),
              h3: GoogleFonts.dmSerifDisplay(
                color: colors.onSurface,
                fontSize: 18.5,
                fontWeight: FontWeight.w400,
                height: 1.3,
              ),
              strong: bodyStyle.copyWith(fontWeight: FontWeight.w600),
              em: bodyStyle.copyWith(fontStyle: FontStyle.italic),
              a: bodyStyle.copyWith(
                color: colors.primary,
                decoration: TextDecoration.underline,
              ),
              code: codeFont.copyWith(
                color: colors.onSurfaceVariant,
                backgroundColor: colors.surfaceContainerHigh,
              ),
              codeblockDecoration: BoxDecoration(
                color: colors.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(10),
              ),
              codeblockPadding: const EdgeInsets.all(12),
              blockquoteDecoration: BoxDecoration(
                border: Border(
                  left: BorderSide(color: colors.primary, width: 3),
                ),
              ),
              blockquotePadding: const EdgeInsets.only(left: 12),
              tableBorder: TableBorder.all(
                color: colors.outlineVariant,
                borderRadius: BorderRadius.circular(6),
              ),
              tableCellsPadding: const EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 4,
              ),
              horizontalRuleDecoration: BoxDecoration(
                border: Border(top: BorderSide(color: colors.outlineVariant)),
              ),
            ),
            padding: const EdgeInsets.all(16),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: onReset,
                icon: const Icon(Icons.arrow_back),
                label: const Text('Plan another trip'),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Itinerary image — styled with rounded corners, scotch-tape, shadow + caption
// ---------------------------------------------------------------------------

/// Semi-transparent pastel colors for the scotch-tape effect.
const _tapeColors = [
  Color(0x77B8A0D0), // lavender
  Color(0x77D4A0B0), // rose
  Color(0x77A0C4B0), // sage
  Color(0x77E8C0A0), // peach
  Color(0x77A0C0D8), // sky
];

class _ItineraryImage extends StatelessWidget {
  const _ItineraryImage({required this.uri, this.alt});

  final Uri uri;
  final String? alt;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    // Deterministic "random" values seeded from the URI so tape looks
    // different per image but stays stable across rebuilds.
    final seed = uri.toString().hashCode;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                // The actual image with shadow frame
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: colors.shadow.withValues(alpha: 0.15),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                      BoxShadow(
                        color: colors.shadow.withValues(alpha: 0.06),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 120),
                      child: Image.network(
                        uri.toString(),
                        fit: BoxFit.cover,
                        width: double.infinity,
                        loadingBuilder: (context, child, progress) {
                          if (progress == null) return child;
                          return Container(
                            height: 160,
                            decoration: BoxDecoration(
                              color: colors.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(12),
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
                          height: 120,
                          decoration: BoxDecoration(
                            color: colors.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Center(
                            child: Icon(
                              Icons.image_not_supported_outlined,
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
                  top: -6,
                  left: 0,
                  right: 0,
                  child: Center(child: _ScotchTape(seed: seed, index: 0)),
                ),
                // Tape #2 — bottom right
                Positioned(
                  bottom: -5,
                  right: 12,
                  child: _ScotchTape(seed: seed, index: 1),
                ),
              ],
            ),
            if (alt != null && alt!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  alt!,
                  style: GoogleFonts.nunito(
                    fontSize: 13,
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

// ---------------------------------------------------------------------------
// Scotch tape strip — a semi-transparent pastel rectangle, slightly rotated
// ---------------------------------------------------------------------------

class _ScotchTape extends StatelessWidget {
  const _ScotchTape({required this.seed, required this.index});

  final int seed;
  final int index;

  @override
  Widget build(BuildContext context) {
    // Pick color and rotation from seed + index
    final colorIndex = ((seed >> (index * 4)) & 0xFF) % _tapeColors.length;
    final rotation = (((seed >> (index * 3 + 1)) & 0xF) - 7) * 0.03;

    return Transform.rotate(
      angle: rotation,
      child: Container(
        width: 64,
        height: 18,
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
