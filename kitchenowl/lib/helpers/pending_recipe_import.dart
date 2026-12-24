// KitchenOwlPlus: hand-off for the recipe bookmarklet and Android's Share menu.
//
// Both open `<server>/import-recipe#<payload>` (sharing: web/share_worker.js). The payload sits in the URL
// fragment, so it's never sent to the server or written to access logs. The app may
// redirect several times on startup (splash, auth), so the payload is captured once in
// main() before any routing and consumed by RecipeImportRedirectPage.
import 'package:flutter/foundation.dart';
import 'package:kitchenowl/models/recipe_import_content.dart';

class PendingRecipeImport {
  static const path = '/import-recipe';
  static RecipeImportRequest? _pending;

  /// Call once at startup (web only): remembers a payload, if present.
  static void captureFromLaunchUrl() {
    if (!kIsWeb) return;
    final uri = Uri.base;
    if (uri.path != path || uri.fragment.isEmpty) return;
    _pending = RecipeImportRequest.fromFragment(uri.fragment);
  }

  /// Returns the pending payload once, then forgets it.
  static RecipeImportRequest? take() {
    final pending = _pending;
    _pending = null;
    return pending;
  }
}
