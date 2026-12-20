#!/bin/bash

ext=""

while getopts ":e:" opt; do
    case "$opt" in
        e) ext="${OPTARG#.}" ;;
        :) echo "Помилка: опція -$OPTARG потребує значення" >&2; exit 2 ;;
        *) echo "Використання: $0 [-e РОЗШИРЕННЯ] [ДИРЕКТОРІЯ]" >&2; exit 2 ;;
    esac
done
shift $((OPTIND - 1))

TARGET_DIR="${1:-/etc}"

if [ ! -d "$TARGET_DIR" ]; then
    echo "Помилка: директорія $TARGET_DIR не існує" >&2
    exit 1
fi

filter=()
[ -n "$ext" ] && filter=(-name "*.$ext")

count_items() {
    find "$TARGET_DIR" -mindepth 1 -maxdepth 1 -type "$1" "${@:2}" -printf '.' 2>/dev/null | wc -c
}

files=$(count_items f "${filter[@]}")
dirs=$(count_items d)
links=$(count_items l)

echo "Статистика директорії $TARGET_DIR:"
echo "  Директорії:            $dirs"
echo "  Символічні посилання:  $links"
if [ -n "$ext" ]; then
    echo "  Файли *.$ext:          $files"
else
    echo "  Звичайні файли:        $files"
fi

exit 0
