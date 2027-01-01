"""Compare CSVs with headers clip,event,seconds. Use one row per event onset."""
import argparse
import csv
import json
import math
from collections import defaultdict


def read(path):
    with open(path, encoding="utf-8-sig", newline="") as stream:
        for row in csv.DictReader(stream):
            seconds = float(row["seconds"])
            key = (row["clip"].strip(), row["event"].strip())
            if not all(key) or not math.isfinite(seconds) or seconds < 0:
                raise ValueError("Expected clip, event and finite nonnegative seconds")
            yield key, seconds


def score(truth, predicted, tolerance):
    if not 0 <= tolerance < math.inf:
        raise ValueError("Invalid tolerance")
    groups = defaultdict(lambda: ([], []))
    for side, rows in enumerate([truth, predicted]):
        for key, time in rows:
            groups[key][side].append(time)
    hits = misses = extras = 0
    for actual, detected in groups.values():
        actual.sort()
        detected.sort()
        i = j = 0
        # Ordered one-to-one matching maximizes hits inside a fixed window.
        while i < len(actual) and j < len(detected):
            delta = detected[j] - actual[i]
            if abs(delta) <= tolerance:
                hits += 1
                i += 1
                j += 1
            elif delta < 0:
                extras += 1
                j += 1
            else:
                misses += 1
                i += 1
        misses += len(actual) - i
        extras += len(detected) - j
    return dict(hits=hits, misses=misses, extras=extras,
                precision=hits/(hits+extras) if hits+extras else None,
                recall=hits/(hits+misses) if hits+misses else None)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("truth")
    parser.add_argument("predicted")
    parser.add_argument("--tolerance", type=float, default=0.5)
    args = parser.parse_args()
    print(json.dumps(score(read(args.truth), read(args.predicted), args.tolerance)))
