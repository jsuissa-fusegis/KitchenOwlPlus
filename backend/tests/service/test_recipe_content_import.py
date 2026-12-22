"""Tests for KitchenOwlPlus content import: bot-check detection and the plain-text parser."""

from pathlib import Path
from types import SimpleNamespace

import pytest

from app.service import recipe_content_import as content_import
from app.service.recipe_content_import import (
    looks_like_bot_check,
    parse_duration_minutes,
    parse_recipe_text,
    recipe_text_markdown,
)
from app.service.recipe_import_formatting import Section

FIXTURES = Path(__file__).parent / "fixtures"


# --- bot-check detection -------------------------------------------------------------


@pytest.mark.parametrize("status", [403, 429])
def test_refusal_statuses_count_as_blocked(status):
    assert looks_like_bot_check(status, "")


def test_small_challenge_page_with_200_is_blocked():
    page = "<html><title>Bot Verification</title><div class='g-recaptcha'></div></html>"
    assert looks_like_bot_check(200, page)


def test_large_recipe_page_with_recaptcha_comment_form_is_not_blocked():
    page = "<html>" + "x" * 70_000 + "<div class='g-recaptcha'></div></html>"
    assert not looks_like_bot_check(200, page)


def test_plain_404_is_not_blocked():
    assert not looks_like_bot_check(404, "<html>Not found</html>")


# --- durations -----------------------------------------------------------------------


@pytest.mark.parametrize(
    "value,expected",
    [
        ("45 minutes", 45),
        ("1 hr 15 min", 75),
        ("1.5 hours", 90),
        ("2h", 120),
        ("30", 30),
        ("overnight", None),
    ],
)
def test_parse_duration_minutes(value, expected):
    assert parse_duration_minutes(value) == expected


# --- plain-text parser ---------------------------------------------------------------


def test_parse_onenote_style_with_headings():
    parsed = parse_recipe_text((FIXTURES / "onenote_with_headings.txt").read_text())

    assert parsed is not None
    assert parsed.name == "Grandma's Lentil Soup"
    assert parsed.yields == 6
    assert parsed.prep_time == 15
    assert parsed.cook_time == 45
    assert parsed.description == "Cozy winter soup. Freezes well."
    assert parsed.ingredients == [
        "1 tbsp olive oil",
        "1 onion, diced",
        "2 carrots, diced",
        "1 cup red lentils",
        "6 cups vegetable broth",
        "1 tsp cumin",
        "Juice of 1/2 lemon",
        "Salt and pepper",
    ]
    assert parsed.steps == [
        "Heat the oil in a large pot and cook the onion and carrots until soft, about 8 minutes.",
        "Add the lentils, broth and cumin. Bring to a boil.",
        "Simmer 30 minutes, until the lentils fall apart.",
        "Stir in the lemon juice and season to taste.",
    ]
    assert parsed.notes == ["Use green lentils for a chunkier soup."]


def test_parse_without_headings_uses_amount_lines_as_ingredients():
    text = """Quick Pancakes
1 cup flour
1 tbsp sugar
2 tsp baking powder
1 egg
1 cup milk
salt
Whisk the dry ingredients together.
Add the egg and milk and stir until just combined.
Cook on a hot griddle until golden on both sides.
"""
    parsed = parse_recipe_text(text)

    assert parsed.name == "Quick Pancakes"
    assert parsed.ingredients == [
        "1 cup flour",
        "1 tbsp sugar",
        "2 tsp baking powder",
        "1 egg",
        "1 cup milk",
        "salt",
    ]
    assert len(parsed.steps) == 3


def test_parse_numbered_steps_joins_wrapped_lines_and_keeps_subsections():
    text = """Pie
Ingredients:
For the crust:
- 2 cups flour
- 1 stick butter
For the filling
- 4 apples
Directions:
1. Make the crust: rub the butter
into the flour.
2. Chill 30 minutes.
Filling:
3. Slice the apples.
"""
    parsed = parse_recipe_text(text)

    assert parsed.ingredients == ["2 cups flour", "1 stick butter", "4 apples"]
    assert parsed.steps == [
        "Make the crust: rub the butter into the flour.",
        "Chill 30 minutes.",
        Section("Filling"),
        "Slice the apples.",
    ]


