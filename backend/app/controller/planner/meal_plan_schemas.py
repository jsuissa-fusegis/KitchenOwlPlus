"""Request schemas for the meal plan additions (KitchenOwlPlus fork)."""

from marshmallow import EXCLUDE, Schema, fields, validate

from app.models.meal_plan import MEALS

_meal = fields.String(allow_none=True, validate=validate.OneOf(MEALS))


class UpdateRecipePlan(Schema):
    class Meta:
        unknown = EXCLUDE

    # The plan's current day (null = not scheduled)
    date = fields.Date(required=True, allow_none=True)
    # Only the keys sent are changed
    new_date = fields.Date(allow_none=True)
    meal = _meal
    servings = fields.Float(
        allow_none=True, validate=validate.Range(min=0.01, max=1000)
    )


class NoteItem(Schema):
    class Meta:
        unknown = EXCLUDE

    name = fields.String(required=True, validate=validate.Length(min=1, max=128))
    description = fields.String(load_default="", validate=validate.Length(max=256))


class AddNote(Schema):
    class Meta:
        unknown = EXCLUDE

    title = fields.String(required=True, validate=validate.Length(min=1, max=256))
    date = fields.Date(allow_none=True)
    meal = _meal
    items = fields.List(fields.Nested(NoteItem), validate=validate.Length(max=100))


class UpdateNote(Schema):
    class Meta:
        unknown = EXCLUDE

    title = fields.String(validate=validate.Length(min=1, max=256))
    date = fields.Date(allow_none=True)
    meal = _meal
    items = fields.List(fields.Nested(NoteItem), validate=validate.Length(max=100))


class SetCalendarFeed(Schema):
    class Meta:
        unknown = EXCLUDE

    url = fields.String(validate=validate.Length(max=2048))
    keywords = fields.List(
        fields.String(validate=validate.Length(max=64)),
        validate=validate.Length(max=50),
    )
