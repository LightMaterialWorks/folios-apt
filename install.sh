#!/bin/sh
# Connect a Folios guest to the signed Folios package repository and install
# the newest Folios from it. Run once on a guest made before the repository
# existed; newer disks are already connected. Afterwards, update from
# Software Updates in the System Folio, or with: sudo folios-update --install
#
#   sh install.sh [stable|developer]
set -eu
URL=https://lightmaterialworks.github.io/folios-apt
SUITE=${1:-stable}
case "$SUITE" in stable|developer) ;; *) echo "usage: install.sh [stable|developer]" >&2; exit 2 ;; esac
[ "$(id -u)" = 0 ] || { echo "Run as root (sudo sh install.sh)" >&2; exit 1; }
KEYRING=/usr/share/keyrings/folios-archive-keyring.gpg
python3 -c "import sys, urllib.request; open(sys.argv[2], 'wb').write(urllib.request.urlopen(sys.argv[1], timeout=60).read())" \
    "$URL/folios-archive-keyring.gpg" "$KEYRING.new"
chmod 0644 "$KEYRING.new" && mv "$KEYRING.new" "$KEYRING"
echo "deb [signed-by=$KEYRING] $URL $SUITE main" > /etc/apt/sources.list.d/folios.list
export DEBIAN_FRONTEND=noninteractive
apt-get -q update
# Save what is installed now, so Software Updates can roll back to it. Use the
# folios-update from the package being installed, since older disks may have
# one without --backup.
TMP=$(mktemp -d)
if (cd "$TMP" && apt-get -q download folios-preview >/dev/null && dpkg-deb -x folios-preview_*.deb x) \
        && [ -x "$TMP/x/usr/bin/folios-update" ]; then
    python3 -I "$TMP/x/usr/bin/folios-update" --backup || echo "No backup saved; Roll back won't be available until the next update."
fi
rm -rf "$TMP"
apt-get -q install -y -o Dpkg::Options::=--force-confnew folios-preview
systemctl daemon-reload 2>/dev/null || true
echo "Folios $(dpkg-query -W -f '${Version}' folios-preview) installed from $SUITE. Reboot to use it."
