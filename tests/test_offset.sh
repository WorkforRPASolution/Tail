#!/bin/bash
# Offset mode tests for tail (--report-offset, --from-offset)
set -e

TAIL_BIN="${TAIL_BIN:-./build/tail}"
TMPDIR=$(mktemp -d)
trap "rm -rf $TMPDIR" EXIT

# Helper: create a test file with known content
make_test_file() {
  printf "line1\nline2\nline3\nline4\nline5\nline6\nline7\nline8\nline9\nline10\n" > "$TMPDIR/ten.txt"
}

# Helper: create a CRLF test file
make_crlf_file() {
  printf "alpha\r\nbeta\r\ngamma\r\ndelta\r\nepsilon\r\n" > "$TMPDIR/crlf.txt"
}

test_report_offset_header() {
  # -n 5 --report-offset → first line must be @WINTAIL:<filesize>
  make_test_file
  output=$("$TAIL_BIN" -n 5 --report-offset "$TMPDIR/ten.txt")
  first_line=$(echo "$output" | head -1)
  echo "$first_line" | grep -qE '^@WINTAIL:[0-9]+$'
}

test_report_offset_content() {
  # Content after header should be the last 5 lines (with trailing \n preserved)
  make_test_file
  output=$("$TAIL_BIN" -n 5 --report-offset "$TMPDIR/ten.txt")
  # Skip first line (header), get rest
  content=$(echo "$output" | tail -n +2)
  expected=$(printf "line6\nline7\nline8\nline9\nline10")
  [ "$content" = "$expected" ]
}

test_report_offset_filesize() {
  # @WINTAIL: value must equal actual file size (wc -c)
  make_test_file
  actual_size=$(wc -c < "$TMPDIR/ten.txt" | tr -d ' ')
  output=$("$TAIL_BIN" -n 5 --report-offset "$TMPDIR/ten.txt")
  first_line=$(echo "$output" | head -1)
  reported_size=$(echo "$first_line" | sed 's/@WINTAIL://')
  [ "$reported_size" = "$actual_size" ]
}

test_from_offset_full() {
  # --from-offset 0 → entire file content (raw)
  make_test_file
  output=$("$TAIL_BIN" --from-offset 0 --report-offset "$TMPDIR/ten.txt")
  # Skip header, get content
  content=$(echo "$output" | tail -n +2)
  expected=$(printf "line1\nline2\nline3\nline4\nline5\nline6\nline7\nline8\nline9\nline10")
  [ "$content" = "$expected" ]
}

test_from_offset_mid() {
  # --from-offset at middle of file → only latter half
  make_test_file
  # line1\n = 6 bytes, line2\n = 6 bytes, ... line5\n = 6 bytes → offset 30 = start of line6
  output=$("$TAIL_BIN" --from-offset 30 --report-offset "$TMPDIR/ten.txt")
  content=$(echo "$output" | tail -n +2)
  expected=$(printf "line6\nline7\nline8\nline9\nline10")
  [ "$content" = "$expected" ]
}

test_from_offset_empty() {
  # --from-offset at exact EOF → header only, no content
  make_test_file
  filesize=$(wc -c < "$TMPDIR/ten.txt" | tr -d ' ')
  output=$("$TAIL_BIN" --from-offset "$filesize" --report-offset "$TMPDIR/ten.txt")
  # Should be just the header line
  line_count=$(echo "$output" | wc -l | tr -d ' ')
  first_line=$(echo "$output" | head -1)
  echo "$first_line" | grep -qE '^@WINTAIL:[0-9]+$'
  [ "$line_count" = "1" ]
}

test_from_offset_rotation() {
  # --from-offset beyond file size → exit 2
  make_test_file
  filesize=$(wc -c < "$TMPDIR/ten.txt" | tr -d ' ')
  beyond=$((filesize + 100))
  rc=0
  "$TAIL_BIN" --from-offset "$beyond" --report-offset "$TMPDIR/ten.txt" 2>/dev/null || rc=$?
  [ "$rc" = "2" ]
}

test_from_offset_crlf() {
  # CRLF file + offset → raw bytes preserved (including \r)
  make_crlf_file
  # "alpha\r\n" = 7 bytes, "beta\r\n" = 6 bytes → offset 13 = start of "gamma\r\n"
  raw=$("$TAIL_BIN" --from-offset 13 --report-offset "$TMPDIR/crlf.txt" | tail -n +2)
  # Output should contain \r (check with od or grep)
  echo "$raw" | od -c | grep -q '\\r'
}

test_mutual_exclusive() {
  # -n AND --from-offset together → exit 1
  make_test_file
  rc=0
  "$TAIL_BIN" -n 5 --from-offset 0 --report-offset "$TMPDIR/ten.txt" 2>/dev/null || rc=$?
  [ "$rc" = "1" ]
}

test_legacy_unchanged() {
  # Existing -n 5 <file> (no new flags) → 100% same behavior as before
  make_test_file
  result=$("$TAIL_BIN" -n 5 "$TMPDIR/ten.txt")
  expected=$(printf "line6\nline7\nline8\nline9\nline10")
  [ "$result" = "$expected" ]
}

# Run specific test or all
if [ -n "$1" ]; then
  "$1"
else
  test_report_offset_header
  test_report_offset_content
  test_report_offset_filesize
  test_from_offset_full
  test_from_offset_mid
  test_from_offset_empty
  test_from_offset_rotation
  test_from_offset_crlf
  test_mutual_exclusive
  test_legacy_unchanged
fi