def test_parse_strips_bullets_and_checkboxes():
    text = "Salad\nIngredients\n☐ 1 head lettuce\n[x] 2 tomatoes\n• 1 cucumber\nSteps\n▪ Chop and toss."
    parsed = parse_recipe_text(text)

    assert parsed.ingredients == ["1 head lettuce", "2 tomatoes", "1 cucumber"]
    assert parsed.steps == ["Chop and toss."]


def test_parse_text_starting_with_heading_gets_default_name():
    parsed = parse_recipe_text("INGREDIENTS\n2 eggs\nMETHOD\nScramble.")
    assert parsed.name == "Pasted recipe"
    assert parsed.ingredients == ["2 eggs"]


def test_parse_empty_text_returns_none():
    assert parse_recipe_text("  \n\n ") is None


def test_recipe_text_markdown_combines_intro_steps_and_notes():
    parsed = parse_recipe_text((FIXTURES / "onenote_with_headings.txt").read_text())
    markdown = recipe_text_markdown(parsed)

    assert markdown.startswith("Cozy winter soup. Freezes well.\n\n1. Heat the oil")
    assert "\n4. Stir in the lemon juice" in markdown
    assert markdown.endswith("**Notes**\n\n- Use green lentils for a chunkier soup.")


# --- import pipeline -----------------------------------------------------------------


@pytest.fixture
def no_nlp(monkeypatch):
    """Skip NLP ingredient parsing and DB item lookups (not under test here)."""

    def fake_parse(ingredients, *args, **kwargs):
        yield from ()
        return [
            SimpleNamespace(name=i, originalText=i, description="", optional=False)
            for i in ingredients
        ]

    monkeypatch.setattr(content_import, "parseIngredientsStream", fake_parse)
    monkeypatch.setattr(content_import.Item, "find_name_starts_with", lambda *a: None)
    from app.service import recipe_public_scraping

    monkeypatch.setattr(recipe_public_scraping, "parseIngredientsStream", fake_parse)
    monkeypatch.setattr(
        recipe_public_scraping.Item, "find_name_starts_with", lambda *a: None
    )


def _run(gen):
    events = []
    try:
        while True:
            events.append(next(gen))
    except StopIteration as stop:
        return events, stop.value


HOUSEHOLD = SimpleNamespace(language="en", id=1)


def test_import_text_builds_recipe_result(no_nlp):
    text = (FIXTURES / "onenote_with_headings.txt").read_text()
    events, result = _run(content_import.importContentStream(HOUSEHOLD, text=text))

    assert {"status": "parsing_text"} in events
    recipe = result["recipe"]
    assert recipe["name"] == "Grandma's Lentil Soup"
    assert recipe["yields"] == 6
    assert recipe["time"] == 60  # prep + cook when no total is given
    assert recipe["source"] is None
    assert "1 cup red lentils" in result["items"]


def test_import_html_json_ld_without_source_url(no_nlp):
    html = (FIXTURES / "sectioned_recipe.html").read_text()
    _, result = _run(content_import.importContentStream(HOUSEHOLD, html=html))

    assert result["recipe"]["name"] == "Test Mushroom Pasta"
    assert "**Roast the mushrooms**" in result["recipe"]["description"]
    assert result["recipe"]["source"] is None


def test_import_html_with_source_url_keeps_it(no_nlp):
    html = (FIXTURES / "grouped_recipe.html").read_text()
    _, result = _run(
        content_import.importContentStream(
            HOUSEHOLD, html=html, source_url="https://example.com/tart/"
        )
    )

    assert result["recipe"]["source"] == "https://example.com/tart/"
    assert result["recipe"]["photo"] == "https://example.com/img/tart.jpg"


def test_use_ai_without_llm_reports_and_falls_back(no_nlp, monkeypatch):
    from app.service import recipe_public_scraping

    monkeypatch.setattr(recipe_public_scraping, "LLM_MODEL", None)
    events, result = _run(
        content_import.importContentStream(
            HOUSEHOLD, text="Toast\n1 slice bread\nToast it.", use_ai=True
        )
    )

    assert {"status": "ai_unavailable"} in events
    assert result["recipe"]["name"] == "Toast"
