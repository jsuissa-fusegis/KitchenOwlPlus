"""KitchenOwlPlus: spellings of kitchen units ("cup"/"cups", "oz"/"ounce").

Lets the shopping list add up amounts whose units mean the same, and writes the
singular or plural that fits the number. Units aren't converted into each other.
Keep in step with the app's `lib/helpers/unit_forms.dart`.
"""

import re
import unicodedata

_GLYPHS = "¼½¾⅐⅑⅒⅓⅔⅕⅖⅗⅘⅙⅚⅛⅜⅝⅞"

# Spelling -> (what it means, singular, plural). Abbreviations have no plural.
_FORMS: dict[str, tuple[str, str, str]] = {}


def _add(meaning: str, singular: str, plural: str, *aliases: str) -> None:
    for spelling in (singular, plural, *aliases):
        _FORMS[spelling] = (meaning, singular, plural)


for _word in (
    "teaspoon",
    "tablespoon",
    "cup",
    "ounce",
    "pound",
    "pint",
    "quart",
    "gallon",
    "clove",
    "can",
    "jar",
    "package",
    "packet",
    "slice",
    "stick",
    "head",
    "stalk",
    "sprig",
    "bag",
    "bottle",
    "piece",
    "handful",
):
    _add(_word, _word, _word + "s")
for _word in ("pinch", "dash", "bunch", "box"):
    _add(_word, _word, _word + "es")
_add("teaspoon", "tsp", "tsp", "tsps")
_add("tablespoon", "tbsp", "tbsp", "tbsps", "tbs")
_add("ounce", "oz", "oz", "ozs")
_add("pound", "lb", "lb", "lbs")
_add("pint", "pt", "pt")
_add("quart", "qt", "qt")
_add("fluid ounce", "fluid ounce", "fluid ounces")
_add("fluid ounce", "fl oz", "fl oz")

_MIXED = re.compile(rf"(?<![\d./,])(\d+)(?:\s+(\d+)/(\d+)(?![\d/])|\s*([{_GLYPHS}]))")
_AMOUNT = re.compile(
    rf"(?<![\w./])(?<!\d,)(\d+\s+\d+/\d+|\d+/\d+|\d*\s*[{_GLYPHS}]|\d+(?:[.,]\d+)*)"
    r"(\s*)([a-z]+(?: [a-z]+)?)(?=\.?\s*(?:,|$))",
    re.IGNORECASE,
)


def _lookup(unit: str) -> tuple[str, str, str] | None:
    return _FORMS.get(unit.strip().rstrip(".").lower())


def unit_meaning(unit: str) -> str:
    """What to compare units by: the same for "Cups" and "cup", "oz" and "ounce"."""
    form = _lookup(unit)
    return form[0] if form else unit.strip().lower()


def unit_for(unit: str, number: float) -> str:
    """[unit] as written after [number]: "cup" for 0.5 and 1, "cups" for 1.5."""
    form = _lookup(unit)
    if not form:
        return unit
    fitting = form[2] if number > 1 else form[1]
    return unit if unit.lower() == fitting else fitting


def join_mixed_numbers(text: str) -> str:
    """Write "1 1/2" and "1½" as "1.5", so they are read as one number."""

    def join(match: re.Match) -> str:
        whole, numerator, denominator, glyph = match.groups()
        if glyph:
            part = unicodedata.numeric(glyph)
        elif 0 < int(numerator) < int(denominator):
            part = int(numerator) / int(denominator)
        else:
            return match.group()
        return str(round(int(whole) + part, 12))

    return _MIXED.sub(join, text)


def _value(number: str) -> float:
    number = join_mixed_numbers(number).strip()
    if number in _GLYPHS:
        return unicodedata.numeric(number)
    if "/" in number:
        numerator, denominator = re.split(r"\s*/\s*", number.split()[-1])
        return int(numerator) / int(denominator) if int(denominator) else 0
    number = re.sub(r"(?<=[1-9]),(?=\d{3}\b)", "", number).replace(",", ".")
    try:
        return float(number)
    except ValueError:  # e.g. a date-like "1.2.3"
        return 0


def fit_units(description: str) -> str:
    """Fix each amount's unit: "2 cup, 1 cloves" -> "2 cups, 1 clove".

    Only units that end an amount are touched, never names or free text.
    """
    return _AMOUNT.sub(
        lambda m: m[1] + m[2] + unit_for(m[3], _value(m[1])) if _lookup(m[3]) else m[0],
        description,
    )
