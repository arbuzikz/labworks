#!/bin/sh
set -eu

SRC=${SRC:-/jenkins_home}
DEST=${DEST:-/backups}
KEEP=${KEEP:-7}

name="jenkins_home_$(date +%Y-%m-%d_%H-%M).tar.gz"

umask 077

exclude=$(mktemp)
for dir in "$SRC"/plugins/*/; do
    [ -d "$dir" ] && echo "./plugins/$(basename "$dir")"
done > "$exclude"
tar -czf "$DEST/$name.part" -C "$SRC" -X "$exclude" \
    --exclude=./workspace \
    --exclude=./caches \
    --exclude=./war \
    --exclude=./.cache \
    .
rm -f "$exclude"
chown "$(stat -c %u:%g "$SRC")" "$DEST/$name.part"
mv "$DEST/$name.part" "$DEST/$name"
echo "$(date '+%Y-%m-%d %H:%M:%S') створено $name ($(du -h "$DEST/$name" | cut -f1))"

# shellcheck disable=SC2012
ls -1t "$DEST"/jenkins_home_*.tar.gz | tail -n +$((KEEP + 1)) | while read -r old; do
    rm -f "$old"
    echo "видалено старий архів $(basename "$old")"
done
