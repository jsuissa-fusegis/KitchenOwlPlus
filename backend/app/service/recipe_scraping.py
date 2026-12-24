from collections.abc import Generator
import re
from typing import Any
from flask import current_app
from importlib.metadata import version
from requests_hardened import Config, Manager
import requests
from app.config import FRONT_URL
from app.errors import ForbiddenRequest
from app.models.recipe import RecipeVisibility
from app.models import Recipe, Household
from app.service.bounded_fetch import MAX_PAGE_BYTES, fetch_bounded
from app.service.recipe_content_import import looks_like_bot_check
from app.service.recipe_public_scraping import (
    scrapeHTML,
    scrapeHTMLLLM,
    scrapeHTMLLLMStream,
    scrapeHTMLStream,
)

# read from the package metadata: importing recipe_scrapers loads every scraper
recipe_scrapers_version = version("recipe-scrapers")
# taken from the recipe-scrapers library to circumvent anti-scraping measures that block requests with the default user agent
USER_AGENT = f"Mozilla/5.0 (compatible; Windows NT 10.0; Win64; x64; rv:{recipe_scrapers_version}) recipe-scrapers/{recipe_scrapers_version}"

request_manager = Manager(
    Config(
        default_timeout=(2, 10),
        never_redirect=False,
        ip_filter_enable=True,
        ip_filter_allow_loopback_ips=False,
        user_agent_override=USER_AGENT,
    )
)


def scrapePublicStream(
    url: str, html: str, household: Household
) -> Generator[dict[str, Any], None, dict[str, Any] | None]:
    res = yield from scrapeHTMLStream(url, html, household)
    if not res:
        res = yield from scrapeHTMLLLMStream(url, html, household)
    return res


def scrapePublic(url: str, html: str, household: Household) -> dict | None:
    res = scrapeHTML(url, html, household)
    if not res:
        res = scrapeHTMLLLM(url, html, household)
    return res


def scrapeLocal(recipe_id: int, household: Household):
    recipe = Recipe.find_by_id(recipe_id)
    if not recipe:
        return None
    if recipe.visibility == RecipeVisibility.PRIVATE:
        recipe.checkAuthorized()
    recipe.server_scrapes = recipe.server_scrapes + 1
    recipe.save()

    items = {}
    for ingredient in recipe.items:
        items[ingredient.item.name + " " + ingredient.description] = (
            ingredient.obj_to_item_dict()
        )

    return {
        "recipe": recipe.obj_to_dict()
        | {
            "id": None,
            "visibility": RecipeVisibility.PRIVATE,
            "source": "kitchenowl:///recipe/" + str(recipe.id),
        },
        "items": items,
    }


def scrapeKitchenOwl(
    original_url: str, api_url: str, recipe_id: int
) -> dict[str, Any] | None:
    try:
        # KitchenOwlPlus: bounded size/time; api_url comes from the user's URL
        res = fetch_bounded(request_manager, f"{api_url}/recipe/{recipe_id}", MAX_PAGE_BYTES)
    except Exception:
        return None
    if res.status_code != requests.codes.ok:
        if res.status_code == requests.codes.unauthorized:
            raise ForbiddenRequest()
        return None

    recipe = res.json() | {
        "id": None,
        "visibility": RecipeVisibility.PRIVATE,
        "source": original_url,
    }
    if recipe["photo"] is not None:
        recipe["photo"] = api_url + "/upload/" + recipe["photo"]
    items = {}

    for ingredient in recipe["items"]:
        items[ingredient["name"] + " " + ingredient["description"]] = ingredient

    return {"recipe": recipe, "items": items}


def scrapeStream(
    url: str, household: Household
) -> Generator[dict[str, Any], None, dict[str, Any] | None]:
    localMatch = re.match(
        r"(kitchenowl:\/\/|"
        + re.escape((FRONT_URL or "").removesuffix("/"))
        + r")\/recipe\/(\d+)",
        url,
    )
    if localMatch:
        return scrapeLocal(int(localMatch.group(2)), household)

    kitchenowlMatch = re.match(
        r"((https?:\/\/)?app\.kitchenowl\.org|.+)\/recipe\/(\d+)", url
    )
    if kitchenowlMatch and url.startswith("https://app.kitchenowl.org/"):
        yield {"status": "fetching_website"}
        return scrapeKitchenOwl(
            url, "https://app.kitchenowl.org/api", int(kitchenowlMatch.group(3))
        )
    if "http" not in url:
        url = "http://" + url

    yield {"status": "fetching_website"}
    try:
        # KitchenOwlPlus: bounded size/time (small VM)
        res = fetch_bounded(request_manager, url, MAX_PAGE_BYTES)
    except (requests.ConnectionError, requests.Timeout) as e:
        # KitchenOwlPlus: the site never answered. On an IPv6-only server that is every
        # IPv4-only site. (The SSRF filter raises a different error and stays "unsupported".)
        current_app.logger.warning("Could not reach %s: %s", url, type(e).__name__)
        yield {"status": "site_unreachable"}
        return None
    except Exception:
        current_app.logger.exception("Failed to fetch recipe from %s", url)
        return None
    if res.status_code != requests.codes.ok:
        current_app.logger.warning(
            "Failed to fetch recipe from %s, status code: %s", url, res.status_code
        )
        # KitchenOwlPlus: tell clients the site refused us (older clients ignore the event)
        if looks_like_bot_check(res.status_code, res.text):
            yield {"status": "blocked_by_site"}
        return None

    if kitchenowlMatch and "<title>KitchenOwl</title>" in res.text:
        return scrapeKitchenOwl(
            url, kitchenowlMatch.group(1) + "/api", int(kitchenowlMatch.group(3))
        )

    # KitchenOwlPlus: some challenge pages return 200; don't parse them or send them to the LLM
    if looks_like_bot_check(res.status_code, res.text):
        yield {"status": "blocked_by_site"}
        return None

    yield {"status": "scraping_recipe"}
    return (yield from scrapePublicStream(url, res.text, household))


def scrape(url: str, household: Household) -> dict[str, Any] | None:
    gen = scrapeStream(url, household)
    try:
        while True:
            next(gen)
    except StopIteration as e:
        return e.value
