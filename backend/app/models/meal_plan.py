"""Meal plan notes and calendar feed (KitchenOwlPlus fork).

Recipe plans stay in upstream's ``planner`` table (so the official apps keep seeing
them); this module adds what upstream has no place for:

- ``PlannerNote``: a non-recipe entry on a day ("Bagel", "Eat out"), optionally with
  shopping items, optionally in a meal slot.
- ``PlannerCalendarFeed``: a household's secret iCal address used to add "not cooking"
  days (eat out, leftovers, ...) as dinner notes.

Cascades are declared here with backrefs so upstream's Household and Item models stay
untouched.
"""

from __future__ import annotations

from datetime import date, datetime
from typing import TYPE_CHECKING, Any, Self, cast

from sqlalchemy.orm import Mapped

from app import db
from app.helpers import DbModelAuthorizeMixin

Model = db.Model
if TYPE_CHECKING:
    from app.helpers.db_model_base import DbModelBase
    from app.models import Household, Item

    Model = DbModelBase

# Meal slots. None = "any time" (the plan isn't tied to a meal).
MEALS = ("breakfast", "lunch", "dinner", "snack")


class PlannerNote(Model, DbModelAuthorizeMixin):
    __tablename__ = "planner_note"

    id: Mapped[int] = db.Column(db.Integer, primary_key=True)
    household_id: Mapped[int] = db.Column(
        db.Integer, db.ForeignKey("household.id"), nullable=False, index=True
    )
    # None = not scheduled yet
    date: Mapped[date | None] = db.Column(db.Date, nullable=True, index=True)
    meal: Mapped[str | None] = db.Column(db.String(16), nullable=True)
    title: Mapped[str] = db.Column(db.String(256), nullable=False)
    # Set for notes created by the calendar sync: "<event UID>/<YYYY-MM-DD>".
    # The sync owns these notes (updates and removes them).
    source_uid: Mapped[str | None] = db.Column(
        db.String(512), nullable=True, index=True
    )

    household: Mapped[Household] = cast(
        Mapped["Household"],
        db.relationship(
            "Household",
            backref=db.backref("planner_notes", cascade="all, delete-orphan"),
        ),
    )
    items: Mapped[list[PlannerNoteItem]] = cast(
        Mapped[list["PlannerNoteItem"]],
        db.relationship(
            "PlannerNoteItem",
            back_populates="note",
            cascade="all, delete-orphan",
            lazy="selectin",
        ),
    )

    def obj_to_full_dict(self) -> dict[str, Any]:
        res = self.obj_to_dict()
        res["date"] = self.date.isoformat() if self.date else None
        res["items"] = [i.obj_to_item_dict() for i in self.items]
        return res

    @classmethod
    def all_from_household(cls, household_id: int) -> list[Self]:
        return (
            cls.query.filter(cls.household_id == household_id)
            .order_by(cls.date, cls.id)
            .all()
        )

    @classmethod
    def find_in_household(cls, household_id: int, note_id: int) -> Self | None:
        return cls.query.filter(
            cls.household_id == household_id, cls.id == note_id
        ).first()


class PlannerNoteItem(Model):
    __tablename__ = "planner_note_items"

    note_id: Mapped[int] = db.Column(
        db.Integer, db.ForeignKey("planner_note.id"), primary_key=True
    )
    item_id: Mapped[int] = db.Column(
        db.Integer, db.ForeignKey("item.id"), primary_key=True
    )
    description: Mapped[str] = db.Column(db.String(), default="")

    note: Mapped[PlannerNote] = cast(
        Mapped["PlannerNote"],
        db.relationship("PlannerNote", back_populates="items"),
    )
    item: Mapped[Item] = cast(
        Mapped["Item"],
        db.relationship(
            "Item",
            lazy="joined",
            backref=db.backref("planner_note_items", cascade="all, delete-orphan"),
        ),
    )

    def obj_to_item_dict(self) -> dict[str, Any]:
        res = self.item.obj_to_dict()
        res["description"] = self.description or ""
        return res


class PlannerCalendarFeed(Model):
    """A household's calendar (secret iCal address) for "not cooking" days.

    The URL grants read access to the whole calendar, so it is a secret: the API
    never returns it and it is never logged.
    """

    __tablename__ = "planner_calendar_feed"

    household_id: Mapped[int] = db.Column(
        db.Integer, db.ForeignKey("household.id"), primary_key=True
    )
    url: Mapped[str] = db.Column(db.String(2048), nullable=False)
    # Comma-separated phrases; an event whose title contains one = not cooking.
    keywords: Mapped[str] = db.Column(db.String(1024), nullable=False)
    last_sync: Mapped[datetime | None] = db.Column(db.DateTime, nullable=True)
    last_error: Mapped[str | None] = db.Column(db.String(512), nullable=True)

    household: Mapped[Household] = cast(
        Mapped["Household"],
        db.relationship(
            "Household",
            backref=db.backref(
                "planner_calendar_feed",
                uselist=False,
                cascade="all, delete-orphan",
            ),
        ),
    )

    def keyword_list(self) -> list[str]:
        return [k.strip() for k in self.keywords.split(",") if k.strip()]

    def obj_to_public_dict(self) -> dict[str, Any]:
        """Everything except the secret URL."""
        return {
            "configured": True,
            "keywords": self.keyword_list(),
            "last_sync": self.last_sync,
            "last_error": self.last_error,
        }

    @classmethod
    def find_by_household(cls, household_id: int) -> Self | None:
        return cls.query.filter(cls.household_id == household_id).first()
