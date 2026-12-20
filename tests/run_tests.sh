#!/bin/bash

CMD="${1:-./count_files.sh}"
passed=0
failed=0

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

mkdir -p "$TMP/data/sub/deep"
printf '1234567890' > "$TMP/data/a.txt"
printf '12345' > "$TMP/data/b.txt"
printf 'log' > "$TMP/data/c.log"
printf 'x' > "$TMP/data/file with spaces.txt"
ln -s a.txt "$TMP/data/link"
printf 'd' > "$TMP/data/sub/d.txt"
printf 'conf' > "$TMP/data/sub/e.conf"
printf 'f' > "$TMP/data/sub/deep/f.txt"

: > "$TMP/empty.conf"
export COUNT_FILES_CONF="$TMP/empty.conf"

check() {
    local name=$1 expected=$2 actual=$3
    if [ "$actual" = "$expected" ]; then
        echo "ok - $name"
        passed=$((passed + 1))
    else
        echo "FAIL - $name: очікувалось '$expected', отримано '$actual'"
        failed=$((failed + 1))
    fi
}

D="$TMP/data"

check "файли без піддиректорій" 4 "$($CMD -q "$D")"
check "файли рекурсивно" 7 "$($CMD -q -r "$D")"
check "фільтр за розширенням" 3 "$($CMD -q -e txt "$D")"
check "розширення з крапкою" 3 "$($CMD -q -e .txt "$D")"
check "розширення рекурсивно" 5 "$($CMD -q -r -e txt "$D")"
check "немає файлів з розширенням" 0 "$($CMD -q -e pdf "$D")"

out=$($CMD "$D")
check "кількість директорій" 1 "$(echo "$out" | awk -F: '/Директорії/ { gsub(/ /, "", $2); print $2 }')"
check "кількість посилань" 1 "$(echo "$out" | awk -F: '/посилання/ { gsub(/ /, "", $2); print $2 }')"
check "загальний розмір" "(19 байт)" "$(echo "$out" | grep -o '([0-9]* байт)')"

out=$($CMD -r -t 1 "$D")
last=$(echo "$out" | tail -n 1)
check "найбільший файл" "a.txt" "${last##*/}"

echo 'DEFAULT_DIR='"$D"'/sub' > "$TMP/test.conf"
echo 'RECURSIVE=yes' >> "$TMP/test.conf"
check "директорія та режим з конфігу" 3 "$(COUNT_FILES_CONF="$TMP/test.conf" $CMD -q)"

$CMD "$TMP/no-such-dir" >/dev/null 2>&1
check "код виходу для неіснуючої директорії" 1 "$?"
$CMD -t abc "$D" >/dev/null 2>&1
check "код виходу для неправильного -t" 2 "$?"
$CMD -V | grep -Eq '^count_files [0-9]+\.[0-9]+'
check "формат версії" 0 "$?"

echo "Пройдено: $passed, не пройдено: $failed"
[ "$failed" -eq 0 ]
