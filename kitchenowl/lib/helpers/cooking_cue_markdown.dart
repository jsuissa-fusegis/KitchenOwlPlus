// KitchenOwlPlus: highlight temperatures and times in recipe steps.
//
// While cooking you glance at the recipe for "how hot" and "how long". These
// Markdown inline syntaxes mark them, and [CookingCueMarkdownBuilder] draws
// them as small coloured pills: warm orange with a thermometer for heat, cool
// blue with a timer for time. Detection is pattern based (free, offline).
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:material_ui/material_ui.dart';

const cookTempTag = 'cookTemp';
const cookTimeTag = 'cookTime';

const _num3 = r'\d{2,3}';
const _tempRange = r'(?:\s*(?:-|–|to)\s*\d{2,3})?';

/// "350°F", "180 °C", "350-375°", "350 degrees F", "425F", "medium-high heat".
final temperaturePattern = [
  // with a degree sign
  '$_num3$_tempRange\\s*[°º˚]\\s*(?:F|C)?',
  // spelled-out degrees
  '$_num3$_tempRange\\s*(?:degrees?|deg\\.?)(?:\\s*(?:F|C|Fahrenheit|Celsius)\\b)?',
  // "425F" / "425 F": 3 digits only, so "2 C" (cups) never matches
  '\\d{3}$_tempRange\\s?(?:F|C)\\b',
  // stovetop heat
  '\\b(?:low|medium[- ]low|medium[- ]high|medium|moderate|high)\\s+heat\\b',
].map((p) => '(?:$p)').join('|');

const _amount = r'(?:\d+(?:[.,]\d+)?|\d+\s*/\s*\d+|\d*\s*[½¼¾⅓⅔]|an?|one|two|'
    r'three|four|five|six|seven|eight|nine|ten|twelve|fifteen|twenty|thirty|'
    r'forty(?:-five)?|sixty|(?:a\s+)?few|(?:a\s+)?couple(?:\s+of)?)';
const _unit = r'(?:hours?|hrs?|minutes?|mins?|seconds?|secs?)';
const _smallUnit = r'(?:minutes?|mins?|seconds?|secs?)';

/// "10 minutes", "1-2 hours", "1 hour 15 minutes", "30 sec", "a few minutes", "overnight".
final durationPattern = '(?:$_amount(?:\\s*(?:-|–|to|or)\\s*$_amount)?\\s*$_unit\\b'
    '(?:\\s*(?:and\\s*)?$_amount\\s*$_smallUnit\\b)?)'
    '|\\bovernight\\b';

class _CueSyntax extends md.InlineSyntax {
  final String tag;

  // Not inside a word or number ("1350°" / "minutes" in "terminutes").
  _CueSyntax(this.tag, String pattern)
      : super('(?<![\\w.])(?:$pattern)', caseSensitive: false);

  @override
  bool onMatch(md.InlineParser parser, Match match) {
    parser.addNode(md.Element.text(tag, match[0]!));
    return true;
  }
}

/// Inline syntaxes to add to a recipe's Markdown extension set.
List<md.InlineSyntax> cookingCueSyntaxes() => [
      _CueSyntax(cookTempTag, temperaturePattern),
      _CueSyntax(cookTimeTag, durationPattern),
    ];

/// Draws a temperature or time as a tinted pill with an icon.
class CookingCueMarkdownBuilder extends MarkdownElementBuilder {
  final bool isTemperature;

  /// Extra scaling for the pill. Defaults to the device text size; callers
  /// whose Markdown font sizes already include their own scaling (cooking
  /// mode) shouldn't pass more.
  final TextScaler? textScaler;

  CookingCueMarkdownBuilder.temperature({this.textScaler})
      : isTemperature = true;
  CookingCueMarkdownBuilder.time({this.textScaler}) : isTemperature = false;

  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final (background, foreground) = isTemperature
        ? (dark
            ? (const Color(0xFF5A2A10), const Color(0xFFFFCBA8))
            : (const Color(0xFFFFE3D1), const Color(0xFF8A3200)))
        : (dark
            ? (const Color(0xFF12345A), const Color(0xFFBBDBFF))
            : (const Color(0xFFDCEBFF), const Color(0xFF0B4A8B)));
    final base = parentStyle ?? DefaultTextStyle.of(context).style;
    final scaler = textScaler ?? MediaQuery.textScalerOf(context);
    // Everything follows the text's on-screen size.
    final size = scaler.scale(base.fontSize ?? 14);

    return RichText(
      // The pill is sized from [size]; don't scale it again.
      textScaler: TextScaler.noScaling,
      text: TextSpan(children: [
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 1),
            padding: EdgeInsets.symmetric(
              horizontal: size * 0.35,
              vertical: size * 0.07,
            ),
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(size * 0.55),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isTemperature
                      ? Icons.thermostat_rounded
                      : Icons.timer_outlined,
                  size: size,
                  color: foreground,
                ),
                SizedBox(width: size * 0.15),
                Text(
                  element.textContent,
                  textScaler: TextScaler.noScaling,
                  style: base.copyWith(
                    fontSize: size,
                    color: foreground,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ]),
    );
  }
}
