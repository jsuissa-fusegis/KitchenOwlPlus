"""Add "not cooking" days from a calendar to the meal plan (KitchenOwlPlus fork).

The household gives the *secret address in iCal format* of a Google (or any iCal)
calendar. Events in the coming weeks whose title contains one of the household's
keywords ("eat out", "order in", "leftovers", ...) become a dinner note on that day,
titled like the event. Days that need a recipe are then the ones with an empty dinner.

The sync owns the notes it creates (``source_uid`` is set): it updates them when the
event changes and removes them when the event goes away. Past days are never touched.

Security: the iCal address is a secret that grants read access to the whole calendar.
It is fetched through the SSRF-hardened manager with size/time caps, and is never
logged or returned by the API. Only matching events' titles and dates are stored.
"""

from __future__ import annotations

import re
from collections.abc import Iterable
from dataclasses import dataclass
from datetime import date, datetime, timedelta
from urllib.parse import urlparse
from zoneinfo import ZoneInfo, ZoneInfoNotFoundError

import requests
from flask import current_app

from app import db
from app.models.meal_plan import PlannerCalendarFeed, PlannerNote
from app.service.bounded_fetch import fetch_bounded

DEFAULT_KEYWORDS = [
    "eat out",
    "eating out",
    "dine out",
    "dining out",
    "dinner out",
    "order in",
    "ordering in",
    "takeout",
    "take out",
    "take-out",
    # not plain "delivery": "Furniture delivery" isn't about dinner
    "food delivery",
    "leftovers",
    "restaurant",
    "no cook",
    "not cooking",
]

# How far ahead to look. Further out is rarely planned and only costs parsing time.
SYNC_DAYS = 42
MAX_FEED_BYTES = 10 * 1024 * 1024  # a busy multi-year calendar is a few MB
NOTE_MEAL = "dinner"


@dataclass(frozen=True)
class NotCookingDay:
    uid: str
    day: date
    title: str

    @property
    def source_uid(self) -> str:
        # One note per event occurrence (recurring events share a UID).
        return f"{self.uid}/{self.day.isoformat()}"


def validate_feed_url(url: str) -> str | None:
    """Return an error message for an unusable feed URL, else None."""
    parsed = urlparse(url.strip())
    if parsed.scheme not in ("https", "webcal") or not parsed.netloc:
        return "Use the calendar's secret address in iCal format (https://...ics)."
    return None


def _fetch_url(url: str) -> str:
    # webcal:// is just https:// for calendar apps.
    if url.startswith("webcal://"):
        url = "https://" + url[len("webcal://") :]
    return url


def keyword_matches(title: str, keywords: Iterable[str]) -> bool:
    """True if ``title`` contains a keyword as whole words, ignoring case."""
    text = " ".join(title.lower().split())
    for keyword in keywords:
        k = " ".join(keyword.lower().split())
        if k and re.search(r"(?<!\w)" + re.escape(k) + r"(?!\w)", text):
            return True
    return False


def not_cooking_days(
    ics: str | bytes,
    keywords: Iterable[str],
    start: date,
    days: int = SYNC_DAYS,
) -> list[NotCookingDay]:
    """Matching events between ``start`` and ``start + days`` (exclusive).

    Recurring events are expanded. A timed event counts on its local start date
    (the calendar's own time zone); an all-day event on each day it covers.
    """
    import icalendar
    import recurring_ical_events

    keywords = list(keywords)
    calendar = icalendar.Calendar.from_ical(ics)
    tz = _calendar_tz(calendar)
    end = start + timedelta(days=days)

    found: dict[str, NotCookingDay] = {}
    for event in recurring_ical_events.of(calendar).between(start, end):
        title = str(event.get("SUMMARY") or "").strip()
        if not title or not keyword_matches(title, keywords):
            continue
        uid = str(event.get("UID") or title)
        for day in _event_days(event, tz):
            if start <= day < end:
                entry = NotCookingDay(uid=uid, day=day, title=title[:256])
                found[entry.source_uid] = entry
    return sorted(found.values(), key=lambda e: (e.day, e.title))


def _calendar_tz(calendar) -> ZoneInfo | None:
    name = calendar.get("X-WR-TIMEZONE")
    if not name:
        return None
    try:
        return ZoneInfo(str(name))
    except ZoneInfoNotFoundError, ValueError:
        return None


def _event_days(event, tz: ZoneInfo | None) -> list[date]:
    start = event.get("DTSTART").dt
    end_prop = event.get("DTEND")
    if isinstance(start, datetime):
        if start.tzinfo and tz:
            start = start.astimezone(tz)
        return [start.date()]
    # All-day: DTEND is exclusive; a missing DTEND means one day.
    end = end_prop.dt if end_prop else start + timedelta(days=1)
    if isinstance(end, datetime):
        end = end.date()
    days = []
    day = start
    while day < max(end, start + timedelta(days=1)) and len(days) < 31:
        days.append(day)
        day += timedelta(days=1)
    return days


def apply_not_cooking_days(
    household_id: int, entries: list[NotCookingDay], today: date
) -> tuple[int, int]:
    """Create/update/remove the household's calendar notes from ``today`` on.

    Returns (created_or_updated, removed). Notes on past days are left alone.
    """
    existing = {
        n.source_uid: n
        for n in PlannerNote.query.filter(
            PlannerNote.household_id == household_id,
            PlannerNote.source_uid.isnot(None),
        ).all()
    }
    changed = removed = 0
    wanted = {e.source_uid: e for e in entries}

    for uid, entry in wanted.items():
        note = existing.get(uid)
        if note is None:
            note = PlannerNote(
                household_id=household_id,
                source_uid=uid,
                date=entry.day,
                meal=NOTE_MEAL,
                title=entry.title,
            )
            db.session.add(note)
            changed += 1
        elif (note.title, note.date, note.meal) != (entry.title, entry.day, NOTE_MEAL):
            note.title, note.date, note.meal = entry.title, entry.day, NOTE_MEAL
            changed += 1

    for uid, note in existing.items():
        if uid not in wanted and note.date is not None and note.date >= today:
            db.session.delete(note)
            removed += 1

    db.session.commit()
    return changed, removed


def sync_feed(feed: PlannerCalendarFeed, today: date | None = None) -> str | None:
    """Fetch and apply one household's feed. Returns an error message or None."""
    from app.service.recipe_scraping import request_manager

    today = today or date.today()
    error: str | None = None
    try:
        response = fetch_bounded(
            request_manager, _fetch_url(feed.url), max_bytes=MAX_FEED_BYTES
        )
        if response.status_code != 200:
            error = f"The calendar address answered with HTTP {response.status_code}."
        else:
            entries = not_cooking_days(response.content, feed.keyword_list(), today)
            apply_not_cooking_days(feed.household_id, entries, today)
    except requests.RequestException:
        # Never log the URL: it is a secret.
        error = "Could not download the calendar."
    except ValueError:
        error = "The address did not return a valid iCal calendar."
    except Exception:
        current_app.logger.exception(
            "Calendar sync failed for household %s", feed.household_id
        )
        error = "Calendar sync failed."

    feed.last_sync = datetime.now()
    feed.last_error = error
    db.session.commit()
    return error


def sync_all_feeds() -> None:
    """Scheduled job: sync every household's calendar feed."""
    for feed in PlannerCalendarFeed.query.all():
        sync_feed(feed)
