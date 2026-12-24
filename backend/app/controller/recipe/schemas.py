from marshmallow import EXCLUDE, fields, Schema, validate


class LinkedRecipe(Schema):
    """KitchenOwlPlus: a recipe contained in the recipe being saved."""

    class Meta:
        unknown = EXCLUDE

    recipe_id = fields.Integer(required=True)
    batches = fields.Float(
        load_default=1.0, validate=validate.Range(min=0.01, max=100)
    )
    item_name = fields.String(
        allow_none=True, load_default=None, validate=validate.Length(max=128)
    )


# Omitted by older clients: the stored links are kept.
def _linked_recipes():
    return fields.List(fields.Nested(LinkedRecipe), validate=validate.Length(max=20))


class AddRecipe(Schema):
    class Meta:
        unknown = EXCLUDE

    class RecipeItem(Schema):
        name = fields.String(required=True, validate=lambda a: a and not a.isspace())
        description = fields.String(load_default="")
        optional = fields.Boolean(load_default=True)
        # KitchenOwlPlus: optional; omitted by older clients
        original_text = fields.String(allow_none=True, validate=validate.Length(max=1000))
        prep = fields.String(allow_none=True, validate=validate.Length(max=500))

    name = fields.String(required=True, validate=lambda a: a and not a.isspace())
    description = fields.String(validate=lambda a: a is not None)
    time = fields.Integer(validate=lambda a: a >= 0)
    cook_time = fields.Integer(validate=lambda a: a >= 0)
    prep_time = fields.Integer(validate=lambda a: a >= 0)
    yields = fields.Integer(validate=lambda a: a >= 0)
    source = fields.String()
    server_curated = fields.Boolean()
    photo = fields.String()
    visibility = fields.Integer(validate=lambda a: a >= 0)
    items = fields.List(fields.Nested(RecipeItem()))
    tags = fields.List(fields.String())
    linked_recipes = _linked_recipes()


class UpdateRecipe(Schema):
    class Meta:
        unknown = EXCLUDE

    class RecipeItem(Schema):
        name = fields.String(required=True, validate=lambda a: a and not a.isspace())
        description = fields.String()
        optional = fields.Boolean(load_default=True)
        # KitchenOwlPlus: optional; omitted by older clients (keeps stored value)
        original_text = fields.String(allow_none=True, validate=validate.Length(max=1000))
        prep = fields.String(allow_none=True, validate=validate.Length(max=500))

    name = fields.String(validate=lambda a: a and not a.isspace())
    description = fields.String(validate=lambda a: a is not None)
    time = fields.Integer(validate=lambda a: a >= 0)
    cook_time = fields.Integer(validate=lambda a: a >= 0)
    prep_time = fields.Integer(validate=lambda a: a >= 0)
    yields = fields.Integer(validate=lambda a: a >= 0)
    source = fields.String()
    server_curated = fields.Boolean()
    photo = fields.String()
    visibility = fields.Integer(validate=lambda a: a >= 0)
    items = fields.List(fields.Nested(RecipeItem()))
    tags = fields.List(fields.String())
    linked_recipes = _linked_recipes()


class SearchByNameRequest(Schema):
    query = fields.String(required=True, validate=lambda a: a and not a.isspace())
    page = fields.Integer(validate=lambda a: a >= 0, load_default=0)
    language = fields.String()
    only_ids = fields.Boolean(
        load_default=False,
    )


class SearchByTagRequest(Schema):
    tag = fields.String(required=True, validate=lambda a: a and not a.isspace())
    page = fields.Integer(validate=lambda a: a >= 0, load_default=0)
    language = fields.String()


class GetAllFilterRequest(Schema):
    filter = fields.List(fields.String())


class AddItemByName(Schema):
    name = fields.String(required=True)
    description = fields.String()


class RemoveItem(Schema):
    item_id = fields.Integer(
        required=True,
    )


class ScrapeRecipe(Schema):
    url = fields.String(required=True, validate=lambda a: a and not a.isspace())
    stream = fields.Boolean(load_default=False)


class GenerateRecipe(Schema):
    class Message(Schema):
        role = fields.String(
            required=True, validate=validate.OneOf(["user", "assistant"])
        )
        content = fields.String(required=True, validate=validate.Length(1, 20000))

    messages = fields.List(
        fields.Nested(Message()), required=True, validate=validate.Length(1, 50)
    )


class SuggestionsRecipe(Schema):
    language = fields.String()
