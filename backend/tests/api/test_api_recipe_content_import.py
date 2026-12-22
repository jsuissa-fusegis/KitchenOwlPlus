"""API tests for the KitchenOwlPlus /recipe/import-content endpoint."""


def test_import_content_text(user_client_with_household, household_id):
    response = user_client_with_household.post(
        f"/api/household/{household_id}/recipe/import-content",
        json={
            "text": "Toast\nIngredients\n1 slice bread\nSteps\nToast the bread.",
            "source_url": "https://example.com/toast",
        },
    )
    assert response.status_code == 200
    data = response.get_json()
    assert data["recipe"]["name"] == "Toast"
    assert data["recipe"]["source"] == "https://example.com/toast"
    assert data["recipe"]["description"] == "Toast the bread."
    assert len(data["items"]) == 1


def test_import_content_stream(user_client_with_household, household_id):
    response = user_client_with_household.post(
        f"/api/household/{household_id}/recipe/import-content",
        json={"text": "Toast\n1 slice bread\nToast it.", "stream": True},
        headers={"Accept": "application/x-ndjson"},
    )
    assert response.status_code == 200
    lines = [line for line in response.get_data(as_text=True).splitlines() if line]
    assert '"status": "done"' in lines[-1] or '"status":"done"' in lines[-1]


def test_import_content_requires_exactly_one_input(
    user_client_with_household, household_id
):
    url = f"/api/household/{household_id}/recipe/import-content"
    assert user_client_with_household.post(url, json={}).status_code == 400
    both = {"text": "a", "html": "<p>a</p>"}
    assert user_client_with_household.post(url, json=both).status_code == 400


def test_import_content_rejects_non_http_source(
    user_client_with_household, household_id
):
    response = user_client_with_household.post(
        f"/api/household/{household_id}/recipe/import-content",
        json={"text": "Toast\n1 slice bread", "source_url": "javascript:alert(1)"},
    )
    assert response.status_code == 400


def test_import_content_rejects_oversized_text(
    user_client_with_household, household_id
):
    response = user_client_with_household.post(
        f"/api/household/{household_id}/recipe/import-content",
        json={"text": "x" * 100_001},
    )
    assert response.status_code == 400


def test_import_content_requires_auth(client):
    response = client.post("/api/household/1/recipe/import-content", json={"text": "a"})
    assert response.status_code == 401
