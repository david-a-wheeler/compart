# Sourced by the harnesses agy, agy-gui, and agy-ide, which share each
# compartment's ~/.gemini, so a real login any of them left there is
# within reach of all three. Their logins must hold only nono's
# phantoms (see compartments.md, "Antigravity's login"). The files'
# format isn't documented, so we look for the start of a real Google
# access token (ya29.) or refresh token (1//0).
# shellcheck shell=sh
agy_gemini="$(state_path "$HOME/.gemini")"
# agy's, then the App's.
for agy_f in "$agy_gemini/antigravity-cli/antigravity-oauth-token-unified" \
  "$agy_gemini/antigravity-cli/antigravity-oauth-token-unified-session" \
  "$agy_gemini/jetski-standalone-oauth-token-unified"; do
  [ -f "$agy_f" ] && [ ! -L "$agy_f" ] || continue
  ! LC_ALL=C grep -a -q -E 'ya29\.|1//0' "$agy_f" ||
    die "$agy_f holds a real Google login, which agents could read. Delete it, remove Antigravity's access in your Google account's security settings (third-party connections), then sign in again in a compartment (see compartments.md, \"Antigravity's login\")."
done
