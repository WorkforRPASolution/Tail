#!/bin/bash
# WinTail Test Runner
set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
TAIL_BIN="$PROJECT_DIR/build/tail"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

PASS=0
FAIL=0
TOTAL=0

run_test() {
  local name="$1"
  local script="$2"
  TOTAL=$((TOTAL + 1))
  printf "  %-50s " "$name"
  if TAIL_BIN="$TAIL_BIN" bash $script > /dev/null 2>&1; then
    echo -e "${GREEN}PASS${NC}"
    PASS=$((PASS + 1))
  else
    echo -e "${RED}FAIL${NC}"
    FAIL=$((FAIL + 1))
  fi
}

# Check binary exists
if [ ! -x "$TAIL_BIN" ]; then
  echo -e "${YELLOW}Building tail binary...${NC}"
  (cd "$PROJECT_DIR" && make native 2>&1) || true
  if [ ! -x "$TAIL_BIN" ]; then
    echo -e "${RED}ERROR: Cannot build $TAIL_BIN${NC}"
    exit 1
  fi
fi

echo ""
echo "=== WinTail Test Suite ==="
echo "Binary: $TAIL_BIN"
echo ""

echo "--- Basic Tests ---"
run_test "tail -n 5 from 10-line file" "$SCRIPT_DIR/test_basic.sh test_tail_5"
run_test "tail -n 10 from 3-line file (fewer lines)" "$SCRIPT_DIR/test_basic.sh test_fewer_lines"
run_test "tail empty file" "$SCRIPT_DIR/test_basic.sh test_empty"
run_test "file not found → exit 1" "$SCRIPT_DIR/test_basic.sh test_not_found"
run_test "no arguments → usage, exit 1" "$SCRIPT_DIR/test_basic.sh test_no_args"
run_test "tail -n 1 (single line)" "$SCRIPT_DIR/test_basic.sh test_single_line"
run_test "file without trailing newline" "$SCRIPT_DIR/test_basic.sh test_no_trailing_newline"

echo ""
echo "--- Large File Tests ---"
run_test "10MB file: tail -n 50 correct output" "$SCRIPT_DIR/test_large.sh test_large_correct"
run_test "10MB file: execution under 1 second" "$SCRIPT_DIR/test_large.sh test_large_speed"
run_test "10MB file: matches system tail" "$SCRIPT_DIR/test_large.sh test_large_diff"

echo ""
echo "--- Offset Mode Tests ---"
run_test "report-offset header present"     "$SCRIPT_DIR/test_offset.sh test_report_offset_header"
run_test "report-offset content correct"    "$SCRIPT_DIR/test_offset.sh test_report_offset_content"
run_test "report-offset filesize matches"   "$SCRIPT_DIR/test_offset.sh test_report_offset_filesize"
run_test "from-offset 0 → full file"        "$SCRIPT_DIR/test_offset.sh test_from_offset_full"
run_test "from-offset mid-file"             "$SCRIPT_DIR/test_offset.sh test_from_offset_mid"
run_test "from-offset at EOF → empty"       "$SCRIPT_DIR/test_offset.sh test_from_offset_empty"
run_test "from-offset past EOF → exit 2"    "$SCRIPT_DIR/test_offset.sh test_from_offset_rotation"
run_test "from-offset CRLF raw bytes"       "$SCRIPT_DIR/test_offset.sh test_from_offset_crlf"
run_test "-n + --from-offset → exit 1"      "$SCRIPT_DIR/test_offset.sh test_mutual_exclusive"
run_test "legacy -n mode unchanged"         "$SCRIPT_DIR/test_offset.sh test_legacy_unchanged"

echo ""
echo "--- Encoding Tests ---"
run_test "UTF-8 Korean preserved" "$SCRIPT_DIR/test_encoding.sh test_utf8"
run_test "Mixed English+Korean" "$SCRIPT_DIR/test_encoding.sh test_mixed"
run_test "Long Korean line (1KB+)" "$SCRIPT_DIR/test_encoding.sh test_long_korean"

echo ""
echo "=== Results: $PASS/$TOTAL passed, $FAIL failed ==="

if [ $FAIL -gt 0 ]; then
  exit 1
fi
