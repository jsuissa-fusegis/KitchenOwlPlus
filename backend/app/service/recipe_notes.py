"""Recipe notes from page HTML (KitchenOwlPlus fork).

Structured recipe data (schema.org JSON-LD), which recipe-scrapers reads, has no field
for the cook's notes ("*Cashew Cream: blend 1 cup cashews with 1 cup water..."), so
imports used to drop them. This module finds them in the page HTML instead:

1. containers used by common recipe plugins (WP Recipe Maker, Tasty Recipes,
   Mediavine Create, ...), plus the ``data-kitchenowl-notes`` element the bookmarklet adds;
2. otherwise a "Notes" heading inside a recipe card, and the text after it.

Comment sections are skipped so readers' comments never end up in a recipe.
"""

from __future__ import annotations

import re

from bs4 import BeautifulSoup, Tag

# Containers that hold only the notes. Order = preference.
_NOTES_SELECTORS = [
    "[data-kitchenowl-notes]",
    ".wprm-recipe-notes",
    ".tasty-recipes-notes-body",
    ".tasty-recipes-notes",
    ".mv-create-notes-content",
    ".mv-create-notes",
    ".recipe-notes",
    ".recipe-card-notes",
    ".wpzoom-recipe-card-notes",
    ".cookbook-notes",
]

# Recipe cards in which a "Notes" heading is trusted.
_CARD_SELECTORS = [
    ".wprm-recipe-container",
    ".wprm-recipe",
    ".tasty-recipes",
    ".mv-create-card",
    ".recipe-card",
    ".recipe-card-container",
    "[itemtype*='schema.org/Recipe']",
    ".recipe",
]

_COMMENTS_RE = re.compile(r"comment", re.IGNORECASE)
_NOTES_HEADING_RE = re.compile(
    r"^(?:recipe |cook'?s |chef'?s )?(?:notes?|tips?)\s*:?$", re.IGNORECASE
)
_HEADING_TAGS = {"h1", "h2", "h3", "h4", "h5", "h6"}

# Notes are short; anything longer is probably the article, not the notes.
_MAX_LINES = 30
_MAX_CHARS = 4000


def _in_comments(tag: Tag) -> bool:
    for parent in [tag, *tag.parents]:
        if not isinstance(parent, Tag):
            continue
        ident = " ".join([parent.get("id") or "", *(parent.get("class") or [])])
        if _COMMENTS_RE.search(ident):
            return True
    return False


def _lines(text: str) -> list[str]:
    lines = [re.sub(r"\s+", " ", line).strip() for line in text.splitlines()]
    return [line for line in lines if line]


def _clean(lines: list[str]) -> list[str]:
    # Drop the container's own "Notes" heading.
    while lines and _NOTES_HEADING_RE.match(lines[0]):
        lines = lines[1:]
    out: list[str] = []
    total = 0
    for line in lines[:_MAX_LINES]:
        total += len(line)
        if total > _MAX_CHARS:
            break
        out.append(line)
    return out


def _is_heading(tag: Tag) -> bool:
    if tag.name in _HEADING_TAGS:
        return True
    # <p><strong>Notes</strong></p> style headings
    text = tag.get_text(" ", strip=True)
    strong = tag.find(["strong", "b"])
    return bool(strong and strong.get_text(" ", strip=True) == text and len(text) < 40)


def _after_heading(heading: Tag) -> list[str]:
    """Text of the elements following a "Notes" heading, up to the next heading."""
    # A heading wrapped in e.g. <div><h3>Notes</h3></div>: walk from the wrapper
    # when the heading has no following siblings of its own.
    node: Tag = heading
    while node.find_next_sibling() is None and isinstance(node.parent, Tag):
        node = node.parent
    lines: list[str] = []
    for sibling in node.find_next_siblings():
        if _is_heading(sibling):
            break
        lines += _lines(sibling.get_text("\n"))
        if len(lines) >= _MAX_LINES:
            break
    return lines


def extract_recipe_notes(html: str) -> list[str]:
    """Return the recipe's note lines found in ``html`` (empty if none)."""
    if not html or "<" not in html:
        return []
    soup = BeautifulSoup(html, "html.parser")
    for tag in soup(["script", "style", "noscript", "template"]):
        tag.decompose()

    for selector in _NOTES_SELECTORS:
        for container in soup.select(selector):
            if _in_comments(container):
                continue
            lines = _clean(_lines(container.get_text("\n")))
            if lines:
                return lines

    for card_selector in _CARD_SELECTORS:
        for card in soup.select(card_selector):
            if _in_comments(card):
                continue
            for heading in card.find_all(True):
                if not isinstance(heading, Tag) or heading.find(_HEADING_TAGS):
                    continue
                # Any element whose whole text is "Notes" (h3, <p><strong>,
                # <div class="title">...); the exact match keeps this safe.
                if not _NOTES_HEADING_RE.match(heading.get_text(" ", strip=True)):
                    continue
                lines = _clean(_after_heading(heading))
                if lines:
                    return lines
    return []


def notes_markdown(lines: list[str]) -> str:
    """Notes as a Markdown section, matching the plain-text importer's format."""
    if not lines:
        return ""
    # A leading "*" is a footnote marker on recipe sites, not Markdown emphasis.
    items = [re.sub(r"^\*", r"\\*", line) for line in lines]
    return "**Notes**\n\n" + "\n".join(f"- {line}" for line in items)


def append_notes(description: str, html: str) -> str:
    """Add the page's notes to a scraped description, unless they're already in it."""
    lines = extract_recipe_notes(html)
    if not lines or "**Notes**" in description:
        return description
    section = notes_markdown(lines)
    return f"{description.rstrip()}\n\n{section}" if description.strip() else section
