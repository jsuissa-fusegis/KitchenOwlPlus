"""Meal plan API additions (KitchenOwlPlus fork).

Mounted inside upstream's planner blueprint, so every route here lives under
``/api/household/<household_id>/planner/``. All additive: upstream routes are unchanged.

- ``POST   /recipe/<recipe_id>/plan``  move a planned recipe / set its meal or servings
- ``GET    /notes``                    non-recipe plan entries
- ``POST   /notes``                    create one (title, date, meal, items)
- ``POST   /notes/<id>``               update one
- ``DELETE /notes/<id>``               delete one
- ``GET    /calendar``                 calendar feed status (never the secret URL)
- ``POST   /calendar``                 set the feed URL and/or keywords, then sync
- ``DELETE /calendar``                 remove the feed and its upcoming notes
- ``POST   /calendar/sync``            sync now

Dates are ISO strings ("2026-12-25"); null means "not scheduled".
"""

from __future__ import annotations

import math
from datetime import date, datetime

from flask import Blueprint, jsonify
from flask_jwt_extended import jwt_required

from app import db
from app.errors import InvalidUsage, NotFoundRequest
from app.helpers import authorize_household, validate_args
from app.helpers.authorize_household import RequiredRights
from app.models import Item, Planner, Recipe
from app.models.meal_plan import (
    PlannerCalendarFeed,
    PlannerNote,
    PlannerNoteItem,
)
from app.service import calendar_sync

from .meal_plan_schemas import (
    AddNote,
    SetCalendarFeed,
    UpdateNote,
    UpdateRecipePlan,
)

mealPlan = Blueprint("meal_plan", __name__)


def _planner_date(day: date | None) -> date:
    # Upstream stores "no day" as date.min.
    return day if day is not None else date.min


def _apply_servings(planner: Planner, servings: float | None) -> None:
    planner.servings = servings
    # Whole number for clients that only know "yields".
    planner.yields = math.ceil(servings) if servings else None


@mealPlan.route("/recipe/<int:recipe_id>/plan", methods=["POST"])
@jwt_required()
@authorize_household()
@validate_args(UpdateRecipePlan)
def updateRecipePlan(args, household_id, recipe_id):
    """Move a planned recipe to another day (or none) and/or change meal/servings."""
    recipe = Recipe.find_by_id(recipe_id)
    if not recipe or recipe.household_id != household_id:
        raise NotFoundRequest()
    planner = Planner.find_by_datetime(
        household_id, recipe_id=recipe.id, cooking_date=_planner_date(args.get("date"))
    )
    if not planner:
        raise NotFoundRequest()

    if "new_date" in args:
        new_day = _planner_date(args["new_date"])
        current_day = planner.cooking_date.date()
        if new_day != current_day:
            if Planner.find_by_datetime(household_id, recipe.id, new_day):
                # One plan per recipe and day (upstream's primary key).
                raise InvalidUsage("This recipe is already planned on that day")
            planner.cooking_date = datetime.combine(new_day, datetime.min.time())
    if "meal" in args:
        planner.meal = args["meal"]
    if "servings" in args:
        _apply_servings(planner, args["servings"])
    planner.save()
    return jsonify(planner.obj_to_full_dict())


def _set_note_items(note: PlannerNote, items: list[dict], household_id: int) -> None:
    note.items = []
    db.session.flush()
    seen: set[int] = set()
    for entry in items:
        item = Item.find_by_name(household_id, entry["name"])
        if not item:
            item = Item.create_by_name(household_id, entry["name"])
        if item.id in seen:
            continue
        seen.add(item.id)
        note.items.append(
            PlannerNoteItem(item=item, description=entry.get("description") or "")
        )


@mealPlan.route("/notes", methods=["GET"])
@jwt_required()
@authorize_household()
def getNotes(household_id):
    return jsonify(
        [n.obj_to_full_dict() for n in PlannerNote.all_from_household(household_id)]
    )


