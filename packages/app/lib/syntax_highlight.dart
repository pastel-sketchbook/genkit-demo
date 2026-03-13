import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:highlight/highlight_core.dart' show highlight, Node;
import 'package:highlight/languages/bash.dart' as lang_bash;
import 'package:highlight/languages/css.dart' as lang_css;
import 'package:highlight/languages/dart.dart' as lang_dart;
import 'package:highlight/languages/javascript.dart' as lang_js;
import 'package:highlight/languages/json.dart' as lang_json;
import 'package:highlight/languages/kotlin.dart' as lang_kotlin;
import 'package:highlight/languages/python.dart' as lang_python;
import 'package:highlight/languages/shell.dart' as lang_shell;
import 'package:highlight/languages/sql.dart' as lang_sql;
import 'package:highlight/languages/swift.dart' as lang_swift;
import 'package:highlight/languages/typescript.dart' as lang_ts;
import 'package:highlight/languages/xml.dart' as lang_xml;
import 'package:highlight/languages/yaml.dart' as lang_yaml;
import 'package:flutter_highlight/themes/atelier-dune-light.dart';
import 'package:flutter_highlight/themes/gruvbox-dark.dart';
import 'package:markdown/markdown.dart' as md;

import 'theme.dart';

// ---------------------------------------------------------------------------
// Language registration (one-time, lightweight)
// ---------------------------------------------------------------------------

bool _languagesRegistered = false;

void _ensureLanguagesRegistered() {
  if (_languagesRegistered) return;
  _languagesRegistered = true;
  highlight.registerLanguage('dart', lang_dart.dart);
  highlight.registerLanguage('json', lang_json.json);
  highlight.registerLanguage('yaml', lang_yaml.yaml);
  highlight.registerLanguage('javascript', lang_js.javascript);
  highlight.registerLanguage('js', lang_js.javascript);
  highlight.registerLanguage('python', lang_python.python);
  highlight.registerLanguage('bash', lang_bash.bash);
  highlight.registerLanguage('shell', lang_shell.shell);
  highlight.registerLanguage('sh', lang_bash.bash);
  highlight.registerLanguage('typescript', lang_ts.typescript);
  highlight.registerLanguage('ts', lang_ts.typescript);
  highlight.registerLanguage('kotlin', lang_kotlin.kotlin);
  highlight.registerLanguage('swift', lang_swift.swift);
  highlight.registerLanguage('sql', lang_sql.sql);
  highlight.registerLanguage('xml', lang_xml.xml);
  highlight.registerLanguage('html', lang_xml.xml);
  highlight.registerLanguage('css', lang_css.css);
}

// ---------------------------------------------------------------------------
// Node → TextSpan conversion
// ---------------------------------------------------------------------------

/// Converts the parsed [Node] AST from `highlight` into Flutter [TextSpan]s,
/// applying colors from the given [theme] map.
List<TextSpan> _convertNodes(List<Node> nodes, Map<String, TextStyle> theme) {
  final spans = <TextSpan>[];
  var current = spans;
  final stack = <List<TextSpan>>[];

  void traverse(Node node) {
    if (node.value != null) {
      // Leaf node — plain text, optionally styled by token class.
      current.add(
        node.className == null
            ? TextSpan(text: node.value)
            : TextSpan(text: node.value, style: theme[node.className!]),
      );
    } else if (node.children != null) {
      // Branch node — push a new TextSpan with children.
      final childSpans = <TextSpan>[];
      current.add(
        TextSpan(children: childSpans, style: theme[node.className!]),
      );
      stack.add(current);
      current = childSpans;
      for (var i = 0; i < node.children!.length; i++) {
        traverse(node.children![i]);
      }
      current = stack.removeLast();
    }
  }

  for (final node in nodes) {
    traverse(node);
  }
  return spans;
}

// ---------------------------------------------------------------------------
// SyntaxHighlightBuilder — plugs into flutter_markdown_plus
// ---------------------------------------------------------------------------

/// Custom [MarkdownElementBuilder] that renders fenced code blocks with
/// syntax highlighting via the `highlight` package.
///
/// Register with the `'pre'` tag:
/// ```dart
/// MarkdownBody(
///   data: markdown,
///   builders: {'pre': SyntaxHighlightBuilder()},
/// )
/// ```
///
/// Inline `<code>` spans are left to the default renderer.
class SyntaxHighlightBuilder extends MarkdownElementBuilder {
  @override
  bool isBlockElement() => true;

  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    _ensureLanguagesRegistered();

    // The AST for a fenced code block is:
    //   <pre> → <code class="language-xxx"> → text content
    // Detect the inner <code> child and extract the language.
    String? language;
    final firstChild = element.children?.firstOrNull;
    if (firstChild is md.Element && firstChild.tag == 'code') {
      final cls = firstChild.attributes['class'];
      if (cls != null && cls.startsWith('language-')) {
        language = cls.substring('language-'.length);
      }
    }

    // If this is not a fenced block (no <code> child), let default handle it.
    if (firstChild is! md.Element || firstChild.tag != 'code') {
      return null;
    }

    final source = element.textContent.trimRight();

    // Parse with highlight — use explicit language if available, else no
    // highlighting (just plain monospace).
    final result = language != null
        ? highlight.parse(source, language: language)
        : null;

    final isLight = Theme.of(context).brightness == Brightness.light;
    final theme = _themedMap(isLight);
    final codeStyle = GoogleFonts.jetBrainsMono(
      fontSize: 15,
      height: 1.5,
      color: theme['root']?.color,
    );

    // Background color: override the theme root background with our palette.
    final bgColor = isLight ? Palette.cream : Palette.darkSurface;

    final textSpan = TextSpan(
      style: codeStyle,
      children: result?.nodes != null
          ? _convertNodes(result!.nodes!, theme)
          : [TextSpan(text: source)],
    );

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: Theme.of(
            context,
          ).colorScheme.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Language label
          if (language != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: (isLight ? Palette.linen : Palette.darkSurfaceHigh)
                    .withValues(alpha: 0.7),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(9),
                  topRight: Radius.circular(9),
                ),
              ),
              child: Text(
                language,
                style: GoogleFonts.jetBrainsMono(
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),

          // Highlighted code — horizontally scrollable
          Padding(
            padding: const EdgeInsets.all(12),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SelectableText.rich(textSpan),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Theme helpers
// ---------------------------------------------------------------------------

/// Returns the highlight theme map with our palette's background overridden
/// into the `'root'` entry.
Map<String, TextStyle> _themedMap(bool isLight) {
  final base = isLight
      ? Map<String, TextStyle>.from(atelierDuneLightTheme)
      : Map<String, TextStyle>.from(gruvboxDarkTheme);

  // Override root background to match our paper palette.
  final rootStyle = base['root'] ?? const TextStyle();
  base['root'] = rootStyle.copyWith(
    backgroundColor: isLight ? Palette.cream : Palette.darkSurface,
  );

  return base;
}
