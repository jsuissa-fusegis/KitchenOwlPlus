import pytest

from app.util.description_merger import merge
from app.util.unit_forms import fit_units


@pytest.mark.parametrize(
    "des,added,result",
    [
        ("1 cup", "2 cups", "3 cups"),
        ("2 cups", "1 cup", "3 cups"),
        ("1/2 cup", "1/2 cups", "1 cup"),
        ("1/4 cups", "1/4 cup", "0.5 cup"),
        ("1 oz", "2 ounces", "3 oz"),
        ("1 ounce", "2 oz.", "3 ounces"),
        ("1 tsp", "2 teaspoons", "3 tsp"),
        ("1 tablespoon", "1 Tbsp", "2 tablespoons"),
        ("1 lb", "2 pounds", "3 lb"),
        ("1 cup", "1 teaspoon", "1 cup, 1 teaspoon"),
        ("1 oz", "1 fl oz", "1 oz, 1 fl oz"),
        ("1 clove", "2 cloves", "3 cloves"),
        ("cup", "cup", "2 cups"),
        # Mixed numbers are one number
        ("1½ cups", "1 cup", "2.5 cups"),
        ("1 1/2 cups", "1 ½ cup", "3 cups"),
        ("200g, 1 cup", "2 cups, 100g", "300g, 3 cups"),
        # What the app sends when two lines of a recipe use one ingredient
        ("1 cup", "2 tbsp, 1 tbsp", "1 cup, 3 tbsp"),
    ],
)
def test_units_that_mean_the_same_add_up(des, added, result):
    assert merge(des, added) == result


@pytest.mark.parametrize(
    "text,result",
    [
        ("2 cup", "2 cups"),
        ("1 cups", "1 cup"),
        ("1/2 cups", "1/2 cup"),
        ("3/2 tablespoon", "3/2 tablespoons"),
        ("1 1/2 cup", "1 1/2 cups"),
        ("1½ cup", "1½ cups"),
        ("½ cups", "½ cup"),
        ("1,5 cup", "1,5 cups"),
        ("1-2 cup", "1-2 cups"),
        ("2 cup, heaped", "2 cups, heaped"),
        ("2 pinch", "2 pinches"),
        ("8 oz", "8 oz"),
        ("2 Cups", "2 Cups"),
        # Left alone: free text, unknown units, nothing to go by
        ("2 cup measures", "2 cup measures"),
        ("1 bag of cups", "1 bag of cups"),
        ("2 Gouda", "2 Gouda"),
        ("cup", "cup"),
        ("200g", "200g"),
        ("1/0 cup", "1/0 cup"),
        ("", ""),
    ],
)
def test_singular_or_plural_fits_the_number(text, result):
    assert fit_units(text) == result
