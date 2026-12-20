#!/bin/bash

recursive="no"
ext=""

while getopts ":re:" opt; do
    case "$opt" in
        r) recursive="yes" ;;
        e) ext="${OPTARG#.}" ;;
        :) echo "Помилка: опція -$OPTARG потребує значення" >&2; exit 2 ;;
        *) echo "Використання: $0 [-r] [-e РОЗШИРЕННЯ] [ДИРЕКТОРІЯ]" >&2; exit 2 ;;
    esac
done
shift $((OPTIND - 1))

TARGET_DIR="${1:-/etc}"

if [ ! -d "$TARGET_DIR" ]; then
    echo "Помилка: директорія $TARGET_DIR не існує" >&2
    exit 1
fi

depth=(-maxdepth 1)
[ "$recursive" = "yes" ] && depth=()

filter=()
[ -n "$ext" ] && filter=(-name "*.$ext")

count_items() {
    find "$TARGET_DIR" -mindepth 1 "${depth[@]}" -type "$1" "${@:2}" -printf '.' 2>/dev/null | wc -c
}

files=$(count_items f "${filter[@]}")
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

exit 0
