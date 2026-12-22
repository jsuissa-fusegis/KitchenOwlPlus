"""Tests for the configurable shopping-trip gap (KitchenOwlPlus)."""

import pytest

from app.jobs.cluster_shoppings import tripGapSeconds


@pytest.mark.parametrize(
    "value,expected",
    [
        (None, 600),  # unset -> upstream default
        ("30", 1800),
        ("1", 60),
        ("240", 14400),
        ("0", 600),  # out of range -> default
        ("241", 600),
        ("-5", 600),
        ("abc", 600),
        ("", 600),
    ],
)
def test_trip_gap_seconds(monkeypatch, value, expected):
    if value is None:
        monkeypatch.delenv("SHOPPING_TRIP_GAP_MINUTES", raising=False)
    else:
        monkeypatch.setenv("SHOPPING_TRIP_GAP_MINUTES", value)
    assert tripGapSeconds() == expected
