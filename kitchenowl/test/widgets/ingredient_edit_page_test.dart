import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenowl/kitchenowl.dart';
import 'package:kitchenowl/models/household.dart';
import 'package:kitchenowl/models/item.dart';
import 'package:kitchenowl/models/recipe_scrape.dart';
import 'package:kitchenowl/pages/ingredient_edit_page.dart';
import 'package:material_ui/material_ui.dart';

class FakeStore extends IngredientStore {
  final List<Item> items;
  final bool online;
  final List<Item> created = [];
  final List<Item> updated = [];

  FakeStore(this.items, {this.online = true}) : super(const Household(id: 1));

  @override
  Future<List<Item>> search(String name) async => [
    for (final i in items)
      if (i.name.toLowerCase().contains(name.toLowerCase())) i,
  ];

  @override
  Future<Item?> create(Item item) async {
    if (!online) return null;
    created.add(item);
    return Item(id: 99, name: item.name, icon: item.icon);
  }

  @override
  Future<bool> update(Item item) async {
    updated.add(item);
    return online;
  }
}

void main() {
  RecipeItem? result;

  Future<void> open(
    WidgetTester tester,
    FakeStore store, {
    RecipeItem? item,
    ParsedIngredient? parsed,
    String? prep,
    String line = '2 cups smoked tempeh, crumbled',
    VoidCallback? onRemove,
  }) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    result = null;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: const [Locale('en')],
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => IngredientEditPage(
                  household: store.household,
                  line: line,
                  item: item,
                  parsed: parsed,
                  prep: prep,
                  store: store,
                  onRemove: onRemove,
                ),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
  }

  const parsed = (name: 'smoked tempeh', amount: '2 cup');

  testWidgets('a new ingredient is prefilled, saved and returned in one go', (
    tester,
  ) async {
    final store = FakeStore([]);
    await open(tester, store, parsed: parsed, prep: 'crumbled');
    await tester.tap(find.text('oz'));
    await tester.pump();
    await save(tester);

    expect(store.created.single.name, 'Smoked tempeh');
    expect(result!.id, 99);
    expect(result!.name, 'Smoked tempeh');
    expect(result!.description, '2 oz');
    expect(result!.prep, 'crumbled');
  });

  testWidgets('an existing ingredient can be picked instead', (tester) async {
    final store = FakeStore([const Item(id: 5, name: 'Tempeh', icon: 'tofu')]);
    await open(tester, store, parsed: (name: 'temp', amount: '1'));
    await tester.tap(find.text('Tempeh'));
    await tester.pumpAndSettle();
    await save(tester);

    expect(store.created, isEmpty);
    expect(store.updated, isEmpty);
    expect(result!.id, 5);
    expect(result!.icon, 'tofu');
    expect(result!.description, '1');
  });

  testWidgets('typing the name of an existing ingredient uses it', (
    tester,
  ) async {
    final store = FakeStore([const Item(id: 5, name: 'Tempeh')]);
    await open(tester, store, parsed: parsed);
    await tester.enterText(find.byType(TextField).first, 'tempeh');
    await save(tester); // before the delayed search has run
    expect(store.created, isEmpty);
    expect(result!.id, 5);
  });

  testWidgets('editing again keeps the details and can clear the prep note', (
    tester,
  ) async {
    final store = FakeStore([const Item(id: 5, name: 'Tempeh')]);
    await open(
      tester,
      store,
      item: const RecipeItem(
        id: 5,
        name: 'Tempeh',
        description: '3 oz',
        optional: true,
        originalText: 'the line',
        prep: 'crumbled',
      ),
      prep: 'crumbled',
    );
    await tester.enterText(find.byType(TextField).last, '');
    await save(tester);
    expect(result!.description, '3 oz');
    expect(result!.optional, isTrue);
    expect(result!.originalText, 'the line');
    expect(result!.prep, isNull);
  });

  testWidgets('an extra ingredient starts empty and has no original line', (
    tester,
  ) async {
    final store = FakeStore([const Item(id: 7, name: 'Lime')]);
    await open(tester, store, line: '');
    expect(find.text('Original text'), findsNothing);
    await save(tester); // does nothing without a name
    expect(find.byType(IngredientEditPage), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'lim');
    await tester.pumpAndSettle(const Duration(milliseconds: 400));
    await tester.tap(find.text('Lime'));
    await tester.pump();
    await tester.tap(find.text('2'));
    await tester.pump();
    await save(tester);
    expect(result!.id, 7);
    expect(result!.description, '2');
    expect(result!.originalText, isNull);
  });

  testWidgets('stays open when the ingredient cannot be saved', (tester) async {
    await open(tester, FakeStore([], online: false), parsed: parsed);
    await save(tester);
    expect(find.byType(IngredientEditPage), findsOneWidget);
    expect(result, isNull);
  });

  testWidgets('an ingredient of a saved recipe can be renamed or removed', (
    tester,
  ) async {
    const item = RecipeItem(id: 5, name: 'Onion', description: '1');
    final store = FakeStore([const Item(id: 5, name: 'Onion')]);
    var removed = false;
    await open(
      tester,
      store,
      item: item,
      line: '',
      onRemove: () => removed = true,
    );
    await tester.enterText(find.byType(TextField).first, 'Red onion');
    await save(tester);
    expect(store.created.single.name, 'Red onion');
    expect(result!.name, 'Red onion');
    expect(result!.description, '1');
    expect(removed, isFalse);

    await open(
      tester,
      store,
      item: item,
      line: '',
      onRemove: () => removed = true,
    );
    await tester.tap(find.text('Remove from recipe'));
    await tester.pumpAndSettle();
    expect(removed, isTrue);
    expect(result, isNull);
    expect(find.byType(IngredientEditPage), findsNothing);
  });
}
