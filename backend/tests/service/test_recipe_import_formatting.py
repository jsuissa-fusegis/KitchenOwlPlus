"""Tests for the KitchenOwlPlus recipe import clean-up (recipe_import_formatting)."""

from pathlib import Path
from types import SimpleNamespace

import pytest

from app.service import recipe_public_scraping
from app.service.recipe_import_formatting import (
    Section,
    clean_ingredients,
    format_instructions,
    is_section_header,
    scraped_instructions,
    steps_from_schema,
)

FIXTURES = Path(__file__).parent / "fixtures"


@pytest.mark.parametrize(
    "line,expected",
    [
        ("Dough:", True),
        ("For the sauce:", True),
        ("  Topping:  ", True),
        ("1 cup flour", False),
        ("Salt: to taste", False),  # colon not at the end
        (
            "Mix together all of the following dry ingredients in a bowl:",
            False,
        ),  # too long
        ("Step 2:", False),  # has a digit; handled as numbering, not a label
        (":", False),
    ],
)
def test_is_section_header(line, expected):
    assert is_section_header(line) is expected


def test_clean_ingredients_drops_labels_and_blanks():
    assert clean_ingredients(
        ["Dough:", "1 cup flour", "", "  ", "Filling:", "2 eggs"]
    ) == [
        "1 cup flour",
        "2 eggs",
    ]


def test_format_instructions_numbers_steps_as_separate_markdown_lines():
    assert format_instructions(["Chop onions.", "Fry them.", "Serve."]) == (
        "1. Chop onions.\n2. Fry them.\n3. Serve."
    )


def test_format_instructions_strips_existing_numbering():
    assert format_instructions(["1. Chop.", "Step 2: Fry.", "3) Serve."]) == (
        "1. Chop.\n2. Fry.\n3. Serve."
    )


def test_format_instructions_renders_section_labels_as_bold_blocks():
    result = format_instructions(
        ["Preheat.", "Dough:", "Mix.", "Chill.", "Topping:", "Bake."]
    )
    assert result == (
        "1. Preheat.\n\n**Dough**\n\n2. Mix.\n3. Chill.\n\n**Topping**\n\n4. Bake."
    )


def test_format_instructions_single_step_stays_plain():
    assert format_instructions(["Bake it"]) == "Bake it"
    assert format_instructions(["", "  "]) == ""


def test_scraped_instructions_falls_back_to_instructions_string():
    scraper = SimpleNamespace(instructions=lambda: "Chop.\nFry.")
    assert scraped_instructions(scraper) == "1. Chop.\n2. Fry."


def test_scrape_grouped_recipe_end_to_end(monkeypatch):
    """Real recipe-scrapers parsing of a WPRM-style page, through KitchenOwl's scrape path."""

    def fake_parse(ingredients, *args, **kwargs):
        # Skip NLP parsing (heavy, not under test). Echo lines so the filtering is visible.
        yield from ()
        return [
            SimpleNamespace(name=i, originalText=i, description="", optional=False)
            for i in ingredients
        ]

    monkeypatch.setattr(recipe_public_scraping, "parseIngredientsStream", fake_parse)
    monkeypatch.setattr(
        recipe_public_scraping.Item, "find_name_starts_with", lambda *a: None
    )

    html = (FIXTURES / "grouped_recipe.html").read_text()
    result = recipe_public_scraping.scrapeHTML(
        "https://example.com/tart/", html, SimpleNamespace(language="en", id=1)
    )

    assert result is not None
    recipe = result["recipe"]
    assert recipe["name"] == "Test Apple Tart"
    assert recipe["yields"] == 8
    assert recipe["photo"] == "https://example.com/img/tart.jpg"
    assert recipe["description"] == (
        "A synthetic tart for tests.\n\n"
        "1. Preheat oven to 375F.\n\n"
        "**Dough**\n\n"
        "2. Mix flour and yolks.\n3. Chill for 30 minutes.\n\n"
        "**Topping**\n\n"
        "4. Arrange the apples and bake 40 minutes."
    )
    assert list(result["items"]) == [
        "1 1/3 cup flour",
        "3 egg yolks",
        "2 apples (sliced)",
    ]


def test_format_instructions_with_explicit_sections():
    assert format_instructions(
        [Section("Roast"), "Heat oven.", "Roast.", Section("Pasta"), "Boil."]
    ) == ("**Roast**\n\n1. Heat oven.\n2. Roast.\n\n**Pasta**\n\n3. Boil.")


def test_steps_from_schema_returns_none_without_sections():
    assert steps_from_schema([{"@type": "HowToStep", "text": "Boil."}]) is None
    assert steps_from_schema("Boil.") is None


def test_steps_from_schema_keeps_titles_and_cleans_html():
    data = [
        {"@type": "HowToStep", "text": "Prep."},
        {
            "@type": "HowToSection",
            "name": "Sauce &amp; dip",
            "itemListElement": [
                {"@type": "HowToStep", "text": "Stir <b>well</b>."},
                "Season.",
            ],
        },
    ]
    assert steps_from_schema(data) == [
        "Prep.",
        Section("Sauce & dip"),
        "Stir well.",
        "Season.",
    ]


def test_scrape_sectioned_recipe_end_to_end(monkeypatch):
    """HowToSection titles become bold headings, not numbered steps."""

    def fake_parse(ingredients, *args, **kwargs):
        yield from ()
        return [
            SimpleNamespace(name=i, originalText=i, description="", optional=False)
            for i in ingredients
        ]

    monkeypatch.setattr(recipe_public_scraping, "parseIngredientsStream", fake_parse)
    monkeypatch.setattr(
        recipe_public_scraping.Item, "find_name_starts_with", lambda *a: None
    )

    html = (FIXTURES / "sectioned_recipe.html").read_text()
    result = recipe_public_scraping.scrapeHTML(
        "https://example.com/pasta/", html, SimpleNamespace(language="en", id=1)
    )

    assert result is not None
    assert result["recipe"]["description"] == (
        "A synthetic pasta for tests.\n\n"
        "**Roast the mushrooms**\n\n"
        "1. Heat the oven to 200°C.\n"
        "2. Roast the mushrooms for 25 minutes.\n\n"
        "**Cook the pasta**\n\n"
        "3. Boil the pasta."
    )
