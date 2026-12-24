import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenowl/models/recipe_import_content.dart';

String encode(Object payload) =>
    base64Url.encode(utf8.encode(jsonEncode(payload))).replaceAll('=', '');

void main() {
  const page = 'https://example.com/soup';
  const recipe = 'Soup\n1 onion\n2 cups water\n1. Boil the water.\n2. Add it.';

  test('a shared page is imported by its link', () {
    for (final share in [
      RecipeImportRequest.fromShare(url: page),
      RecipeImportRequest.fromShare(title: 'Soup', text: page),
      RecipeImportRequest.fromShare(text: 'Best soup ever!\n$page'),
    ]) {
      expect(share, const RecipeImportRequest(url: page));
    }
  });

  test('text selected in Chrome is imported as the recipe', () {
    final share = RecipeImportRequest.fromShare(
      text: '"$recipe"\n $page#:~:text=Soup,Add%20it',
    )!;
    expect(share.content!.text, recipe);
    expect(share.content!.sourceUrl, page);
    expect(share.url, page);
  });

  test('a title is added as the name unless the text has it', () {
    expect(
      RecipeImportRequest.fromShare(title: 'My soup', text: recipe)!
          .content!
          .text,
      'My soup\n\n$recipe',
    );
    expect(
      RecipeImportRequest.fromShare(title: 'Soup', text: recipe)!.content!.text,
      recipe,
    );
  });

  test('decodes shares and bookmarklet payloads', () {
    expect(
      RecipeImportRequest.fromFragment(
        encode({
          's': {'title': 'Crème', 'text': page, 'url': ''},
        }),
      ),
      const RecipeImportRequest(url: page),
    );
    final clip = RecipeImportRequest.fromFragment(
      encode({'t': recipe, 'u': page}),
    )!;
    expect(clip.content!.text, recipe);
    expect(clip.url, page);
  });

  test('ignores empty, malformed and non-web shares', () {
    expect(RecipeImportRequest.fromShare(), isNull);
    expect(RecipeImportRequest.fromFragment('%%%'), isNull);
    expect(RecipeImportRequest.fromFragment(encode({'s': 'x'})), isNull);
    expect(RecipeImportRequest.fromShare(url: 'javascript:alert(1)'), isNull);
  });
}
