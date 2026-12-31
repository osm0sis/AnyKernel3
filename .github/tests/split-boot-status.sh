#!/usr/bin/env bash
# Run: bash .github/tests/split-boot-status.sh
# Host-only test. Extract just split_boot; no Android setup or flash routines.
root="$(cd "$(dirname "$0")/../.." && pwd)"
function_text="$(awk '/^split_boot\(\) \{$/{inside=1} inside{print} inside && /^\}$/{exit}' "$root/tools/ak3-core.sh")"
[[ "$function_text" == split_boot* ]] || exit 2
eval "$function_text"
temp="$(mktemp -d)" || exit 2
trap 'rm -rf "$temp"' EXIT
dd() { return 0; } # Never access any block device.
abort() { printf '%s\n' "$*" >&2; exit 42; }
magiskboot() { printf 'mock unpack status %s\n' "$mock_status"; return "$mock_status"; }
pass=0
fail=0
for mock_status in 0 1 2 3 4 126 127 137 139; do
    mkdir -p "$temp/$mock_status/bin" "$temp/$mock_status/split"
    : > "$temp/$mock_status/dummy.img"
    (
        AKHOME="$temp/$mock_status"
        BIN="$AKHOME/bin"
        BLOCK="$AKHOME/dummy.img"
        BOOTIMG="$AKHOME/boot.img"
        SPLITIMG="$AKHOME/split"
        CUSTOMDD=
        split_boot
    ) > "$temp/$mock_status/output" 2>&1
    actual=$?
    # Status 2 is retained for older magiskboot builds (ChromeOS).
    case "$mock_status" in
      0|2|3) expected=0;;
      *) expected=42;;
    esac
    if [[ "$actual" == "$expected" ]]; then
        printf 'PASS: status %s -> %s\n' "$mock_status" "$actual"
        pass=$((pass+1))
    else
        printf 'FAIL: status %s -> %s, expected %s\n' "$mock_status" "$actual" "$expected"
        cat "$temp/$mock_status/output"
        fail=$((fail+1))
    fi
done
printf '%s passed, %s failed\n' "$pass" "$fail"
[[ "$fail" == 0 ]]
