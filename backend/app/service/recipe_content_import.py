"""Import recipes from content the user provides (KitchenOwlPlus fork).

Some sites answer server-side fetches with a CAPTCHA / bot check. We respect that and don't
try to get around it. Instead the user sends us the content themselves:

- ``html``: a page's markup, typically just its schema.org JSON-LD from the bookmarklet. It goes
  through the same recipe-scrapers path as a URL import.
- ``text``: free-form text such as a OneNote page or a copy-paste. It's parsed by a heuristic
  plain-text parser, or optionally by the configured LLM (paid API; opt-in per request).

Results have the same shape as a URL import (``{"recipe": ..., "items": ...}``), so clients
reuse the existing review-and-save flow.
"""

from __future__ import annotations

import html as html_lib
import re
from collections.abc import Generator
from dataclasses import dataclass, field
from typing import Any

from app.models import Household, Item, Recipe
from app.service.ingredient_parsing import ingredientDetails, parseIngredientsStream
from app.service.recipe_import_formatting import (
    Section,
    clean_ingredients,
    format_instructions,
    is_section_header,
)

# Input caps keep parsing cheap and bound LLM token spend. The bookmarklet sends only JSON-LD
# (a few KB), and a long OneNote recipe is well under 20 KB of text.
MAX_HTML_CHARS = 1_000_000
MAX_TEXT_CHARS = 100_000

# recipe-scrapers needs *some* URL to pick a scraper; used when the user gave no source URL.
_PLACEHOLDER_URL = "https://pasted-recipe.invalid/"

# ---------------------------------------------------------------------------
# Bot-check detection
# ---------------------------------------------------------------------------

_BOT_CHECK_MARKERS = (
    "bot verification",
    "verifying that you are not a robot",
    "verify you are human",
    "are you a robot",
    "security verification",
    "checking your browser",
    "challenges.cloudflare.com",
    "cf-chl-",
    "g-recaptcha",
    "grecaptcha",
    "hcaptcha",
    "captcha-delivery.com",  # DataDome
    "px-captcha",  # PerimeterX
)

# Real recipe pages are large; challenge pages are small. This avoids false positives from
# recipe pages that merely embed reCAPTCHA in a comment form.
_MAX_CHALLENGE_PAGE_CHARS = 60_000


def looks_like_bot_check(status_code: int, body: str) -> bool:
    """Return True if a fetch result looks like the site refused an automated request.

    403/429 count as a refusal on their own. Other statuses (including 200, which some
    challenge pages use) need a known challenge marker in a small page.
    """
    if status_code in (403, 429):
        return True
    if len(body) > _MAX_CHALLENGE_PAGE_CHARS:
        return False
    lowered = body.lower()
    return any(marker in lowered for marker in _BOT_CHECK_MARKERS)


# ---------------------------------------------------------------------------
# Plain-text recipe parser
# ---------------------------------------------------------------------------

_INGREDIENTS, _STEPS, _NOTES = "ingredients", "steps", "notes"

_HEADING_RE = {
    _INGREDIENTS: re.compile(
        r"^(ingredients?|ingredient list|what you('ll)? need|you('ll)? need|shopping list)$"
    ),
    _STEPS: re.compile(
        r"^(instructions?|directions?|method|steps?|preparation|procedure|"
        r"how to make( it)?|to make)$"
    ),
    _NOTES: re.compile(r"^(notes?|tips?|cook'?s notes?|variations?)$"),
}

# Bullets, checkboxes (OneNote to-do tags copy as ☐/☑ or [ ]/[x]) and similar line prefixes.
_BULLET_RE = re.compile(r"^\s*(?:[•·▪◦○●■□☐☑☒✓✔➢►\-*–—]+|\[[ xX]?\])\s*")
_NUMBERED_RE = re.compile(r"^\s*(?:step\s*)?\d+\s*[.):\-]\s+", re.IGNORECASE)

_UNICODE_FRACTIONS = "½⅓⅔¼¾⅕⅖⅗⅘⅙⅚⅛⅜⅝⅞"
# An ingredient line usually starts with an amount ("2", "1/2", "½", "1-2") or a
# well-known no-amount phrase.
_INGREDIENT_START_RE = re.compile(
    rf"^(?:\d|[{_UNICODE_FRACTIONS}]|(?:a|an|one|two|three|half a|a few|"
    r"pinch|a pinch|handful|a handful|dash|a dash|splash|a splash|"
    r"salt and pepper|salt & pepper)\b)",
    re.IGNORECASE,
)

_YIELD_RE = re.compile(
    r"^(?:serves|servings|yield|yields|makes|portions)\s*:?\s*(?:about\s*)?(\d+)",
    re.IGNORECASE,
)
_TIME_RE = re.compile(
    r"^(prep(?:aration)?|cook(?:ing)?|bake|baking|total)(?:\s*time)?\s*:\s*(.+)$",
    re.IGNORECASE,
)
_DURATION_PART_RE = re.compile(
    r"(\d+(?:[.,]\d+)?)\s*(h(?:ours?|rs?)?|m(?:in(?:ute)?s?)?)\b", re.IGNORECASE
)


