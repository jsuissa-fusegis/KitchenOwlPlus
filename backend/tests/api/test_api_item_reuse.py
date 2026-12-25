"""KitchenOwlPlus: an ingredient created during an import can be picked again."""


def test_created_item_is_searchable_with_its_icon(
    user_client_with_household, household_id
):
    base = f"/api/household/{household_id}/item"
    # The app sends the whole item, including fields the server ignores
    new = {"name": "Smoked Tempeh", "icon": "tofu", "category": None, "id": None}
    created = user_client_with_household.post(base, json=new)
    assert created.status_code == 200
    item = created.get_json()
    assert item["id"] and item["icon"] == "tofu"

    found = user_client_with_household.get(f"{base}/search?query=tempeh").get_json()
    assert [(i["id"], i["icon"]) for i in found if i["name"] == "Smoked Tempeh"] == [
        (item["id"], "tofu")
    ]
