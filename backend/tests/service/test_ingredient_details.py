"""KitchenOwlPlus: preparation notes from ingredient parsing."""

from app.service.ingredient_parsing import (
    IngredientParsingResult,
    ingredientDetails,
    parseNLP,
)


def test_nlp_extracts_preparation():
    [garlic] = parseNLP(["3 cloves garlic, minced"])
    assert garlic.originalText == "3 cloves garlic, minced"
    assert garlic.name == "garlic"
    assert garlic.preparation == "minced"


def test_nlp_without_preparation():
    [onion] = parseNLP(["1 onion"])
    assert onion.preparation is None


def test_nlp_amounts_use_the_apps_unit_names():
    amounts = [
        i.description
        for i in parseNLP(["8 oz tempeh", "2 cups salsa", "1 tsp salt", "2 tbsp oil"])
    ]
    assert amounts == ["8 oz", "2 cups", "1 teaspoon", "2 tablespoons"]


def test_ingredient_details_has_what_was_read_from_each_line():
    parsed = [
        IngredientParsingResult(
            "3 cloves garlic, minced", "garlic", "3 cloves", preparation="minced"
        ),
        IngredientParsingResult("1 onion", "onion", "1 "),
        IngredientParsingResult("Salt to taste", "Salt", ""),
        IngredientParsingResult("???", None, None),
    ]
    assert ingredientDetails(parsed) == {
        "3 cloves garlic, minced": {
            "name": "garlic",
            "amount": "3 cloves",
            "prep": "minced",
        },
        "1 onion": {"name": "onion", "amount": "1"},
        "Salt to taste": {"name": "Salt"},
    }