@dataclass
class ParsedTextRecipe:
    """Intermediate result of :func:`parse_recipe_text`."""

    name: str
    description: str = ""
    ingredients: list[str] = field(default_factory=list)
    steps: list[str | Section] = field(default_factory=list)
    notes: list[str] = field(default_factory=list)
    yields: int | None = None
    prep_time: int | None = None
    cook_time: int | None = None
    time: int | None = None


def parse_duration_minutes(value: str) -> int | None:
    """Parse "1 hr 15 min", "45 minutes", "1.5 hours" or a bare "30" into minutes."""
    total = 0.0
    found = False
    for amount, unit in _DURATION_PART_RE.findall(value):
        number = float(amount.replace(",", "."))
        total += number * 60 if unit.lower().startswith("h") else number
        found = True
    if not found:
        bare = re.match(r"^\s*(\d+)\s*$", value)
        if not bare:
            return None
        total = float(bare.group(1))
    return round(total) or None


def _strip_bullet(line: str) -> str:
    return _BULLET_RE.sub("", line, count=1).strip()


def _heading_kind(line: str) -> str | None:
    """Classify a line as a section heading ("Ingredients:", "DIRECTIONS", "Method -")."""
    text = line.strip().rstrip(":-–—").strip().lower()
    text = re.sub(r"\s*\(.*\)$", "", text)  # "Ingredients (serves 4)"
    for kind, pattern in _HEADING_RE.items():
        if pattern.match(text):
            return kind
    return None


def _looks_like_ingredient(line: str) -> bool:
    return bool(_INGREDIENT_START_RE.match(line)) and len(line) <= 120


def _merge_numbered_steps(lines: list[str]) -> list[str | Section]:
    """Turn step lines into steps and section titles.

    If the source numbers its steps, unnumbered lines that follow a step are continuation
    text (wrapped paragraphs) and are joined into that step. Otherwise each line is a step.
    """
    numbered = any(_NUMBERED_RE.match(line) for line in lines)
    steps: list[str | Section] = []
    for line in lines:
        if is_section_header(line) or (
            _heading_kind(line) is None and _is_subheading(line)
        ):
            steps.append(Section(line.rstrip(":").strip()))
        elif (
            numbered
            and not _NUMBERED_RE.match(line)
            and steps
            and isinstance(steps[-1], str)
        ):
            steps[-1] = f"{steps[-1]} {line}"
        else:
            steps.append(_NUMBERED_RE.sub("", line).strip())
    return steps


def _is_subheading(line: str) -> bool:
    # "For the sauce" without a colon is still a sub-heading.
    return bool(re.match(r"^for the\b", line, re.IGNORECASE)) and len(line) <= 40


def parse_recipe_text(text: str) -> ParsedTextRecipe | None:
    """Parse free-form recipe text (e.g. a OneNote page) into a recipe.

    It recognizes "Ingredients" / "Directions"-style headings (any case, optional colon),
    "Serves 4" and "Prep time: 20 min" metadata, and bullets, checkboxes and numbering. Without
    headings, the first block of lines that start with an amount ("2 cups ...") counts as the
    ingredients, and the lines after it as the steps. Returns None for empty input.
    """
    raw_lines = [_strip_bullet(line) for line in text.replace("\r\n", "\n").split("\n")]
    if not any(raw_lines):
        return None

    recipe = ParsedTextRecipe(name="")
    content: list[str] = []  # lines left after pulling out metadata
    for line in raw_lines:
        if (m := _YIELD_RE.match(line)) and recipe.yields is None:
            recipe.yields = int(m.group(1))
            continue
        if m := _TIME_RE.match(line):
            minutes = parse_duration_minutes(m.group(2))
            kind = m.group(1).lower()
            if kind.startswith("prep"):
                recipe.prep_time = minutes
            elif kind.startswith("total"):
                recipe.time = minutes
            else:
                recipe.cook_time = minutes
            continue
        content.append(line)

    # Title: first non-empty line, unless the text starts straight with a heading.
    first = next((i for i, line in enumerate(content) if line), None)
    if first is not None and _heading_kind(content[first]) is None:
        recipe.name = content[first][:128]
        content = content[first + 1 :]

    sections: dict[str, list[str]] = {
        "intro": [],
        _INGREDIENTS: [],
        _STEPS: [],
        _NOTES: [],
    }
    if any(_heading_kind(line) for line in content):
        current = "intro"
        for line in content:
            kind = _heading_kind(line)
            if kind:
                current = kind
            elif line:
                sections[current].append(line)
    else:
        _split_without_headings(content, sections)

    recipe.ingredients = clean_ingredients(
        [i for i in sections[_INGREDIENTS] if not _is_subheading(i)]
    )
    recipe.steps = _merge_numbered_steps(sections[_STEPS])

    recipe.notes = sections[_NOTES]
    recipe.description = "\n\n".join(sections["intro"])
    if not recipe.name:
        recipe.name = "Pasted recipe"
    return recipe


