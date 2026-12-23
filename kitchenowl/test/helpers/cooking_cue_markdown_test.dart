// KitchenOwlPlus: temperature and time highlighting in recipe steps.
import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenowl/helpers/cooking_cue_markdown.dart';
import 'package:markdown/markdown.dart' as md;

/// (tag, text) for every highlighted span in [text].
List<(String, String)> cues(String text) {
  final doc = md.Document(
    extensionSet: md.ExtensionSet(
      md.ExtensionSet.gitHubWeb.blockSyntaxes,
      md.ExtensionSet.gitHubWeb.inlineSyntaxes + cookingCueSyntaxes(),
    ),
    encodeHtml: false,
  );
  final out = <(String, String)>[];
  void walk(List<md.Node>? nodes) {
    for (final n in nodes ?? const <md.Node>[]) {
      if (n is md.Element) {
        if (n.tag == cookTempTag || n.tag == cookTimeTag) {
          out.add((n.tag == cookTempTag ? 'temp' : 'time', n.textContent));
        } else {
          walk(n.children);
        }
      }
    }
  }

  walk(doc.parseLines([text]));
  return out;
}

void main() {
  test("temperatures", () {
    expect(cues("Preheat the oven to 350°F."), [('temp', '350°F')]);
    expect(cues("Bake at 180 °C"), [('temp', '180 °C')]);
    expect(cues("Heat to 350-375°"), [('temp', '350-375°')]);
    expect(cues("Set the oven to 425 degrees F"), [('temp', '425 degrees F')]);
    expect(cues("Roast at 425F"), [('temp', '425F')]);
    expect(cues("Cook over medium-high heat"), [('temp', 'medium-high heat')]);
    expect(cues("Bring to low heat"), [('temp', 'low heat')]);
  });

  test("times", () {
    expect(cues("Simmer for 10 minutes."), [('time', '10 minutes')]);
    expect(cues("Bake 1-2 hours"), [('time', '1-2 hours')]);
    expect(cues("Roast 1 hour 15 minutes"), [('time', '1 hour 15 minutes')]);
    expect(cues("Blend 30 sec"), [('time', '30 sec')]);
    expect(cues("Rest a few minutes"), [('time', 'a few minutes')]);
    expect(cues("Chill overnight"), [('time', 'overnight')]);
    expect(cues("Cook 5 to 7 mins"), [('time', '5 to 7 mins')]);
    expect(cues("Microwave for ½ minute"), [('time', '½ minute')]);
  });

  test("both in one step", () {
    expect(cues("Bake at 400°F for 25 minutes, then broil 2 minutes."), [
      ('temp', '400°F'),
      ('time', '25 minutes'),
      ('time', '2 minutes'),
    ]);
  });

  test("things that aren't temperatures or times", () {
    expect(cues("Add 2 C flour"), isEmpty); // cups
    expect(cues("Add 2 cups and 1 tsp salt"), isEmpty);
    expect(cues("Use 350 g pasta"), isEmpty);
    expect(cues("Serves 4"), isEmpty);
    expect(cues("Determine seasoning"), isEmpty);
  });

  test("ingredient chips and links still work", () {
    expect(cues("Add @garlic and cook 2 minutes"), [('time', '2 minutes')]);
  });
}
