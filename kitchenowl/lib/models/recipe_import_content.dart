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

/// What the import page was opened with: recipe content, or just a link the
/// server should fetch ([content] is null then).
class RecipeImportRequest extends Equatable {
  final RecipeImportContent? content;
  final String? url;

  const RecipeImportRequest({this.content, this.url});

  /// Decodes a bookmarklet payload or a share: base64url(JSON {s: {title, text,
  /// url}}) from web/share_worker.js. Null for anything malformed or empty.
  static RecipeImportRequest? fromFragment(String fragment) {
    final content = RecipeImportContent.fromBookmarkletFragment(fragment);
    if (content != null) {
      return RecipeImportRequest(content: content, url: content.sourceUrl);
    }
    try {
      final json = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(fragment))),
      );
      final share = json is Map<String, dynamic> ? json['s'] : null;
      if (share is! Map<String, dynamic>) return null;
      String field(String name) =>
          share[name] is String ? (share[name] as String).trim() : '';
      return RecipeImportRequest.fromShare(
        title: field('title'),
        text: field('text'),
        url: field('url'),
      );
    } catch (_) {
      return null; // Malformed payload: ignore.
    }
  }

  static final _link = RegExp(r'https?://\S+', caseSensitive: false);

  /// Sorts out what Android shares. Most apps put a page's link in [text],
  /// often after its name; Chrome shares selected text in quotes followed by a
  /// link to it. Several lines or a long text count as the recipe itself.
  static RecipeImportRequest? fromShare({
    String title = '',
    String text = '',
    String url = '',
  }) {
    // Chrome's links to a selection end in #:~:text=...
    final link = (_link.firstMatch(url) ?? _link.firstMatch(text))
        ?.group(0)
        ?.replaceFirst(RegExp(r'#?:~:.*$'), '');

    var body = text.replaceAll(_link, '').trim();
    if (body.length > 1 && body.startsWith('"') && body.endsWith('"')) {
      body = body.substring(1, body.length - 1).trim();
    }
    final lines = body.split('\n').where((l) => l.trim().isNotEmpty).length;
    final isRecipe = lines > 3 || body.length > 300;

    if (link != null && !isRecipe) return RecipeImportRequest(url: link);
    if (body.isEmpty) return null;
    // The first line of pasted text is the recipe's name
    final named = title.isEmpty || body.startsWith(title) || _link.hasMatch(title)
        ? body
        : '$title\n\n$body';
    return RecipeImportRequest(
      content: RecipeImportContent(text: named, sourceUrl: link),
      url: link,
    );
  }

  @override
  List<Object?> get props => [content, url];
}
