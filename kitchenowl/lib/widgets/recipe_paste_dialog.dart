// KitchenOwlPlus: dialog for importing a recipe from pasted text (e.g. OneNote) or HTML.
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:kitchenowl/helpers/url_launcher.dart';
import 'package:kitchenowl/kitchenowl.dart';
import 'package:kitchenowl/models/recipe_import_content.dart';

/// Returns a [RecipeImportContent] when the user taps import, or null when cancelled.
class RecipePasteDialog extends StatefulWidget {
  /// Show the "parse with AI" switch (server has an LLM configured).
  final bool aiAvailable;
  final String? initialSourceUrl;

  const RecipePasteDialog({
    super.key,
    this.aiAvailable = false,
    this.initialSourceUrl,
  });

  @override
  State<RecipePasteDialog> createState() => _RecipePasteDialogState();
}

class _RecipePasteDialogState extends State<RecipePasteDialog> {
  late final TextEditingController _content;
  late final TextEditingController _sourceUrl;
  bool _useAi = false;

  // Matches the server-side limit for text (HTML may be larger but pastes rarely are).
  static const _maxChars = 100000;

  @override
  void initState() {
    super.initState();
    _content = TextEditingController();
    _sourceUrl = TextEditingController(text: widget.initialSourceUrl ?? '');
    _content.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _content.dispose();
    _sourceUrl.dispose();
    super.dispose();
  }

  bool get _sourceValid {
    final url = _sourceUrl.text.trim();
    if (url.isEmpty) return true;
    final uri = Uri.tryParse(url);
    return uri != null && (uri.isScheme('http') || uri.isScheme('https'));
  }

  RecipeImportContent _build() {
    final value = _content.text.trim();
    final source = _sourceUrl.text.trim().isEmpty
        ? null
        : _sourceUrl.text.trim();
    // Pasted page source with structured recipe data goes through the HTML parser,
    // which understands schema.org; everything else is treated as plain text.
    final isHtml = value.startsWith('<') && value.contains('ld+json');
    return isHtml
        ? RecipeImportContent(html: value, sourceUrl: source, useAi: _useAi)
        : RecipeImportContent(text: value, sourceUrl: source, useAi: _useAi);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final canImport = _content.text.trim().isNotEmpty && _sourceValid;

    return AlertDialog(
      title: Text(l10n.recipePaste),
      content: SizedBox(
        width: 600,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _content,
                autofocus: true,
                minLines: 8,
                maxLines: 16,
                maxLength: _maxChars,
                keyboardType: TextInputType.multiline,
                decoration: InputDecoration(
                  hintText: l10n.recipePasteHint,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _sourceUrl,
                keyboardType: TextInputType.url,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: l10n.recipePasteSourceUrl,
                  hintText: 'https://…',
                  errorText: _sourceValid
                      ? null
                      : l10n.recipePasteSourceUrlInvalid,
                ),
              ),
              if (widget.aiAvailable)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _useAi,
                  onChanged: (v) => setState(() => _useAi = v),
                  title: Text(l10n.recipePasteUseAi),
                  subtitle: Text(l10n.recipePasteUseAiHint),
                ),
              if (kIsWeb)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    icon: const Icon(Icons.bookmark_add_outlined),
                    label: Text(l10n.recipeBookmarkletInstall),
                    onPressed: () => openUrl(
                      context,
                      Uri.base.resolve('/bookmarklet.html').toString(),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: canImport
              ? () => Navigator.of(context).pop(_build())
              : null,
          child: Text(l10n.import),
        ),
      ],
    );
  }
}
