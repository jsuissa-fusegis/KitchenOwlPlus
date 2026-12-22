"""KitchenOwlPlus: recipe notes taken from page HTML (synthetic fixtures)."""

from app.service.recipe_notes import append_notes, extract_recipe_notes, notes_markdown

WPRM = """
<div class="wprm-recipe-container"><div class="wprm-recipe">
  <h2>Test Ragu</h2>
  <div class="wprm-recipe-notes-container">
    <h3 class="wprm-recipe-header">Notes</h3>
    <div class="wprm-recipe-notes">
      <span>*Cashew Cream: blend 1 cup cashews with 1 cup water.</span><br>
      <span>Makes 12 cups.</span>
    </div>
  </div>
</div></div>
"""

HEADING_IN_CARD = """
<article>
  <p>Long story about mushrooms.</p>
  <div class="recipe-card">
    <h2>Test Ragu</h2>
    <ul><li>1 lb mushrooms</li></ul>
    <h3>Notes</h3>
    <p>*Cashew Cream: blend 1 cup cashews with 1 cup water.</p>
    <p>Makes 12 cups.</p>
    <h3>Nutrition</h3>
    <p>Calories: 100</p>
  </div>
</article>
"""

STRONG_HEADING = """
<div class="tasty-recipes">
  <p><strong>Notes:</strong></p>
  <p>Freezes well.</p>
</div>
"""

COMMENTS_ONLY = """
<div class="recipe-card"><h2>Test</h2></div>
<div id="comments">
  <div class="comment"><h4>Notes</h4><p>I added bacon!</p></div>
</div>
"""

BOOKMARKLET = (
    '<script type="application/ld+json">{"@type":"Recipe"}</script>\n'
    "<div data-kitchenowl-notes>*Cashew Cream: blend.<br>Makes 12 cups.</div>"
)


def test_wprm_notes_container():
    assert extract_recipe_notes(WPRM) == [
        "*Cashew Cream: blend 1 cup cashews with 1 cup water.",
        "Makes 12 cups.",
    ]


def test_notes_heading_in_recipe_card_stops_at_next_heading():
    assert extract_recipe_notes(HEADING_IN_CARD) == [
        "*Cashew Cream: blend 1 cup cashews with 1 cup water.",
        "Makes 12 cups.",
    ]


def test_strong_notes_heading():
    assert extract_recipe_notes(STRONG_HEADING) == ["Freezes well."]


def test_comment_notes_are_ignored():
    assert extract_recipe_notes(COMMENTS_ONLY) == []


def test_bookmarklet_notes_element():
    assert extract_recipe_notes(BOOKMARKLET) == [
        "*Cashew Cream: blend.",
        "Makes 12 cups.",
    ]


def test_no_notes():
    assert extract_recipe_notes("<div class='recipe-card'><h2>Soup</h2></div>") == []
    assert extract_recipe_notes("") == []
    assert extract_recipe_notes("plain text") == []


def test_notes_markdown_escapes_footnote_star():
    assert notes_markdown(["*Cashew Cream: blend.", "Makes 12 cups."]) == (
        "**Notes**\n\n- \\*Cashew Cream: blend.\n- Makes 12 cups."
    )


def test_append_notes():
    assert append_notes("1. Cook.", WPRM).startswith("1. Cook.\n\n**Notes**\n\n- ")
    # no duplicate section, nothing added without notes
    assert append_notes("x\n\n**Notes**\n\n- y", WPRM) == "x\n\n**Notes**\n\n- y"
    assert append_notes("1. Cook.", "<p>hi</p>") == "1. Cook."


def test_scrape_adds_notes_to_description(monkeypatch):
    from types import SimpleNamespace

    from app.service import recipe_public_scraping
    from tests.service.test_recipe_public_scraping import _Scraper

    monkeypatch.setattr(
        recipe_public_scraping, "scrape_html", lambda *a, **k: _Scraper()
    )
    result = recipe_public_scraping.scrapeHTML(
        "https://example.com/ragu", WPRM, SimpleNamespace(language="en", id=1)
    )
    assert result["recipe"]["description"] == (
        "A cake\n\nBake it\n\n**Notes**\n\n"
        "- \\*Cashew Cream: blend 1 cup cashews with 1 cup water.\n- Makes 12 cups."
    )
