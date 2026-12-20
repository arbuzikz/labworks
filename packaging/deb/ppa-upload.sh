#!/bin/bash
set -euo pipefail

LP_USER=${1:?Вкажіть користувача Launchpad}
PPA=${2:-count-files}
REPO=$(cd "$(dirname "$0")/../.." && pwd)
SERIES=$(lsb_release -cs)
VERSION=$(sed -n 's/^VERSION="\(.*\)"/\1/p' "$REPO/count_files.sh")

for tool in gpg dput dpkg-buildpackage; do
    if ! command -v "$tool" > /dev/null; then
        echo "Встановіть інструменти: sudo apt install gnupg dput build-essential debhelper"
        exit 1
    fi
done

MAINTAINER=$(sed -n 's/^Maintainer: //p' "$REPO/packaging/deb/debian/control")
EMAIL=${MAINTAINER##*<}
EMAIL=${EMAIL%%>*}

if ! gpg --list-secret-keys "$EMAIL" > /dev/null 2>&1; then
    echo "== Створення GPG-ключа для $MAINTAINER"
    gpg --batch --pinentry-mode loopback --passphrase '' \
        --quick-gen-key "$MAINTAINER" rsa4096 default 2y
fi
FPR=$(gpg --with-colons --list-secret-keys "$EMAIL" | awk -F: '/^fpr:/ { print $10; exit }')
echo "== Відбиток ключа: $FPR"

gpg --keyserver hkps://keyserver.ubuntu.com --send-keys "$FPR"

echo
echo "Додайте ключ у Launchpad: https://launchpad.net/~$LP_USER/+editpgpkeys"
echo "  Fingerprint: $FPR"
echo "Launchpad надішле зашифрований лист на $EMAIL. Розшифруйте його:"
echo "  gpg --decrypt лист.txt"
echo "і відкрийте посилання з листа, щоб підтвердити ключ."
read -r -p "Коли ключ підтверджено, натисніть Enter... "

BUILD=$(mktemp -d)
SRC="$BUILD/count-files-$VERSION"
mkdir -p "$SRC"
cp "$REPO"/count_files.sh "$REPO"/count-files.conf "$REPO"/count_files.1 "$SRC/"
tar -czf "$BUILD/count-files_$VERSION.orig.tar.gz" -C "$BUILD" "count-files-$VERSION"
cp -r "$REPO/packaging/deb/debian" "$SRC/"

LAST=$(sed -n '1s/.*(\(.*\)).*/\1/p' "$SRC/debian/changelog")
PPA_VERSION="${LAST}ppa1"
{
    printf 'count-files (%s) %s; urgency=medium\n\n' "$PPA_VERSION" "$SERIES"
    printf '  * Upload to the Launchpad PPA for Ubuntu %s.\n\n' "$SERIES"
    printf ' -- %s  %s\n\n' "$MAINTAINER" "$(date -R)"
    cat "$SRC/debian/changelog"
} > "$BUILD/changelog"
mv "$BUILD/changelog" "$SRC/debian/changelog"

(cd "$SRC" && dpkg-buildpackage -S -sa -k"$FPR")

dput "ppa:$LP_USER/$PPA" "$BUILD/count-files_${PPA_VERSION}_source.changes"

echo
echo "Готово. Стан збірки: https://launchpad.net/~$LP_USER/+archive/ubuntu/$PPA/+packages"
echo "Після збірки (5-30 хв):"
echo "  sudo add-apt-repository ppa:$LP_USER/$PPA"
echo "  sudo apt install count-files && apt policy count-files"
