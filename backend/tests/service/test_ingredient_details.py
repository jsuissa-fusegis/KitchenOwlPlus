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


def test_ingredient_details_only_lists_ingredients_with_prep():
    parsed = [
        IngredientParsingResult(
            "3 cloves garlic, minced", "garlic", "3 cloves", preparation="minced"
        ),
        IngredientParsingResult("1 onion", "onion", "1"),
    ]
    assert ingredientDetails(parsed) == {"3 cloves garlic, minced": {"prep": "minced"}}
