#!/usr/bin/python3
"""OmaControl resolved-alert-thresholds CLI.

Print the active resource alert configuration for the shell collectors so they
never hardcode thresholds:

  omc-thresholds.py [prefs-path]

Output (two lines):
  1. the named profile ("mild" | "medium" | "severe")
  2. a JSON object of resolved thresholds (profile base + per-metric overrides)

Missing/corrupt prefs resolve to "medium" defaults so consumers stay working
even when alert_prefs.json cannot be read.
"""
import json
import os
import sys

# OMC_BACKEND names the backend directory when a caller sets it. Without
# it, use this script's own directory — never "" (the cwd), which would
# put a planted omc_prefs.py ahead of the real one on sys.path.
_BACKEND = os.environ.get("OMC_BACKEND") or os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, _BACKEND)
from omc_prefs import alert_profile, load_alert_prefs, resolve_thresholds

path = sys.argv[1] if len(sys.argv) > 1 else os.path.expanduser(
    "~/.local/share/omcontrol/alert_prefs.json")
d, _ = load_alert_prefs(path)
print(alert_profile(d))
print(json.dumps({k: float(v) for k, v in sorted(resolve_thresholds(d).items())}, allow_nan=False))