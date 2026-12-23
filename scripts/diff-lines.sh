#!/usr/bin/env bash
# Canonical changed-line extractor: prints ONLY changed lines, prefixed -/+ (no headers/hunks).
# Usage: diff-lines.sh <old> <new>
# Exit: 0 = compared (identical or different; the -/+ lines are the answer);
#       diff's own status (>= 2) on trouble (missing/unreadable input), so a failed comparison
#       is never reported as "0 changed lines".
set -u
rc=0
diff --unchanged-line-format= --old-line-format='-%L' --new-line-format='+%L' "$1" "$2" || rc=$?
[ "$rc" -le 1 ] || { echo "diff-lines: diff failed (status $rc)" >&2; exit "$rc"; }
exit 0
