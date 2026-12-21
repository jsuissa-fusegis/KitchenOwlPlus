"""Turn scraped recipe data into clean KitchenOwl content (KitchenOwlPlus fork).

The recipe description is rendered as Markdown with soft line breaks turned off, so steps
joined with a single newline (what ``scraper.instructions()`` returns) collapse into one
paragraph. Cooking mode then also sees a single step. Many sites (e.g. WP Recipe Maker
groups) also put section labels such as "Dough:" into the ingredient and step lists.
This module keeps that clean-up in one fork-owned place, so the upstream scraping code
only needs a small hook.
"""

import re

# Leading numbering that sites often put into the step text, e.g. "1.", "2)", "Step 3:".
_STEP_NUMBER_RE = re.compile(r"^\s*(?:step\s*)?\d+\s*[.):\-]\s*", re.IGNORECASE)

# Labels are short. Longer lines ending in ":" are usually real sentences ("Mix the following:").
_MAX_HEADER_LEN = 40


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


def format_instructions(steps: list[str]) -> str:
    """Format scraped steps as Markdown: a numbered list, with section labels in bold.

    A single step is returned as plain text (a one-item list looks odd). Numbering runs on
    across sections so step numbers stay unique in cooking mode.
    """
    cleaned = [s.strip() for s in steps if s and s.strip()]
    real_steps = [s for s in cleaned if not is_section_header(s)]
    if len(real_steps) <= 1 and len(cleaned) == len(real_steps):
        return _STEP_NUMBER_RE.sub("", real_steps[0]) if real_steps else ""

    blocks: list[str] = []
    current_list: list[str] = []
    number = 0
    for step in cleaned:
        if is_section_header(step):
            if current_list:
                blocks.append("\n".join(current_list))
                current_list = []
            blocks.append(f"**{_header_title(step)}**")
        else:
            number += 1
            current_list.append(f"{number}. {_STEP_NUMBER_RE.sub('', step)}")
    if current_list:
        blocks.append("\n".join(current_list))
    # Blank lines between blocks keep headings and lists as separate Markdown blocks.
    return "\n\n".join(blocks)


def scraped_instructions(scraper: object) -> str:
    """Get formatted instructions from a recipe-scrapers scraper.

    Prefers ``instructions_list()``. Falls back to splitting ``instructions()`` for scrapers
    (or test doubles) that only implement the latter. Exceptions from ``instructions()``
    propagate, so the caller's existing error handling still applies.
    """
    # Imported lazily: importing recipe_scrapers loads every site scraper (slow startup).
    from recipe_scrapers._exceptions import RecipeScrapersExceptions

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
