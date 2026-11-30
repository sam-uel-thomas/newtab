#!/bin/bash
# macOS setup — run from this folder:  bash install.sh   (asks for your password to write into Firefox.app)
# Quit Firefox (⌘Q) first. Re-run after a Firefox update if the new tab page disappears.
set -e
REPO="$(cd "$(dirname "$0")" && pwd)"
# percent-encode a path, byte by byte, with nothing a fresh Mac doesn't have
encode() {
  for h in $(printf %s "$1" | od -An -v -tx1 | tr a-f A-F); do
    case $h in
      2[DEF]|3[0-9]|4[1-9A-F]|5[0-9A]|5F|6[1-9A-F]|7[0-9A]|7E) printf "\x$h" ;;
      *) printf '%%%s' "$h" ;;
    esac
  done
}
URL="file://$(encode "$REPO/index.html")"
FF="/Applications/Firefox.app/Contents/Resources"
DATA="$HOME/Library/Application Support/Firefox"

# the profile Firefox actually opens: the Default= line under [Install...] in profiles.ini
# (with Developer Edition or Nightly installed too, prefer the ordinary release profile)
PROFILE=""
if [ -f "$DATA/profiles.ini" ]; then
  PROFILES="$(tr -d '\r' < "$DATA/profiles.ini" | awk '/^\[/ { s = $0 } s ~ /^\[Install/ && /^Default=/ { print substr($0, 9) }')"
  PROFILE="$(printf '%s\n' "$PROFILES" | grep 'default-release' | head -1 || true)"
  [ -n "$PROFILE" ] || PROFILE="$(printf '%s\n' "$PROFILES" | head -1)"
  case "$PROFILE" in ""|/*) ;; *) PROFILE="$DATA/$PROFILE" ;; esac
fi
[ -d "$PROFILE" ] || PROFILE="$(ls -dt "$DATA"/Profiles/*.default-release* 2>/dev/null | head -1)"

[ -d "$FF" ] || { echo "Firefox not found at /Applications/Firefox.app"; exit 1; }
[ -n "$PROFILE" ] || { echo "No Firefox profile found — open Firefox once, then re-run."; exit 1; }

echo "New tab page: $URL"
echo "Profile:      $PROFILE"

# 1. autoconfig (new tab + homepage + focus fix)
sudo mkdir -p "$FF/defaults/pref"
sudo install -m 644 "$REPO/firefox/autoconfig.js" "$FF/defaults/pref/autoconfig.js"   # Firefox must be able to read it
sed "s#__NEWTAB_URL__#$URL#" "$REPO/firefox/autoconfig.cfg" | sudo tee "$FF/autoconfig.cfg" > /dev/null
sudo chmod 644 "$FF/autoconfig.cfg"

# 2. toolbar styling — linked, so `git pull` updates it too (skipped if you left it out in the builder)
if [ -f "$REPO/firefox/userChrome.css" ]; then
  mkdir -p "$PROFILE/chrome"
  CHROME="$PROFILE/chrome/userChrome.css"
  # keep a copy of any userChrome.css of your own
  if [ -f "$CHROME" ] && ! grep -qF "Firefox toolbar restyle" "$CHROME"; then
    cp "$CHROME" "$PROFILE/chrome/userChrome.before-newtab.css"
  fi
  ln -sf "$REPO/firefox/userChrome.css" "$CHROME"
fi

# 3. preferences (only adds lines that aren't there yet)
touch "$PROFILE/user.js"
grep '^user_pref' "$REPO/firefox/user.js" | while read -r line; do
  grep -qF "$line" "$PROFILE/user.js" || echo "$line" >> "$PROFILE/user.js"
done

echo "Done — open Firefox."
