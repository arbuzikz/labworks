#!/bin/bash

VERSION="2.0"
CONFIG_FILE="${COUNT_FILES_CONF:-/etc/count-files.conf}"

DEFAULT_DIR="/etc"
RECURSIVE="no"
TOP=0

if [ -r "$CONFIG_FILE" ]; then
    # shellcheck source=/dev/null
    . "$CONFIG_FILE"
fi

usage() {
    cat <<EOF
Використання: count_files [-r] [-e РОЗШИРЕННЯ] [-t N] [-q] [-V] [-h] [ДИРЕКТОРІЯ]

  ДИРЕКТОРІЯ  директорія для аналізу (за замовчуванням $DEFAULT_DIR)
  -r          рекурсивний підрахунок у всіх піддиректоріях
  -e РОЗШ     рахувати тільки файли з розширенням РОЗШ (без крапки)
  -t N        показати N найбільших файлів
  -q          вивести тільки кількість файлів
  -V          показати версію
  -h          показати цю довідку

Конфігураційний файл: $CONFIG_FILE
EOF
}

recursive="$RECURSIVE"
top="$TOP"
ext=""
quiet=0

while getopts ":re:t:qVh" opt; do
    case "$opt" in
        r) recursive="yes" ;;
        e) ext="${OPTARG#.}" ;;
        t) top="$OPTARG" ;;
        q) quiet=1 ;;
        V) echo "count_files $VERSION"; exit 0 ;;
        h) usage; exit 0 ;;
        :) echo "Помилка: опція -$OPTARG потребує значення" >&2; exit 2 ;;
        *) echo "Помилка: невідома опція -$OPTARG (див. count_files -h)" >&2; exit 2 ;;
    esac
done
shift $((OPTIND - 1))

TARGET_DIR="${1:-$DEFAULT_DIR}"

if [ ! -d "$TARGET_DIR" ]; then
    echo "Помилка: директорія $TARGET_DIR не існує" >&2
    exit 1
fi

case "$top" in
    ''|*[!0-9]*) echo "Помилка: після -t має бути число" >&2; exit 2 ;;
esac

depth=(-maxdepth 1)
[ "$recursive" = "yes" ] && depth=()

filter=()
[ -n "$ext" ] && filter=(-name "*.$ext")

count_items() {
    find "$TARGET_DIR" -mindepth 1 "${depth[@]}" -type "$1" "${@:2}" -printf '.' 2>/dev/null | wc -c
}

files=$(count_items f "${filter[@]}")

if [ "$quiet" -eq 1 ]; then
    echo "$files"
    exit 0
fi

dirs=$(count_items d)
links=$(count_items l)
total=$(find "$TARGET_DIR" -mindepth 1 "${depth[@]}" -type f "${filter[@]}" -printf '%s\n' 2>/dev/null |
    awk '{ sum += $1 } END { printf "%d\n", sum }')

if [ "$recursive" = "yes" ]; then
    mode="рекурсивно"
else
    mode="без піддиректорій"
fi

echo "Статистика директорії $TARGET_DIR ($mode):"
echo "  Директорії:            $dirs"
echo "  Символічні посилання:  $links"
if [ -n "$ext" ]; then
    echo "  Файли *.$ext:          $files"
else
    echo "  Звичайні файли:        $files"
fi
echo "  Загальний розмір:      $(numfmt --to=iec "$total") ($total байт)"

if [ "$top" -gt 0 ] && [ "$files" -gt 0 ]; then
    echo "Найбільші файли:"
    find "$TARGET_DIR" -mindepth 1 "${depth[@]}" -type f "${filter[@]}" -printf '%s\t%p\n' 2>/dev/null |
        sort -nr | head -n "$top" |
        numfmt --to=iec --field=1 -d $'\t' --padding=6 |
        sed 's/^/  /'
fi

exit 0
