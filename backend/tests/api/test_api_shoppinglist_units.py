"""KitchenOwlPlus: recipe amounts add up on the list whatever the unit's spelling."""


def test_recipe_items_with_different_unit_spellings_add_up(
    user_client_with_household, household_id, shoppinglist_id
):
    client = user_client_with_household
    item = client.post(
        f"/api/household/{household_id}/item", json={"name": "Salsa"}
    ).get_json()

    def add(description):
        res = client.post(
            f"/api/shoppinglist/{shoppinglist_id}/recipeitems",
            json={
                "items": [
                    {"id": item["id"], "name": "Salsa", "description": description}
                ]
            },
        )
        assert res.status_code == 200
        [on_list] = client.get(f"/api/shoppinglist/{shoppinglist_id}/items").get_json()
        return on_list["description"]

    assert add("2 cup") == "2 cups"  # older recipes have the singular
    assert add("1 cup") == "3 cups"
    assert add("8 ounce") == "3 cups, 8 ounces"
    assert add("1 oz") == "3 cups, 9 ounces"
