// KitchenOwlPlus: recipe content provided by the user (paste or bookmarklet) instead of a
// URL the server fetches. Sent to POST /household/<id>/recipe/import-content.
import 'dart:convert';

import 'package:equatable/equatable.dart';

class RecipeImportContent extends Equatable {
  /// Page markup, typically just the schema.org JSON-LD scripts (from the bookmarklet).
  final String? html;

  /// Free-form recipe text (e.g. copied from OneNote).
  final String? text;

  /// Where the recipe came from; stored as the recipe's source link, never fetched.
  final String? sourceUrl;

  /// Ask the server to parse with its LLM (paid API call on the server's account).
  final bool useAi;

  const RecipeImportContent({
    this.html,
    this.text,
    this.sourceUrl,
    this.useAi = false,
  }) : assert((html == null) != (text == null), 'exactly one of html/text');

  Map<String, dynamic> toJson() => {
        if (html != null) 'html': html,
        if (text != null) 'text': text,
        if (sourceUrl != null && sourceUrl!.isNotEmpty) 'source_url': sourceUrl,
        'use_ai': useAi,
      };

  /// Decodes the bookmarklet payload: base64url(JSON {h: html} | {t: text}, u: url).
  ///
  /// Returns null for anything malformed; the payload comes from a URL fragment that
  /// any page could craft, so it's treated as untrusted input.
  static RecipeImportContent? fromBookmarkletFragment(String fragment) {
    try {
      final json = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(fragment))),
      );
      if (json is! Map<String, dynamic>) return null;
      final html = json['h'];
      final text = json['t'];
      final url = json['u'];
      final source = url is String &&
              (url.startsWith('https://') || url.startsWith('http://'))
          ? url
          : null;
      if (html is String && html.trim().isNotEmpty) {
        return RecipeImportContent(html: html, sourceUrl: source);
      }
      if (text is String && text.trim().isNotEmpty) {
        return RecipeImportContent(text: text, sourceUrl: source);
      }
    } catch (_) {
      // Malformed payload: ignore.
    }
    return null;
  }

  @override
  List<Object?> get props => [html, text, sourceUrl, useAi];
}
