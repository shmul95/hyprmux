#!/usr/bin/env bash
# Canonical changed-line extractor: prints ONLY changed lines, prefixed -/+ (no headers/hunks).
# Usage: diff-lines.sh <old> <new>
set -u
diff --unchanged-line-format= --old-line-format='-%L' --new-line-format='+%L' "$1" "$2"
true
