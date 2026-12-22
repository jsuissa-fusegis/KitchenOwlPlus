"""KitchenOwlPlus: recipe ingredients keep their original line and prep note."""


def _create(client, household_id, items):
    response = client.post(
        f"/api/household/{household_id}/recipe",
        json={"name": "Garlic bread", "description": "", "items": items},
    )
    assert response.status_code == 200
    return response.get_json()["id"]


def _items(client, recipe_id):
    response = client.get(f"/api/recipe/{recipe_id}")
    assert response.status_code == 200
    return {i["name"]: i for i in response.get_json()["items"]}


def test_original_text_and_prep_round_trip(user_client_with_household, household_id):
    recipe_id = _create(
        user_client_with_household,
        household_id,
        [
            {
                "name": "garlic",
                "description": "3 cloves",
                "original_text": "3 cloves garlic, minced",
                "prep": "minced",
            }
        ],
    )
    garlic = _items(user_client_with_household, recipe_id)["garlic"]
    assert garlic["original_text"] == "3 cloves garlic, minced"
    assert garlic["prep"] == "minced"


def test_update_without_fields_keeps_them(user_client_with_household, household_id):
    """Older clients (official apps) don't send the fields: keep what's stored."""
    recipe_id = _create(
        user_client_with_household,
        household_id,
        [
            {
                "name": "garlic",
                "description": "3 cloves",
                "prep": "minced",
                "original_text": "3 cloves garlic, minced",
            }
        ],
    )
    response = user_client_with_household.post(
        f"/api/recipe/{recipe_id}",
        json={"items": [{"name": "garlic", "description": "4 cloves"}]},
    )
    assert response.status_code == 200
    garlic = _items(user_client_with_household, recipe_id)["garlic"]
    assert garlic["description"] == "4 cloves"
    assert garlic["prep"] == "minced"
    assert garlic["original_text"] == "3 cloves garlic, minced"


def test_update_can_change_and_clear_prep(user_client_with_household, household_id):
    recipe_id = _create(
        user_client_with_household,
        household_id,
        [{"name": "carrot", "description": "1 lb", "prep": "chopped"}],
    )
    client = user_client_with_household
    client.post(
        f"/api/recipe/{recipe_id}",
        json={"items": [{"name": "carrot", "description": "1 lb", "prep": "diced"}]},
    )
    assert _items(client, recipe_id)["carrot"]["prep"] == "diced"

    client.post(
        f"/api/recipe/{recipe_id}",
        json={"items": [{"name": "carrot", "description": "1 lb", "prep": None}]},
    )
    assert "prep" not in _items(client, recipe_id)["carrot"]


def test_items_without_details_have_no_extra_keys(
    user_client_with_household, household_id
):
    recipe_id = _create(
        user_client_with_household, household_id, [{"name": "salt", "description": ""}]
    )
    salt = _items(user_client_with_household, recipe_id)["salt"]
    assert "prep" not in salt
    assert "original_text" not in salt


def test_overlong_prep_is_rejected(user_client_with_household, household_id):
    response = user_client_with_household.post(
        f"/api/household/{household_id}/recipe",
        json={
            "name": "x",
            "description": "",
            "items": [{"name": "salt", "description": "", "prep": "a" * 501}],
        },
    )
    assert response.status_code == 400
