"""Validate and store the recipes a recipe contains (KitchenOwlPlus fork)."""

from __future__ import annotations

from typing import Any

from app import db
from app.errors import InvalidUsage
from app.models import Recipe, RecipeLink

# Sloppy Joe -> meatsauce -> Basic TVP is 3 levels. The cap keeps responses, which nest
# every contained recipe, from growing out of hand.
MAX_LEVELS = 5


def _levels_below(recipe: Recipe) -> int:
    """Recipe levels from ``recipe`` down, counting itself."""
    return 1 + max((_levels_below(li.linked_recipe) for li in recipe.links), default=0)


def _levels_above(recipe: Recipe) -> int:
    """Levels of recipes that contain ``recipe``, not counting itself."""
    return max((1 + _levels_above(li.recipe) for li in recipe.used_in), default=0)


def _contains(recipe: Recipe, recipe_id: int) -> bool:
    return recipe.id == recipe_id or any(
        _contains(li.linked_recipe, recipe_id) for li in recipe.links
    )


def check_links(
    links: list[dict[str, Any]] | None, household_id: int, recipe: Recipe | None = None
) -> None:
    """Raise ``InvalidUsage`` unless every link is allowed.

    Call before saving anything, so a refused request leaves no half-saved recipe.
    ``recipe`` is None for a recipe that is still being created.
    """
    seen: set[int] = set()
    above = _levels_above(recipe) if recipe else 0
    for entry in links or []:
        linked = Recipe.find_by_id(entry["recipe_id"])
        # Same answer for "doesn't exist" and "someone else's", so ids can't be probed.
        if not linked or linked.household_id != household_id:
            raise InvalidUsage("Linked recipe not found")
        if linked.id in seen:
            raise InvalidUsage("A recipe can only be linked once")
        seen.add(linked.id)
        if recipe and _contains(linked, recipe.id):
            raise InvalidUsage("A recipe can't contain itself")
        if above + 1 + _levels_below(linked) > MAX_LEVELS:
            raise InvalidUsage("Too many levels of linked recipes")


def set_links(recipe: Recipe, links: list[dict[str, Any]] | None) -> None:
    """Make ``links`` the recipe's links. None (older clients) keeps what's stored.

    Call after the recipe's items are saved: ``item_name`` is looked up among them.
    """
    if links is None:
        return
    items = {ri.item.name.lower(): ri.item_id for ri in recipe.items}
    stored = {li.linked_recipe_id: li for li in recipe.links}
    wanted = {entry["recipe_id"] for entry in links}
    for linked_id, link in stored.items():
        if linked_id not in wanted:
            recipe.links.remove(link)
    for entry in links:
        link = stored.get(entry["recipe_id"])
        if not link:
            link = RecipeLink(linked_recipe_id=entry["recipe_id"])
            recipe.links.append(link)
        link.batches = entry.get("batches") or 1.0
        link.item_id = items.get((entry.get("item_name") or "").strip().lower())
    db.session.add(recipe)
    db.session.commit()


def import_links(
    household_id: int, entries: list[dict[str, Any]], imported: dict[str, Recipe]
) -> None:
    """Restore links from an export file, matching recipes by name.

    Prefers the copy that was just imported (it may have been renamed "Name (2)") over an
    older recipe with that name. Links that can't be restored are skipped: one bad link
    shouldn't fail the import.
    """
    for entry in entries:
        if "linked_recipes" not in entry:
            continue
        links: dict[int, dict[str, Any]] = {}
        for link in entry["linked_recipes"]:
            linked = imported.get(link["name"]) or Recipe.find_by_name(
                household_id, link["name"]
            )
            if linked:
                links[linked.id] = link | {"recipe_id": linked.id}
        recipe = imported[entry["name"]]
        try:
            check_links(list(links.values()), household_id, recipe)
        except InvalidUsage:
            continue
        set_links(recipe, list(links.values()))
