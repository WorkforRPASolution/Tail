#!/bin/bash
# Basic functionality tests for tail
set -e

TAIL_BIN="${TAIL_BIN:-./build/tail}"
TMPDIR=$(mktemp -d)
trap "rm -rf $TMPDIR" EXIT

test_tail_5() {
  # 10-line file, tail -n 5 → last 5 lines
  seq 1 10 > "$TMPDIR/ten.txt"
  result=$("$TAIL_BIN" -n 5 "$TMPDIR/ten.txt")
  expected=$(printf "6\n7\n8\n9\n10")
  [ "$result" = "$expected" ]
}

test_fewer_lines() {
  # 3-line file, tail -n 10 → all 3 lines
  printf "a\nb\nc\n" > "$TMPDIR/three.txt"
  result=$("$TAIL_BIN" -n 10 "$TMPDIR/three.txt")
  expected=$(printf "a\nb\nc")
  [ "$result" = "$expected" ]
}

test_empty() {
  # Empty file → empty output
  > "$TMPDIR/empty.txt"
  result=$("$TAIL_BIN" -n 5 "$TMPDIR/empty.txt")
  [ -z "$result" ]
}

test_not_found() {
  # Non-existent file → exit 1, stderr message
  if "$TAIL_BIN" -n 5 "$TMPDIR/nonexistent.txt" 2>/dev/null; then
    return 1  # Should have failed
  fi
  # Check stderr has message
  err=$("$TAIL_BIN" -n 5 "$TMPDIR/nonexistent.txt" 2>&1 || true)
  echo "$err" | grep -qi "cannot open\|no such\|error"
}

test_no_args() {
  # No arguments → usage message, exit 1
  if "$TAIL_BIN" 2>/dev/null; then
    return 1  # Should have failed
  fi
  err=$("$TAIL_BIN" 2>&1 || true)
  echo "$err" | grep -qi "usage"
}

test_single_line() {
  # tail -n 1 → only last line
  seq 1 100 > "$TMPDIR/hundred.txt"
  result=$("$TAIL_BIN" -n 1 "$TMPDIR/hundred.txt")
  [ "$result" = "100" ]
}

test_no_trailing_newline() {
  # File without trailing newline
  printf "line1\nline2\nline3" > "$TMPDIR/notrail.txt"
  result=$("$TAIL_BIN" -n 2 "$TMPDIR/notrail.txt")
  expected=$(printf "line2\nline3")
  [ "$result" = "$expected" ]
}

# Run specific test or all
if [ -n "$1" ]; then
  "$1"
else
  test_tail_5
  test_fewer_lines
  test_empty
  test_not_found
  test_no_args
  test_single_line
  test_no_trailing_newline
fi
