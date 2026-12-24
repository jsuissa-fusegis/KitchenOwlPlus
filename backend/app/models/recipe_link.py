"""Recipes that contain other recipes (KitchenOwlPlus fork).

A ``RecipeLink`` says "making ``recipe`` needs ``batches`` of ``linked_recipe``". It covers
both a sub-recipe that stands in for an ingredient (TVP meatsauce -> Basic TVP, replacing
"rehydrated TVP") and a meal put together from parts (Sloppy Joe -> TVP meatsauce, plus the
item "hamburger buns").

Links stay inside one household and never form a loop. The relationships are declared here
with backrefs so upstream's Recipe and Item models barely change.
"""

from __future__ import annotations

from typing import TYPE_CHECKING, Any, cast

from sqlalchemy.orm import Mapped

from app import db

Model = db.Model
if TYPE_CHECKING:
    from app.helpers.db_model_base import DbModelBase
    from app.models import Item, Recipe

    Model = DbModelBase


class RecipeLink(Model):
    __tablename__ = "recipe_link"
    __table_args__ = (db.UniqueConstraint("recipe_id", "linked_recipe_id"),)

    id: Mapped[int] = db.Column(db.Integer, primary_key=True)
    recipe_id: Mapped[int] = db.Column(
        db.Integer, db.ForeignKey("recipe.id"), nullable=False, index=True
    )
    linked_recipe_id: Mapped[int] = db.Column(
        db.Integer, db.ForeignKey("recipe.id"), nullable=False, index=True
    )
    # The ingredient of ``recipe`` that the linked recipe makes. None = the linked
    # recipe is an extra part, not a replacement for an ingredient.
    item_id: Mapped[int | None] = db.Column(
        db.Integer, db.ForeignKey("item.id"), nullable=True, index=True
    )
    # How often to make the linked recipe for one unscaled ``recipe``.
    batches: Mapped[float] = db.Column(db.Float, nullable=False, default=1.0)

    recipe: Mapped[Recipe] = cast(
        Mapped["Recipe"],
        db.relationship(
            "Recipe",
            foreign_keys=[recipe_id],
            backref=db.backref(
                "links",
                cascade="all, delete-orphan",
                lazy="selectin",
                order_by="RecipeLink.id",
            ),
        ),
    )
    linked_recipe: Mapped[Recipe] = cast(
        Mapped["Recipe"],
        db.relationship(
            "Recipe",
            foreign_keys=[linked_recipe_id],
            # Deleting a recipe removes it from the recipes that contain it; they
            # fall back to their plain ingredient.
            backref=db.backref("used_in", cascade="all, delete-orphan"),
        ),
    )
    # No delete cascade: a deleted item only clears item_id.
    item: Mapped[Item | None] = cast(
        Mapped["Item | None"],
        db.relationship("Item", backref=db.backref("recipe_links")),
    )

    def item_name(self) -> str | None:
        """The replaced ingredient, if the recipe still has it."""
        if self.item_id is None:
            return None
        if not any(ri.item_id == self.item_id for ri in self.recipe.items):
            return None
        return self.item.name

    def obj_to_nested_dict(self, seen: tuple[int, ...] = ()) -> dict[str, Any]:
        """The link with the full linked recipe, including that recipe's own links.

        ``seen`` holds the recipe ids above this one. Loops are refused on write; this
        keeps serialization finite even if two concurrent edits create one.
        """
        path = (*seen, self.recipe_id)
        linked = self.linked_recipe
        recipe = linked.obj_to_dict()
        recipe["items"] = [i.obj_to_item_dict() for i in linked.items]
        recipe["tags"] = [t.obj_to_item_dict() for t in linked.tags]
        recipe["linked_recipes"] = [
            link.obj_to_nested_dict(path)
            for link in linked.links
            if link.linked_recipe_id not in (*path, linked.id)
        ]
        return {
            "batches": self.batches,
            "item_name": self.item_name(),
            "recipe": recipe,
        }

    def obj_to_export_dict(self) -> dict[str, Any]:
        return {
            "name": self.linked_recipe.name,
            "batches": self.batches,
            "item_name": self.item_name(),
        }

    @classmethod
    def replace_item(cls, old_item_id: int, new_item_id: int) -> None:
        """Point links at the surviving item when two items are merged (no commit)."""
        for link in cls.query.filter(cls.item_id == old_item_id).all():
            link.item_id = new_item_id
            db.session.add(link)
