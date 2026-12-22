"""Recipe import from user-provided content (KitchenOwlPlus fork).

``POST /api/household/<id>/recipe/import-content`` takes pasted HTML or plain text instead of
a URL, so nothing is fetched server-side. It responds like ``/recipe/scrape``, so clients can
reuse the review-and-save screen. The routes attach to upstream's ``recipeHousehold``
blueprint, which keeps the upstream diff to a single import line.
"""

from typing import Any
from urllib.parse import urlparse

from flask import Response, current_app, jsonify, request, stream_with_context
from flask_jwt_extended import jwt_required
from marshmallow import Schema, ValidationError, fields, validate, validates_schema

from app.errors import NotFoundRequest
from app.helpers import authorize_household, validate_args
from app.models import Household
from app.service.recipe_content_import import (
    MAX_HTML_CHARS,
    MAX_TEXT_CHARS,
    importContentStream,
)

from .recipe_controller import recipeHousehold


def _http_url(value: str) -> None:
    # Must raise: marshmallow ignores a validator's return value. Only http(s) is allowed,
    # since the source is shown as a clickable link (blocks javascript:/data: URLs).
    parsed = urlparse(value)
    if parsed.scheme not in ("http", "https") or not parsed.netloc:
        raise ValidationError("source_url must be an http(s) URL.")


class ImportContent(Schema):
    html = fields.String(validate=validate.Length(min=1, max=MAX_HTML_CHARS))
    text = fields.String(validate=validate.Length(min=1, max=MAX_TEXT_CHARS))
    # Only stored as the recipe's source link; never fetched.
    source_url = fields.String(
        allow_none=True,
        validate=[validate.Length(max=2048), _http_url],
    )
    use_ai = fields.Boolean(load_default=False)
    stream = fields.Boolean(load_default=False)

    @validates_schema
    def exactly_one_content(self, data: dict[str, Any], **kwargs: Any) -> None:
        if bool(data.get("html")) == bool(data.get("text")):
            raise ValidationError("Provide exactly one of 'html' or 'text'.")


@recipeHousehold.route("/import-content", methods=["POST"])
@jwt_required()
@authorize_household()
@validate_args(ImportContent)
def importRecipeContent(args: dict[str, Any], household_id: int):
    household = Household.find_by_id(household_id)
    if not household:
        raise NotFoundRequest()

    def run():
        return importContentStream(
            household,
            html=args.get("html"),
            text=args.get("text"),
            source_url=args.get("source_url"),
            use_ai=args["use_ai"],
        )

    accept = request.headers.get("Accept", "")
    if (
        args["stream"]
        or "application/x-ndjson" in accept
        or "text/event-stream" in accept
    ):
        is_ndjson = "application/x-ndjson" in accept

        def encode(event: dict[str, Any]) -> str:
            payload = current_app.json.dumps(event)
            return f"{payload}\n" if is_ndjson else f"data: {payload}\n\n"

        def generate():
            gen = run()
            result = None
            try:
                while True:
                    yield encode(next(gen))
            except StopIteration as stop:
                result = stop.value
            yield encode(
                {"status": "done", "data": result}
                if result
                else {"status": "error", "msg": "No recipe found"}
            )

        return Response(
            stream_with_context(generate()),
            mimetype="application/x-ndjson" if is_ndjson else "text/event-stream",
            headers={
                "Cache-Control": "no-cache, no-transform",
                "X-Accel-Buffering": "no",
            },
        )

    gen = run()
    try:
        while True:
            next(gen)
    except StopIteration as stop:
        result = stop.value
    if result:
        return jsonify(result)
    return "No recipe found", 400
