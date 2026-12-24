"""KitchenOwlPlus: recipes that contain other recipes."""

import pytest


@pytest.fixture
def make(user_client_with_household, household_id):
    """Create a recipe from item names and links; returns its JSON."""

    def _make(name, items=(), links=None, status=200):
        body = {
            "name": name,
            "description": "",
            "items": [
                {"name": i, "description": "1", "optional": False} for i in items
            ],
        }
        if links is not None:
            body["linked_recipes"] = links
        response = user_client_with_household.post(
            f"/api/household/{household_id}/recipe", json=body
        )
        assert response.status_code == status, response.get_data(as_text=True)
        return response.get_json() if status == 200 else None

    return _make


@pytest.fixture
def get(user_client_with_household):
    return lambda id: user_client_with_household.get(f"/api/recipe/{id}").get_json()


@pytest.fixture
def update(user_client_with_household):
    return lambda id, body: user_client_with_household.post(
        f"/api/recipe/{id}", json=body
    )


@pytest.fixture
def sloppy_joe(make):
    """Sloppy Joe -> TVP meatsauce -> Basic TVP."""
    tvp = make("Basic TVP", ["tvp", "broth"])
    sauce = make(
        "TVP meatsauce",
        ["rehydrated tvp", "tomato"],
        [{"recipe_id": tvp["id"], "batches": 0.5, "item_name": "Rehydrated TVP"}],
    )
    joe = make("Sloppy Joe", ["buns"], [{"recipe_id": sauce["id"]}])
    return joe, sauce, tvp


def test_links_nest(sloppy_joe, get):
    [sauce] = get(sloppy_joe[0]["id"])["linked_recipes"]
    assert sauce["recipe"]["name"] == "TVP meatsauce"
    assert sauce["batches"] == 1
    assert sauce["item_name"] is None
    [tvp] = sauce["recipe"]["linked_recipes"]
    assert tvp["batches"] == 0.5
    assert tvp["item_name"] == "rehydrated tvp"
    assert {i["name"] for i in tvp["recipe"]["items"]} == {"tvp", "broth"}
    assert tvp["recipe"]["linked_recipes"] == []


def test_planner_and_list_include_links(
    user_client_with_household, household_id, sloppy_joe
):
    client = user_client_with_household
    client.post(
        f"/api/household/{household_id}/planner/recipe",
        json={"recipe_id": sloppy_joe[0]["id"]},
    )
    [plan] = client.get(f"/api/household/{household_id}/planner").get_json()
    assert plan["recipe"]["linked_recipes"][0]["recipe"]["name"] == "TVP meatsauce"
    recipes = client.get(f"/api/household/{household_id}/recipe").get_json()
    assert sum(len(r["linked_recipes"]) for r in recipes) == 2


def test_older_clients_keep_links(sloppy_joe, get, update):
    joe = sloppy_joe[0]["id"]
    assert update(joe, {"name": "Sloppy Joes"}).status_code == 200
    assert len(get(joe)["linked_recipes"]) == 1


def test_change_and_remove_links(sloppy_joe, get, update):
    _, sauce, tvp = sloppy_joe
    link = {"recipe_id": tvp["id"], "batches": 2, "item_name": None}
    assert update(sauce["id"], {"linked_recipes": [link]}).status_code == 200
    [stored] = get(sauce["id"])["linked_recipes"]
    assert (stored["batches"], stored["item_name"]) == (2, None)

    assert update(sauce["id"], {"linked_recipes": []}).status_code == 200
    assert get(sauce["id"])["linked_recipes"] == []


def test_removed_ingredient_is_no_longer_named(sloppy_joe, get, update):
    sauce = sloppy_joe[1]["id"]
    items = [{"name": "tomato", "description": "1", "optional": False}]
    assert update(sauce, {"items": items}).status_code == 200
    [link] = get(sauce)["linked_recipes"]
    assert link["item_name"] is None


def test_loops_are_refused(sloppy_joe, get, update):
    joe, sauce, tvp = (r["id"] for r in sloppy_joe)
    for linked in (tvp, sauce, joe):
        body = {"name": "Changed", "linked_recipes": [{"recipe_id": linked}]}
        assert update(tvp, body).status_code == 400
    # Refused before anything was saved
    assert get(tvp)["name"] == "Basic TVP"


def test_duplicate_unknown_and_too_deep(make):
    first = make("Level 1", ["a"])["id"]
    make("Dup", links=[{"recipe_id": first}, {"recipe_id": first}], status=400)
    make("Unknown", links=[{"recipe_id": 9999}], status=400)
    make("Zero", links=[{"recipe_id": first, "batches": 0}], status=400)
    last = first
    for level in range(2, 6):
        last = make(f"Level {level}", links=[{"recipe_id": last}])["id"]
    make("Level 6", links=[{"recipe_id": last}], status=400)


def test_other_households_recipe_is_refused(user_client_with_household, make):
    client = user_client_with_household
    other = client.post("/api/household", json={"name": "Other"}).get_json()["id"]
    foreign = client.post(
        f"/api/household/{other}/recipe", json={"name": "Foreign", "description": ""}
    ).get_json()["id"]
    make("Mine", links=[{"recipe_id": foreign}], status=400)


def test_public_view_hides_linked_recipes(admin_client, make, update):
    """Another user opening a public recipe mustn't see the private recipe inside it."""
    from app.models import Recipe

    private = make("Secret sauce", ["x"])["id"]
    public = make("Public", links=[{"recipe_id": private}])["id"]
    update(public, {"visibility": 2})
    assert "linked_recipes" not in Recipe.find_by_id(public).obj_to_public_dict()


def test_deleting_linked_recipe_or_parent(user_client_with_household, sloppy_joe, get):
    joe, sauce, tvp = (r["id"] for r in sloppy_joe)
    client = user_client_with_household
    assert client.delete(f"/api/recipe/{tvp}").status_code == 200
    assert get(sauce)["linked_recipes"] == []
    assert {i["name"] for i in get(sauce)["items"]} == {"rehydrated tvp", "tomato"}
    assert client.delete(f"/api/recipe/{joe}").status_code == 200
    assert get(sauce)["name"] == "TVP meatsauce"


def test_item_delete_and_merge(sloppy_joe, get):
    from app.models import Item, Recipe

    sauce = sloppy_joe[1]["id"]
    household = Recipe.find_by_id(sauce).household_id
    soaked = Item.create_by_name(household, "soaked tvp")
    soaked.merge(Item.find_by_name(household, "rehydrated tvp"))
    assert get(sauce)["linked_recipes"][0]["item_name"] == "soaked tvp"

    Item.find_by_name(household, "soaked tvp").delete()
    [link] = get(sauce)["linked_recipes"]
    assert link["item_name"] is None


def test_export_import_round_trip(user_client_with_household, household_id, sloppy_joe):
    client = user_client_with_household
    export = client.get(f"/api/household/{household_id}/export").get_json()
    other = client.post("/api/household", json={"name": "Copy"}).get_json()["id"]
    response = client.post(
        f"/api/household/{other}/import", json={"recipes": export["recipes"]}
    )
    assert response.status_code == 200, response.get_data(as_text=True)
    recipes = {
        r["name"]: r for r in client.get(f"/api/household/{other}/recipe").get_json()
    }
    [link] = recipes["TVP meatsauce"]["linked_recipes"]
    assert link["recipe"]["id"] == recipes["Basic TVP"]["id"]
    assert (link["batches"], link["item_name"]) == (0.5, "rehydrated tvp")
    assert len(recipes["Sloppy Joe"]["linked_recipes"]) == 1
