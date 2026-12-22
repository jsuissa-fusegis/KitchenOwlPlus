from app import app
from app.models import History

import os
import time
from dbscan1d.core import DBSCAN1D
import numpy as np

# KitchenOwlPlus: default gap between two ticked-off items that still counts as
# the same shopping trip (upstream's hard-coded 600 s).
DEFAULT_TRIP_GAP_MINUTES = 10


def tripGapSeconds() -> int:
    """Max seconds between two ticked-off items in the same shopping trip.

    Read from SHOPPING_TRIP_GAP_MINUTES so slow shoppers (long pauses between
    ticks) can still have a trip recognized as one. Invalid or out-of-range
    values fall back to the default rather than breaking the nightly job.
    """
    raw = os.getenv("SHOPPING_TRIP_GAP_MINUTES", "")
    try:
        minutes = int(raw)
    except ValueError:
        return DEFAULT_TRIP_GAP_MINUTES * 60
    # Above a few hours, separate trips on the same day would merge into one.
    if not 1 <= minutes <= 240:
        return DEFAULT_TRIP_GAP_MINUTES * 60
    return minutes * 60


def clusterShoppings(shoppinglist_id: int) -> list | None:
    dropped = History.find_dropped_by_shoppinglist_id(shoppinglist_id)

    if len(dropped) == 0:
        app.logger.info("no history to investigate")
        return None

    # determine shopping instances via clustering
    times = [int(time.mktime(d.created_at.timetuple())) for d in dropped]

    timestamps = np.array(times)
    # time distance for items to be considered in one shopping action (in seconds)
    eps = tripGapSeconds()
    # minimum size for clusters to be accepted
    min_samples = 5
    dbs = DBSCAN1D(eps=eps, min_samples=min_samples)
    labels = dbs.fit_predict(timestamps)

    if labels is None or len(labels) == 0:
        app.logger.info("no shopping instances identified")
        return None

    # extract indices of clusters into lists
    cluster_count = max(labels) + 1
    clusters = [[] for i in range(cluster_count)]
    for i in range(len(labels)):
        label = labels[i]
        if labels[i] > -1:
            clusters[label].append(i)

    # indices to list of itemlists for each found shopping instance
    shopping_instances = [[dropped[i].item_id for i in cluster] for cluster in clusters]

    # remove duplicates in the instances
    shopping_instances = [list(set(instance)) for instance in shopping_instances]

    return shopping_instances
