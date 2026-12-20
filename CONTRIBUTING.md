# Contributing

Issues and pull requests are welcome. Every change:
- keeps `python3 tools/check_manifest.py` and `ruff check` green (CI runs both on each pull request);
- adds a changelog fragment `changelog.d/<issue>.<section>.md` (section: added, changed, fixed or removed) instead of
  editing CHANGELOG.md;
- says in the pull request whether AI helped and how much; commits made with AI help carry an `Assisted-by:` trailer.

A change to a forked project (art, frameworks/base, ...) goes to that fork's `lineage-21.0-merged` branch, or better
upstream to LineageOS-UL or LineageOS.
