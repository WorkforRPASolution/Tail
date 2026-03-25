#!/bin/bash
# Large file tests for tail
set -e

TAIL_BIN="${TAIL_BIN:-./build/tail}"
TMPDIR=$(mktemp -d)
trap "rm -rf $TMPDIR" EXIT

# Generate ~10MB file (about 500K lines)
generate_large() {
  if [ ! -f "$TMPDIR/large.txt" ]; then
    seq 1 500000 > "$TMPDIR/large.txt"
  fi
}

test_large_correct() {
  generate_large
  result=$("$TAIL_BIN" -n 50 "$TMPDIR/large.txt")
  expected=$(seq 499951 500000 | tr '\n' '\n')
  [ "$result" = "$expected" ]
}

test_large_speed() {
  generate_large
  start=$(date +%s)
  "$TAIL_BIN" -n 50 "$TMPDIR/large.txt" > /dev/null
  end=$(date +%s)
  elapsed=$((end - start))
  [ "$elapsed" -lt 2 ]  # Under 2 seconds (generous for CI)
}

test_large_diff() {
  generate_large
  our_result=$("$TAIL_BIN" -n 50 "$TMPDIR/large.txt")
  sys_result=$(tail -n 50 "$TMPDIR/large.txt")
  [ "$our_result" = "$sys_result" ]
}

# Run specific test or all
if [ -n "$1" ]; then
  "$1"
else
  test_large_correct
  test_large_speed
  test_large_diff
fi
