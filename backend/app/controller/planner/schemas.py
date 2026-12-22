from marshmallow import fields, Schema, EXCLUDE
from marshmallow.validate import OneOf, Range


class AddPlannedRecipe(Schema):
    class Meta:
        unknown = EXCLUDE

    recipe_id = fields.Integer(
        required=True,
    )
    cooking_date = fields.Integer()
    day = fields.Integer(
        validate=Range(min=0, min_inclusive=True, max=6, max_inclusive=True)
    )
    yields = fields.Integer()
    # KitchenOwlPlus: meal slot and fractional servings (optional)
    meal = fields.String(
        allow_none=True, validate=OneOf(("breakfast", "lunch", "dinner", "snack"))
    )
    servings = fields.Float(allow_none=True, validate=Range(min=0.01, max=1000))


class RemovePlannedRecipe(Schema):
    class Meta:
        unknown = EXCLUDE

    cooking_date = fields.Integer()
    day = fields.Integer(
        validate=Range(min=0, min_inclusive=True, max=6, max_inclusive=True)
    )