@mealPlan.route("/notes", methods=["POST"])
@jwt_required()
@authorize_household()
@validate_args(AddNote)
def addNote(args, household_id):
    note = PlannerNote(
        household_id=household_id,
        title=args["title"].strip(),
        date=args.get("date"),
        meal=args.get("meal"),
    )
    db.session.add(note)
    _set_note_items(note, args.get("items") or [], household_id)
    note.save()
    return jsonify(note.obj_to_full_dict())


@mealPlan.route("/notes/<int:note_id>", methods=["POST"])
@jwt_required()
@authorize_household()
@validate_args(UpdateNote)
def updateNote(args, household_id, note_id):
    note = PlannerNote.find_in_household(household_id, note_id)
    if not note:
        raise NotFoundRequest()
    if "title" in args:
        note.title = args["title"].strip()
    if "date" in args:
        note.date = args["date"]
    if "meal" in args:
        note.meal = args["meal"]
    if "items" in args:
        _set_note_items(note, args["items"] or [], household_id)
    note.save()
    return jsonify(note.obj_to_full_dict())


@mealPlan.route("/notes/<int:note_id>", methods=["DELETE"])
@jwt_required()
@authorize_household()
def deleteNote(household_id, note_id):
    note = PlannerNote.find_in_household(household_id, note_id)
    if not note:
        raise NotFoundRequest()
    note.delete()
    return jsonify({"msg": "DONE"})


def _calendar_status(household_id: int):
    feed = PlannerCalendarFeed.find_by_household(household_id)
    if not feed:
        return {
            "configured": False,
            "keywords": calendar_sync.DEFAULT_KEYWORDS,
            "last_sync": None,
            "last_error": None,
        }
    return feed.obj_to_public_dict()


@mealPlan.route("/calendar", methods=["GET"])
@jwt_required()
@authorize_household()
def getCalendarFeed(household_id):
    return jsonify(_calendar_status(household_id))


@mealPlan.route("/calendar", methods=["POST"])
@jwt_required()
@authorize_household(required=RequiredRights.ADMIN)
@validate_args(SetCalendarFeed)
def setCalendarFeed(args, household_id):
    feed = PlannerCalendarFeed.find_by_household(household_id)
    url = (args.get("url") or "").strip()
    if not feed and not url:
        raise InvalidUsage("A calendar address is required")
    if url:
        error = calendar_sync.validate_feed_url(url)
        if error:
            raise InvalidUsage(error)
    if not feed:
        feed = PlannerCalendarFeed(
            household_id=household_id,
            url=url,
            keywords=", ".join(calendar_sync.DEFAULT_KEYWORDS),
        )
        db.session.add(feed)
    elif url:
        feed.url = url
    if "keywords" in args:
        keywords = [k.strip() for k in args["keywords"] if k.strip()]
        if not keywords:
            raise InvalidUsage("At least one keyword is required")
        feed.keywords = ", ".join(keywords)
    db.session.commit()
    calendar_sync.sync_feed(feed)
    return jsonify(_calendar_status(household_id))


@mealPlan.route("/calendar", methods=["DELETE"])
@jwt_required()
@authorize_household(required=RequiredRights.ADMIN)
def deleteCalendarFeed(household_id):
    feed = PlannerCalendarFeed.find_by_household(household_id)
    if feed:
        db.session.delete(feed)
        # Remove the upcoming notes it created; past days stay as history.
        PlannerNote.query.filter(
            PlannerNote.household_id == household_id,
            PlannerNote.source_uid.isnot(None),
            PlannerNote.date >= date.today(),
        ).delete(synchronize_session=False)
        db.session.commit()
    return jsonify(_calendar_status(household_id))


@mealPlan.route("/calendar/sync", methods=["POST"])
@jwt_required()
@authorize_household()
def syncCalendarFeed(household_id):
    feed = PlannerCalendarFeed.find_by_household(household_id)
    if not feed:
        raise NotFoundRequest()
    calendar_sync.sync_feed(feed)
    return jsonify(_calendar_status(household_id))