def _split_without_headings(content: list[str], sections: dict[str, list[str]]) -> None:
    """Fallback split for text without headings: intro / ingredient block / steps."""
    start = next(
        (i for i, line in enumerate(content) if _looks_like_ingredient(line)), None
    )
    if start is None:
        sections[_STEPS].extend(line for line in content if line)
        return
    end = start
    for i in range(start, len(content)):
        line = content[i]
        # Blank lines and short amount-less lines ("salt", "For the sauce") can sit inside
        # the ingredient block.
        if (
            not line
            or _looks_like_ingredient(line)
            or (len(line) <= 30 and not line.endswith("."))
        ):
            if line:
                end = i
            continue
        break
    sections["intro"].extend(line for line in content[:start] if line)
    sections[_INGREDIENTS].extend(line for line in content[start : end + 1] if line)
    sections[_STEPS].extend(line for line in content[end + 1 :] if line)


def recipe_text_markdown(parsed: ParsedTextRecipe) -> str:
    """Build the recipe description: intro, numbered steps, then notes as a bullet list."""
    parts = [parsed.description.strip(), format_instructions(parsed.steps)]
    if parsed.notes:
        parts.append("**Notes**\n\n" + "\n".join(f"- {n}" for n in parsed.notes))
    return "\n\n".join(part for part in parts if part)


# ---------------------------------------------------------------------------
# Import pipeline
# ---------------------------------------------------------------------------


def _match_items(parsed_ingredients: list[Any], household: Household) -> dict[str, Any]:
    """Match parsed ingredients to household items, like the URL import does."""
    items: dict[str, Any] = {}
    for ingredient in parsed_ingredients:
        name = ingredient.name if ingredient.name else ingredient.originalText or ""
        item = Item.find_name_starts_with(household.id, name)
        if item:
            items[ingredient.originalText] = item.obj_to_dict() | {
                "description": ingredient.description,
                "optional": ingredient.optional,
            }
        else:
            items[ingredient.originalText] = None
    return items


def importTextStream(
    text: str, household: Household, source_url: str | None = None
) -> Generator[dict[str, Any], None, dict[str, Any] | None]:
    """Heuristically import a plain-text recipe. Yields status events like scrapeStream."""
    yield {"status": "parsing_text"}
    parsed = parse_recipe_text(text)
    if not parsed:
        return None

    recipe = Recipe()
    recipe.name = parsed.name
    recipe.description = recipe_text_markdown(parsed)
    recipe.yields = parsed.yields
    recipe.prep_time = parsed.prep_time
    recipe.cook_time = parsed.cook_time
    recipe.time = parsed.time or (
        (parsed.prep_time or 0) + (parsed.cook_time or 0) or None
    )
    recipe.source = source_url

    parsed_ingredients = yield from parseIngredientsStream(
        parsed.ingredients, household.language, "", household
    )
    return {
        "recipe": recipe.obj_to_dict(),
        "items": _match_items(parsed_ingredients, household),
        "ingredient_details": ingredientDetails(parsed_ingredients),
    }


def importContentStream(
    household: Household,
    html: str | None = None,
    text: str | None = None,
    source_url: str | None = None,
    use_ai: bool = False,
) -> Generator[dict[str, Any], None, dict[str, Any] | None]:
    """Import a recipe from user-provided HTML or text. Yields status events.

    ``use_ai`` sends the content to the configured LLM first (paid API call); if no LLM is
    configured, it yields ``ai_unavailable`` and uses the free path instead.
    """
    # Imported lazily: recipe_public_scraping pulls in heavy deps (recipe-scrapers, litellm).
    from app.service import recipe_public_scraping as scraping

    url = source_url or _PLACEHOLDER_URL
    ai_ready = bool(scraping.LLM_MODEL)
    if use_ai and not ai_ready:
        yield {"status": "ai_unavailable"}

    result: dict[str, Any] | None = None
    if html:
        yield {"status": "scraping_recipe"}
        result = yield from scraping.scrapeHTMLStream(url, html, household)
        if not result and use_ai and ai_ready:
            result = yield from scraping.scrapeHTMLLLMStream(url, html, household)
    elif text:
        if use_ai and ai_ready:
            # The LLM path extracts text from HTML; wrap in <pre> so line breaks survive.
            wrapped = f"<pre>{html_lib.escape(text)}</pre>"
            result = yield from scraping.scrapeHTMLLLMStream(url, wrapped, household)
        if not result:
            result = yield from importTextStream(text, household, source_url)

    if result and not source_url:
        _drop_placeholder(result)
    return result


def _drop_placeholder(result: dict[str, Any]) -> None:
    recipe = result.get("recipe") or {}
    if recipe.get("source") == _PLACEHOLDER_URL:
        recipe["source"] = None
    photo = recipe.get("photo")
    if isinstance(photo, str) and photo.startswith(_PLACEHOLDER_URL):
        recipe["photo"] = None  # relative image URL with no page to resolve it against
