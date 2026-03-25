#!/bin/bash
# Encoding tests for tail (UTF-8, Korean)
set -e

TAIL_BIN="${TAIL_BIN:-./build/tail}"
TMPDIR=$(mktemp -d)
trap "rm -rf $TMPDIR" EXIT

test_utf8() {
  # UTF-8 Korean log file
  cat > "$TMPDIR/korean.txt" << 'ENDOFFILE'
2024-01-01 10:00:00 [INFO] 서버 시작
2024-01-01 10:00:01 [INFO] 데이터베이스 연결 완료
2024-01-01 10:00:02 [INFO] 포트 8080 리스닝
2024-01-01 10:00:03 [WARN] 메모리 사용량 높음
2024-01-01 10:00:04 [ERROR] 파일 찾을 수 없음
ENDOFFILE
  result=$("$TAIL_BIN" -n 2 "$TMPDIR/korean.txt")
  echo "$result" | grep -q "메모리 사용량"
  echo "$result" | grep -q "파일 찾을 수 없음"
}

test_mixed() {
  # Mixed English + Korean
  cat > "$TMPDIR/mixed.txt" << 'ENDOFFILE'
INFO: Server started on port 8080
경고: 설정 파일이 없습니다
ERROR: Connection timeout (연결 시간 초과)
DEBUG: Processing request #12345
완료: 모든 작업이 성공적으로 끝났습니다
ENDOFFILE
  result=$("$TAIL_BIN" -n 3 "$TMPDIR/mixed.txt")
  echo "$result" | grep -q "Connection timeout"
  echo "$result" | grep -q "Processing request"
  echo "$result" | grep -q "모든 작업이 성공적으로"
}

test_long_korean() {
  # Long Korean line (1KB+)
  # Generate a line with repeated Korean text > 1KB
  long_line=$(python3 -c "print('가나다라마바사아자차카타파하' * 80)")
  printf "short line 1\nshort line 2\n%s\n" "$long_line" > "$TMPDIR/longline.txt"
  result=$("$TAIL_BIN" -n 1 "$TMPDIR/longline.txt")
  # Verify the long line is preserved (check length)
  result_len=${#result}
  [ "$result_len" -gt 1000 ]
}

# Run specific test or all
if [ -n "$1" ]; then
  "$1"
else
  test_utf8
  test_mixed
  test_long_korean
fi
