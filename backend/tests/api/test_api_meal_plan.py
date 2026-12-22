"""KitchenOwlPlus: meal slots, moving plans, notes and the calendar feed."""

from datetime import date, timedelta
from pathlib import Path
from types import SimpleNamespace

import pytest

from app.service import calendar_sync

ICS = (
    Path(__file__).parent.parent / "service" / "fixtures" / "not_cooking.ics"
).read_bytes()


def _plan(client, household_id, recipe_id, day, **extra):
    ms = (
        int((date.fromisoformat(day) - date(1970, 1, 1)).total_seconds() * 1000)
        + 12 * 3600 * 1000
    )  # midday UTC so the date never shifts
    response = client.post(
        f"/api/household/{household_id}/planner/recipe",
        json={"recipe_id": recipe_id, "cooking_date": ms, **extra},
    )
    assert response.status_code == 200, response.get_json()


def _plans(client, household_id):
    return client.get(f"/api/household/{household_id}/planner").get_json()


def test_add_with_meal_and_half_serving(
    user_client_with_household, household_id, recipe_with_items
):
    client = user_client_with_household
    _plan(
        client,
        household_id,
        recipe_with_items,
        "2027-01-05",
        meal="dinner",
        servings=0.5,
    )
    [plan] = _plans(client, household_id)
    assert plan["meal"] == "dinner"
    assert plan["servings"] == 0.5
    assert plan["yields"] == 1  # whole number for older clients


def test_add_without_new_fields_still_works(
    user_client_with_household, household_id, recipe_with_items
):
    client = user_client_with_household
    _plan(client, household_id, recipe_with_items, "2027-01-05")
    [plan] = _plans(client, household_id)
    assert plan["meal"] is None
    assert plan["servings"] is None


def test_move_plan_to_other_day_and_meal(
    user_client_with_household, household_id, recipe_with_items
):
    client = user_client_with_household
    _plan(client, household_id, recipe_with_items, "2027-01-05")
    response = client.post(
        f"/api/household/{household_id}/planner/recipe/{recipe_with_items}/plan",
        json={"date": "2027-01-05", "new_date": "2027-01-07", "meal": "lunch"},
    )
    assert response.status_code == 200, response.get_json()
    [plan] = _plans(client, household_id)
    assert plan["meal"] == "lunch"
    assert (
        plan["cooking_date"] // 1000 // 86400
        == (date(2027, 1, 7) - date(1970, 1, 1)).days
    )


def test_move_plan_to_unscheduled_and_back(
    user_client_with_household, household_id, recipe_with_items
):
    client = user_client_with_household
    url = f"/api/household/{household_id}/planner/recipe/{recipe_with_items}/plan"
    _plan(client, household_id, recipe_with_items, "2027-01-05")
    assert (
        client.post(url, json={"date": "2027-01-05", "new_date": None}).status_code
        == 200
    )
    [plan] = _plans(client, household_id)
    assert plan["cooking_date"] < 0  # upstream's "no day"
    assert (
        client.post(url, json={"date": None, "new_date": "2027-01-09"}).status_code
        == 200
    )


def test_move_onto_same_recipe_same_day_is_refused(
    user_client_with_household, household_id, recipe_with_items
):
    client = user_client_with_household
    _plan(client, household_id, recipe_with_items, "2027-01-05")
    _plan(client, household_id, recipe_with_items, "2027-01-06")
    response = client.post(
        f"/api/household/{household_id}/planner/recipe/{recipe_with_items}/plan",
        json={"date": "2027-01-05", "new_date": "2027-01-06"},
    )
    assert response.status_code == 400


def test_set_servings_on_plan(
    user_client_with_household, household_id, recipe_with_items
):
    client = user_client_with_household
    _plan(client, household_id, recipe_with_items, "2027-01-05")
    client.post(
        f"/api/household/{household_id}/planner/recipe/{recipe_with_items}/plan",
        json={"date": "2027-01-05", "servings": 2.5},
    )
    [plan] = _plans(client, household_id)
    assert (plan["servings"], plan["yields"]) == (2.5, 3)


def test_move_unknown_plan_is_404(
    user_client_with_household, household_id, recipe_with_items
):
    response = user_client_with_household.post(
        f"/api/household/{household_id}/planner/recipe/{recipe_with_items}/plan",
        json={"date": "2027-01-05", "new_date": "2027-01-06"},
    )
    assert response.status_code == 404


def test_notes_crud(user_client_with_household, household_id):
    client = user_client_with_household
    base = f"/api/household/{household_id}/planner/notes"
    response = client.post(
        base,
        json={
            "title": "Bagel",
            "date": "2027-01-05",
            "meal": "breakfast",
            "items": [
                {"name": "bagels", "description": "2x"},
                {"name": "cream cheese"},
            ],
        },
    )
    assert response.status_code == 200, response.get_json()
    note = response.get_json()
    assert note["date"] == "2027-01-05"
    assert sorted((i["name"], i["description"]) for i in note["items"]) == [
        ("bagels", "2x"),
        ("cream cheese", ""),
    ]

    response = client.post(
        f"{base}/{note['id']}",
        json={
            "date": None,
            "meal": None,
            "items": [{"name": "bagels", "description": "4x"}],
        },
    )
    assert response.status_code == 200
    note = response.get_json()
    assert (note["date"], note["meal"]) == (None, None)
    assert [(i["name"], i["description"]) for i in note["items"]] == [("bagels", "4x")]

    assert [n["title"] for n in client.get(base).get_json()] == ["Bagel"]
    assert client.delete(f"{base}/{note['id']}").status_code == 200
    assert client.get(base).get_json() == []


