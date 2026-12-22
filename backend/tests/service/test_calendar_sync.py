"""KitchenOwlPlus: "not cooking" days from an iCal feed (synthetic calendar)."""

from datetime import date
from pathlib import Path

from app.service.calendar_sync import (
    DEFAULT_KEYWORDS,
    keyword_matches,
    not_cooking_days,
    validate_feed_url,
)

ICS = (Path(__file__).parent / "fixtures" / "not_cooking.ics").read_bytes()
START = date(2027, 1, 1)


def days():
    return [(e.day, e.title) for e in not_cooking_days(ICS, DEFAULT_KEYWORDS, START)]


def test_finds_matching_events_in_window():
    assert days() == [
        (date(2027, 1, 4), "Leftovers"),
        (date(2027, 1, 5), "Eat out with Sam"),
        # 05:00 UTC on the 8th is the evening of the 7th in Los Angeles
        (date(2027, 1, 7), "Order in pizza"),
        (date(2027, 1, 10), "Restaurant week"),
        (date(2027, 1, 11), "Leftovers"),
        (date(2027, 1, 11), "Restaurant week"),
        (date(2027, 1, 18), "Leftovers"),
    ]


def test_recurring_occurrences_get_their_own_source_uid():
    uids = [
        e.source_uid
        for e in not_cooking_days(ICS, DEFAULT_KEYWORDS, START)
        if e.title == "Leftovers"
    ]
    assert uids == [
        "leftovers-weekly@test/2027-01-04",
        "leftovers-weekly@test/2027-01-11",
        "leftovers-weekly@test/2027-01-18",
    ]


def test_window_limits_days():
    entries = not_cooking_days(ICS, DEFAULT_KEYWORDS, START, days=5)
    assert [e.day for e in entries] == [date(2027, 1, 4), date(2027, 1, 5)]


def test_custom_keywords():
    entries = not_cooking_days(ICS, ["cook"], START)
    assert [(e.day, e.title) for e in entries] == [(date(2027, 1, 6), "Cook lasagna")]


def test_keyword_matches_whole_words_only():
    assert keyword_matches("Eat OUT  with Sam", ["eat out"])
    assert keyword_matches("Takeout night", ["takeout"])
    assert not keyword_matches("Furniture delivery", DEFAULT_KEYWORDS)
    assert keyword_matches("Food delivery", DEFAULT_KEYWORDS)
    assert not keyword_matches("Restaurants", ["restaurant"])
    assert not keyword_matches("Cook", ["eat out"])


def test_validate_feed_url():
    assert (
        validate_feed_url("https://calendar.google.com/calendar/ical/x/basic.ics")
        is None
    )
    assert validate_feed_url("webcal://example.com/cal.ics") is None
    assert validate_feed_url("http://example.com/cal.ics")
    assert validate_feed_url("file:///etc/passwd")
    assert validate_feed_url("not a url")
