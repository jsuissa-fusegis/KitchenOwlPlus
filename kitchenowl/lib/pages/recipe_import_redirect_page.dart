// KitchenOwlPlus: landing page for the recipe bookmarklet and
// Android's Share menu (`/import-recipe#<payload>`).
// Forwards the captured payload to the household's import review screen.
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:kitchenowl/helpers/pending_recipe_import.dart';
import 'package:kitchenowl/kitchenowl.dart';
import 'package:kitchenowl/services/storage/storage.dart';
import 'package:kitchenowl/services/transaction_handler.dart';
import 'package:kitchenowl/services/transactions/household.dart';

class RecipeImportRedirectPage extends StatefulWidget {
  const RecipeImportRedirectPage({super.key});

  @override
  State<RecipeImportRedirectPage> createState() =>
      _RecipeImportRedirectPageState();
}

class _RecipeImportRedirectPageState extends State<RecipeImportRedirectPage> {
  bool _nothingToImport = false;

  @override
  void initState() {
    super.initState();
    _forward();
  }

  Future<void> _forward() async {
    final request = PendingRecipeImport.take();
    var householdId =
        await PreferenceStorage.getInstance().readInt(key: 'lastHouseholdId');
    if (request != null && householdId == null) {
      // None opened yet (e.g. just signed in): no need to ask if there's only one
      // An empty list can also mean that the server didn't answer in time
      for (var attempt = 0; attempt < 3; attempt++) {
        if (attempt > 0) await Future.delayed(const Duration(seconds: 3));
        final households = await TransactionHandler.getInstance()
            .runTransaction(TransactionHouseholdGetAll());
        if (households.length == 1) householdId = households.first.id;
        if (households.isNotEmpty) break;
      }
    }
    if (!mounted) return;
    if (request == null || householdId == null) {
      setState(() => _nothingToImport = true);
      return;
    }
    context.go(
      Uri(
        path: '/household/$householdId/recipes/scrape',
        queryParameters: {
          if (request.url != null) 'url': request.url,
        },
      ).toString(),
      extra: request.content,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(AppLocalizations.of(context)!.recipePaste)),
      body: Center(
        child: _nothingToImport
            ? Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  AppLocalizations.of(context)!.recipeImportNothingToImport,
                  textAlign: TextAlign.center,
                ),
              )
            : const CircularProgressIndicator(),
      ),
    );
  }
}
