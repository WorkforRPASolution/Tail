# WinTail

Windows용 경량 `tail` 유틸리티 (C/MinGW).

## 목적
- PowerShell `Get-Content -Tail` 대체 (XP SP3 ~ Win11 호환)
- 10~50KB 정적 바이너리, DLL 의존 0
- UTF-8/CP949 바이트 레벨 처리 (`0x0A` 줄바꿈)

## 빌드

```bash
# macOS 네이티브 (테스트용)
make native

# Windows 크로스빌드 (MinGW)
make cross

# 정리
make clean
```

## 테스트

```bash
./tests/run_tests.sh
```

## 배포 경로
- Windows: `${EEG_BASE}/utils/tail.exe`
- Docker: `/app/ManagerAgent/utils/tail` (mock 스크립트)