def test_note_validation(user_client_with_household, household_id):
    base = f"/api/household/{household_id}/planner/notes"
    client = user_client_with_household
    assert client.post(base, json={"title": ""}).status_code == 400
    assert client.post(base, json={"title": "x", "meal": "brunch"}).status_code == 400


def test_notes_are_per_household(
    user_client_with_household, household_id, admin_username, admin_password
):
    client = user_client_with_household
    base = f"/api/household/{household_id}/planner/notes"
    note = client.post(base, json={"title": "Mine"}).get_json()
    member_auth = client.environ_base["HTTP_AUTHORIZATION"]

    def login(username, password):
        token = client.post(
            "/api/auth", json={"username": username, "password": password}
        ).get_json()["access_token"]
        client.environ_base["HTTP_AUTHORIZATION"] = f"Bearer {token}"

    # A regular user who isn't a member of the household
    login(admin_username, admin_password)
    assert (
        client.post(
            "/api/user/new",
            json={"username": "outsider", "name": "Out", "password": "outsider-pass-1"},
        ).status_code
        == 200
    )
    login("outsider", "outsider-pass-1")
    try:
        assert client.get(base).status_code == 403
        assert client.delete(f"{base}/{note['id']}").status_code == 403
        assert (
            client.post(f"{base}/{note['id']}", json={"title": "x"}).status_code == 403
        )
        assert (
            client.get(f"/api/household/{household_id}/planner/calendar").status_code
            == 403
        )
    finally:
        client.environ_base["HTTP_AUTHORIZATION"] = member_auth


@pytest.fixture
def fake_calendar(monkeypatch):
    calls = []

    def fake_fetch(manager, url, max_bytes, max_seconds=30):
        calls.append(url)
        return SimpleNamespace(status_code=200, content=ICS)

    monkeypatch.setattr(calendar_sync, "fetch_bounded", fake_fetch)

    class FixedDate(date):
        @classmethod
        def today(cls):
            return date(2027, 1, 1)

    monkeypatch.setattr(calendar_sync, "date", FixedDate)
    return calls


def test_calendar_feed_creates_dinner_notes_and_hides_url(
    user_client_with_household, household_id, fake_calendar
):
    client = user_client_with_household
    base = f"/api/household/{household_id}/planner"
    secret = "https://calendar.example.com/calendar/ical/secret-token/basic.ics"
    response = client.post(f"{base}/calendar", json={"url": secret})
    assert response.status_code == 200, response.get_json()
    status = response.get_json()
    assert status["configured"] is True and status["last_error"] is None
    assert "secret-token" not in str(status)
    assert "secret-token" not in str(client.get(f"{base}/calendar").get_json())
    assert fake_calendar == [secret]

    notes = client.get(f"{base}/notes").get_json()
    assert {(n["date"], n["meal"], n["title"]) for n in notes} >= {
        ("2027-01-05", "dinner", "Eat out with Sam"),
        ("2027-01-04", "dinner", "Leftovers"),
    }
    count = len(notes)

    # Syncing again doesn't duplicate
    client.post(f"{base}/calendar/sync")
    assert len(client.get(f"{base}/notes").get_json()) == count

    # Narrower keywords remove the notes that no longer match
    client.post(f"{base}/calendar", json={"keywords": ["eat out"]})
    titles = {n["title"] for n in client.get(f"{base}/notes").get_json()}
    assert titles == {"Eat out with Sam"}

    # Removing the feed removes its upcoming notes
    response = client.delete(f"{base}/calendar")
    assert response.get_json()["configured"] is False
    assert client.get(f"{base}/notes").get_json() == []


def test_calendar_sync_keeps_manual_notes_and_past_days(
    user_client_with_household, household_id, fake_calendar
):
    from app import db
    from app.models.meal_plan import PlannerNote

    client = user_client_with_household
    base = f"/api/household/{household_id}/planner"
    client.post(f"{base}/notes", json={"title": "Pasta night", "date": "2027-01-05"})
    db.session.add(
        PlannerNote(
            household_id=household_id,
            title="Old eat out",
            date=date(2026, 12, 1),
            meal="dinner",
            source_uid="gone@test/2026-12-01",
        )
    )
    db.session.commit()
    client.post(f"{base}/calendar", json={"url": "https://calendar.example.com/a.ics"})
    titles = {n["title"] for n in client.get(f"{base}/notes").get_json()}
    assert {"Pasta night", "Old eat out", "Eat out with Sam"} <= titles


def test_calendar_feed_rejects_bad_url(user_client_with_household, household_id):
    base = f"/api/household/{household_id}/planner"
    response = user_client_with_household.post(
        f"{base}/calendar", json={"url": "http://insecure.example.com/cal.ics"}
    )
    assert response.status_code == 400


def test_calendar_download_error_is_reported(
    user_client_with_household, household_id, monkeypatch
):
    import requests

    def boom(*a, **k):
        raise requests.ConnectionError("https://secret-in-message")

    monkeypatch.setattr(calendar_sync, "fetch_bounded", boom)
    base = f"/api/household/{household_id}/planner"
    status = user_client_with_household.post(
        f"{base}/calendar", json={"url": "https://calendar.example.com/a.ics"}
    ).get_json()
    assert status["last_error"] == "Could not download the calendar."
    assert "secret" not in str(status)


def test_upstream_planner_still_lists_plans_with_new_keys(
    user_client_with_household, household_id, recipe_with_items
):
    client = user_client_with_household
    _plan(
        client,
        household_id,
        recipe_with_items,
        (date.today() + timedelta(days=1)).isoformat(),
    )
    [plan] = _plans(client, household_id)
    assert {"recipe", "cooking_date", "yields", "day", "meal", "servings"} <= set(plan)
