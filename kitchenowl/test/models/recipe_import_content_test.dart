// KitchenOwlPlus: tests for the bookmarklet payload decoding (untrusted URL fragment).
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenowl/models/recipe_import_content.dart';

/// Encodes like the bookmarklet: base64url of UTF-8 JSON, padding stripped.
String encodePayload(Map<String, dynamic> payload) =>
    base64Url.encode(utf8.encode(jsonEncode(payload))).replaceAll('=', '');

void main() {
  group('RecipeImportContent.fromBookmarkletFragment', () {
    test('decodes JSON-LD html with source url', () {
      final content = RecipeImportContent.fromBookmarkletFragment(
        encodePayload({
          'h': '<script type="application/ld+json">{"@type":"Recipe"}</script>',
          'u': 'https://example.com/soup',
        }),
      );
      expect(content, isNotNull);
      expect(content!.html, contains('"Recipe"'));
      expect(content.text, isNull);
      expect(content.sourceUrl, 'https://example.com/soup');
    });

    test('decodes unicode text', () {
      final content = RecipeImportContent.fromBookmarkletFragment(
        encodePayload({
          't': 'Crème brûlée\n½ cup sugar',
          'u': 'https://x.org/',
        }),
      );
      expect(content!.text, 'Crème brûlée\n½ cup sugar');
    });

    test('drops non-http source urls', () {
      final content = RecipeImportContent.fromBookmarkletFragment(
        encodePayload({'t': 'Toast', 'u': 'javascript:alert(1)'}),
      );
      expect(content!.sourceUrl, isNull);
    });

    test('rejects malformed or empty payloads', () {
      expect(
        RecipeImportContent.fromBookmarkletFragment('%%%not-base64'),
        isNull,
      );
      expect(
        RecipeImportContent.fromBookmarkletFragment(encodePayload({})),
        isNull,
      );
      expect(
        RecipeImportContent.fromBookmarkletFragment(
          encodePayload({'t': '   '}),
        ),
        isNull,
      );
      expect(
        RecipeImportContent.fromBookmarkletFragment(
          base64Url.encode(utf8.encode('[1,2]')),
        ),
        isNull,
      );
    });
  });

  test('toJson sends only the provided content', () {
    const content = RecipeImportContent(text: 'Toast', sourceUrl: '');
    expect(content.toJson(), {'text': 'Toast', 'use_ai': false});
  });
}
