"""Turn scraped recipe data into clean KitchenOwl content (KitchenOwlPlus fork).

The recipe description is rendered as Markdown with soft line breaks turned off, so steps
joined with a single newline (what ``scraper.instructions()`` returns) collapse into one
paragraph. Cooking mode then also sees a single step. Many sites (e.g. WP Recipe Maker
groups) also put section labels such as "Dough:" into the ingredient and step lists.
This module keeps that clean-up in one fork-owned place, so the upstream scraping code
only needs a small hook.
"""

import html
import re
from dataclasses import dataclass
from typing import Any

# Leading numbering that sites often put into the step text, e.g. "1.", "2)", "Step 3:".
_STEP_NUMBER_RE = re.compile(r"^\s*(?:step\s*)?\d+\s*[.):\-]\s*", re.IGNORECASE)

# Labels are short. Longer lines ending in ":" are usually real sentences ("Mix the following:").
_MAX_HEADER_LEN = 40


@dataclass(frozen=True)
class Section:
    """An explicit step-group title (e.g. a schema.org HowToSection name)."""

    title: str


def is_section_header(line: str) -> bool:
    """Return True if a scraped ingredient/step line is a section label like "Dough:".

    Heuristic: short, ends with a colon, and has no digits. Ingredients nearly always carry
    an amount, and labels like "For the sauce:" don't.
    """
    text = line.strip()
    return (
        text.endswith(":")
        and 1 < len(text) <= _MAX_HEADER_LEN
        and not any(ch.isdigit() for ch in text)
    )


def _header_title(line: str) -> str:
    return line.strip().rstrip(":").strip()


def clean_ingredients(ingredients: list[str]) -> list[str]:
    """Drop empty lines and section labels so they aren't imported as fake ingredients."""
    return [i for i in ingredients if i and i.strip() and not is_section_header(i)]


def format_instructions(steps: list[str | Section]) -> str:
    """Format scraped steps as Markdown: a numbered list, with section titles in bold.

    Section titles come either as explicit ``Section`` entries or as label-like strings
    ("Dough:"). A single step with no sections is returned as plain text (a one-item list
    looks odd). Numbering runs on across sections so step numbers stay unique in cooking mode.
    """
    entries: list[str | Section] = []
    for step in steps:
        if isinstance(step, Section):
            if step.title.strip():
                entries.append(Section(_header_title(step.title)))
        elif step and step.strip():
            text = step.strip()
            entries.append(
                Section(_header_title(text)) if is_section_header(text) else text
            )

    real_steps = [e for e in entries if isinstance(e, str)]
    if len(real_steps) <= 1 and len(entries) == len(real_steps):
        return _STEP_NUMBER_RE.sub("", real_steps[0]) if real_steps else ""

    blocks: list[str] = []
    current_list: list[str] = []
    number = 0
    for entry in entries:
        if isinstance(entry, Section):
            if current_list:
                blocks.append("\n".join(current_list))
                current_list = []
            blocks.append(f"**{entry.title}**")
        else:
            number += 1
            current_list.append(f"{number}. {_STEP_NUMBER_RE.sub('', entry)}")
    if current_list:
        blocks.append("\n".join(current_list))
    # Blank lines between blocks keep headings and lists as separate Markdown blocks.
    return "\n\n".join(blocks)


_TAG_RE = re.compile(r"<[^>]+>")
_SPACE_BEFORE_PUNCT_RE = re.compile(r"\s+([.,;:!?)])")


def _clean_text(value: Any) -> str:
    """Strip HTML tags/entities and collapse whitespace in a schema.org text value."""
    if not isinstance(value, str):
        return ""
    # Tags become spaces so "<br>"-separated words don't merge; then drop the space this
    # leaves before punctuation ("<b>well</b>." -> "well.").
    text = " ".join(html.unescape(_TAG_RE.sub(" ", value)).split())
    return _SPACE_BEFORE_PUNCT_RE.sub(r"\1", text)


def _schema_step_text(step: Any) -> str:
    if isinstance(step, str):
        return _clean_text(step)
    if isinstance(step, dict):
        return _clean_text(step.get("text") or step.get("name"))
    return ""


def steps_from_schema(recipe_instructions: Any) -> list[str | Section] | None:
    """Read steps from schema.org ``recipeInstructions``, keeping HowToSection titles.

    recipe-scrapers flattens HowToSections, so their titles ("Roast the mushrooms") show
    up as ordinary steps. Returns None when the data has no sections; the caller then
    uses the library's flat list.
    """
    if not isinstance(recipe_instructions, list):
        return None
    if not any(
        isinstance(e, dict) and e.get("@type") == "HowToSection"
        for e in recipe_instructions
    ):
        return None

    result: list[str | Section] = []
    for entry in recipe_instructions:
        if isinstance(entry, dict) and entry.get("@type") == "HowToSection":
            title = _clean_text(entry.get("name"))
            if title:
                result.append(Section(title))
            items = entry.get("itemListElement") or []
            for item in items if isinstance(items, list) else [items]:
                text = _schema_step_text(item)
                if text:
                    result.append(text)
        else:
            text = _schema_step_text(entry)
            if text:
                result.append(text)
    return result


def scraped_instructions(scraper: object) -> str:
    """Get formatted instructions from a recipe-scrapers scraper.

    Prefers schema.org data with HowToSections (keeps section titles), then
    ``instructions_list()``. Falls back to splitting ``instructions()`` for scrapers
    (or test doubles) that only implement the latter. Exceptions from ``instructions()``
    propagate, so the caller's existing error handling still applies.
    """
    # Imported lazily: importing recipe_scrapers loads every site scraper (slow startup).
    from recipe_scrapers._exceptions import RecipeScrapersExceptions

    schema = getattr(scraper, "schema", None)
    schema_data = getattr(schema, "data", None)
    if isinstance(schema_data, dict):
        sectioned = steps_from_schema(schema_data.get("recipeInstructions"))
        if sectioned:
            return format_instructions(sectioned)

    instructions_list = getattr(scraper, "instructions_list", None)
    if callable(instructions_list):
        try:
            steps = instructions_list()
            if steps:
                return format_instructions(list(steps))
        except (
            NotImplementedError,
            ValueError,
            TypeError,
            AttributeError,
            RecipeScrapersExceptions,
        ):
            # Some site scrapers only implement instructions(); use it below instead.
            pass
    return format_instructions(scraper.instructions().split("\n"))  # type: ignore[attr-defined]
