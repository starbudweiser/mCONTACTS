#!/bin/zsh
# Construit mCONTACTS.app, signée (Developer ID), puis l'installe dans ~/Applications/Applications Personnelles.
#   DEV=1        : édition « mCONTACTS DEV.app » (bundle id …dev, données à part) dans dev/work/build, non installée.
#   NO_INSTALL=1 : ne pas installer.   UNIVERSAL=1 : arm64 + x86_64 (publication).   VERSION=x.y.z : version.
# L'appli est mise à jour sur place : ce script ne supprime aucun fichier.
set -euo pipefail
cd "$(dirname "$0")"
SOCLE=/Volumes/SKYRIM/TOOLS/DESIGN/Socle/swift
TOOLS="/Volumes/OWC 6To/TAF/DEV/_TOOLS"
VERSION="${VERSION:-$( (git tag --list 'v[0-9]*' --sort=-v:refname 2>/dev/null || true) | head -1 | sed 's/^v//')}"
VERSION="${VERSION:-1.0.0}"
BUILD="$(git rev-list --count HEAD 2>/dev/null || echo 1)"
OUT=dev/work/build
OBJ="$OUT/objets"
if [ -n "${DEV:-}" ]; then NAME="mCONTACTS DEV"; ID="fr.stephan.mcontacts.dev"; OPT=(-Onone -g); else NAME="mCONTACTS"; ID="fr.stephan.mcontacts"; OPT=(-O); fi
APP="$OUT/$NAME.app"
DEST="${MCONTACTS_INSTALL_DIR:-$HOME/Applications/Applications Personnelles}"

# Fichiers communs, recopiés à chaque build
for f in Socle.swift InterfaceZoom.swift TitleBand.swift; do [ -f "$SOCLE/$f" ] && cp "$SOCLE/$f" "Sources/$f"; done
for f in Updater.swift UpdaterView.swift; do [ -f "$TOOLS/shared/$f" ] && cp "$TOOLS/shared/$f" "Sources/$f"; done
# Dépôt public : aucune mention personnelle dans les fichiers communs recopiés
sed -i '' -e "s/St[^ ]\{1,3\}phan/l'auteur/g" Sources/{Socle,InterfaceZoom,TitleBand,Updater,UpdaterView}.swift
[ -f assets/mCONTACTS.icns ] && [ -f assets/compile/Assets.car ] || ./assets/make_icon.sh

mkdir -p "$OBJ" "$APP/Contents/MacOS" "$APP/Contents/Resources"
ARCHS=(arm64); [ -n "${UNIVERSAL:-}" ] && ARCHS=(arm64 x86_64)
SLICES=()
for arch in $ARCHS; do
  swiftc $OPT -swift-version 5 -target $arch-apple-macos14.0 -o "$OBJ/mCONTACTS-$arch" Sources/*.swift
  SLICES+=("$OBJ/mCONTACTS-$arch")
done
lipo -create $SLICES -output "$APP/Contents/MacOS/mCONTACTS"

sed -e "s/__ID__/$ID/g" -e "s/__NAME__/$NAME/g" -e "s/__VERSION__/$VERSION/g" -e "s/__BUILD__/$BUILD/g" Resources/Info.plist > "$APP/Contents/Info.plist"
cp assets/mCONTACTS.icns "$APP/Contents/Resources/AppIcon.icns"
cp assets/compile/Assets.car "$APP/Contents/Resources/"
cp -R Resources/fonts "$APP/Contents/Resources/"
for l in Resources/*.lproj; do cp -R "$l" "$APP/Contents/Resources/"; done
"$TOOLS/sign_app.sh" "$APP"
echo "OK : $APP"

if [ -z "${DEV:-}" ] && [ -z "${NO_INSTALL:-}" ]; then
  mkdir -p "$DEST"
  osascript -e "tell application id \"$ID\" to quit" 2>/dev/null || true
  ditto "$APP" "$DEST/$NAME.app"
  codesign --verify --strict "$DEST/$NAME.app"
  echo "Installée : $DEST/$NAME.app"
fi
