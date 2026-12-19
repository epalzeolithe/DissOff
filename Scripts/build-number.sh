#!/bin/sh
# Numéro de build : entier qui augmente de 1 quand le code source a changé depuis le build précédent.
# Le compteur est conservé dans .build-number (empreinte des sources + numéro) et écrit dans le Info.plist du produit.
set -e

state="${PROJECT_DIR}/.build-number"
plist="${TARGET_BUILD_DIR}/${INFOPLIST_PATH}"

hash=$(cd "$PROJECT_DIR" && find DissOff DissOff.xcodeproj/project.pbxproj Scripts \
    -type f ! -name .DS_Store ! -name '*.xcuserstate' ! -path '*/xcuserdata/*' -print0 \
    | LC_ALL=C sort -z | xargs -0 shasum | shasum | cut -d' ' -f1)

last_hash=""
number=0
if [ -f "$state" ]; then
    read -r last_hash number < "$state" || true
fi

if [ "$hash" != "$last_hash" ]; then
    number=$((number + 1))
    echo "$hash $number" > "$state"
fi

/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $number" "$plist"

# Le plist a été modifié après la signature : on re-signe le bundle.
app="${TARGET_BUILD_DIR}/${WRAPPER_NAME}"
if [ -n "$EXPANDED_CODE_SIGN_IDENTITY" ]; then
    xattr -cr "$app" 2>/dev/null || true
    /usr/bin/codesign --force --sign "$EXPANDED_CODE_SIGN_IDENTITY" --preserve-metadata=identifier,entitlements,flags "$app"
fi
