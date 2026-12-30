# Tries each part of the recording and keeps a picture after it. No step stops the test.
mkdir -p out
N=0
begin=$SECONDS
limit() { perl -e 'alarm shift; exec @ARGV' "$@"; }
note() { echo "[$((SECONDS - begin))s] $*"; }
shot() { N=$((N + 1)); f=$(printf 'out/%02d-%s.png' $N "$1"); limit 15 screencapture -x "$f"; note "picture $f exit $? $(sips -g pixelWidth -g pixelHeight "$f" 2>/dev/null | awk '/pixel/{printf "%s ", $2}')"; }
ui() { limit 20 osascript -e "$1" 2>&1; }
keys() { ui "tell application \"System Events\" to keystroke \"$1\""; }
code() { ui "tell application \"System Events\" to key code $1"; }

note "== the computer"
sw_vers; uname -m; whoami; spctl --status; csrutil status
system_profiler SPDisplaysDataType | grep -i -E 'resolution|looks|display type|metal' 
defaults read /Library/Preferences/com.apple.loginwindow autoLoginUser 2>&1
ui 'tell application "System Events" to get name of every process whose background only is false'

note "== pictures and video"
shot first
limit 25 screencapture -x -v -V 4 out/movie.mov; note "movie exit $?"; ls -la out/movie.mov

note "== tools"
brew install --quiet cliclick displayplacer 2>&1 | tail -3
displayplacer list 2>&1 | grep -E 'Resolution|res:|mode' | head -40
cliclick m:600,400 p 2>&1

note "== open the terminal as a person does"
ui 'tell application "System Events" to key code 49 using command down'; sleep 2
keys terminal; sleep 2; shot spotlight
code 36; sleep 4; shot terminal
ui 'tell application "System Events" to get {name, position, size} of window 1 of process "Terminal"'

note "== Homebrew in the terminal"
keys 'brew install --cask getpresswork/tap/presswork'; sleep 1; shot brew-typed; code 36
for i in $(seq 40); do sleep 3; [ -d /Applications/Presswork.app ] && break; [ $i = 6 ] && shot brew-running; done
sleep 4; shot brew-done; brew --version | head -1
if [ ! -d /Applications/Presswork.app ]; then
  note "Homebrew did not install it from the first command, so trust the cask and try again"
  ui 'tell application "System Events" to key code 8 using control down'
  keys 'brew trust --cask getpresswork/tap/presswork'; code 36; sleep 6; shot brew-trust
  keys 'brew install --cask getpresswork/tap/presswork'; code 36
  for i in $(seq 40); do sleep 3; [ -d /Applications/Presswork.app ] && break; done
  sleep 4; shot brew-second
fi
ls -d /Applications/Presswork.app; xattr -l /Applications/Presswork.app; codesign -dv /Applications/Presswork.app 2>&1 | grep -E 'Signature|Identifier|TeamId'
spctl --assess -vv /Applications/Presswork.app 2>&1

note "== the first start"
sudo dscl . -passwd /Users/runner demo; dscl . -authonly runner demo && note 'the password is set'
limit 20 open -a Presswork 2>&1; sleep 7; shot first-start
ui 'tell application "System Events" to get name of every process whose visible is true'
for p in CoreServicesUIAgent UserNotificationCenter; do note "$p"; ui "tell application \"System Events\" to tell process \"$p\" to get {role description, name, value} of every UI element of window 1"; done
ui 'tell application "System Events" to tell process "CoreServicesUIAgent" to click button "Done" of window 1'; sleep 2; shot after-done

note "== Open Anyway"
open 'x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension'; sleep 6; shot settings
ui 'tell application "System Events" to tell process "System Settings" to get {name, position, size} of window 1'
cat > find.applescript <<'A'
tell application "System Events" to tell process "System Settings"
  set frontmost to true
  set found to "none"
  repeat with e in (entire contents of window 1)
    try
      if role of e is "AXButton" and name of e contains "Open Anyway" then
        set found to e
        exit repeat
      end if
    end try
  end repeat
  if found is "none" then return "no button Open Anyway"
  try
    perform action "AXScrollToVisible" of found
  end try
  delay 1
  return position of found & size of found
end tell
A
place=$(limit 60 osascript find.applescript 2>&1); note "button: $place"; shot open-anyway
set -- $(echo "$place" | tr -d ' ' | tr ',' ' ')
if [ $# = 4 ]; then
  cliclick c:$(($1 + $3 / 2)),$(($2 + $4 / 2)); sleep 3; shot clicked
  ui 'tell application "System Events" to get name of every process whose visible is true'
  for p in CoreServicesUIAgent SecurityAgent; do note "$p"; ui "tell application \"System Events\" to tell process \"$p\" to get {role description, name} of every UI element of window 1"; done
  ui 'tell application "System Events" to tell process "CoreServicesUIAgent" to click button "Open Anyway" of window 1'; sleep 3; shot password
  keys demo; sleep 1; shot password-typed; code 36; sleep 8; shot presswork
  pgrep -lf Presswork.app
fi

note "== the disk image"
file=presswork-v1.0.0-alpha.5-aarch64-apple-darwin.dmg
limit 90 curl -fsSL -o ~/Downloads/$file https://github.com/getpresswork/presswork/releases/download/v1.0.0-alpha.5/$file; note "download $?"
xattr -w com.apple.quarantine "0081;$(printf %x $(date +%s));Safari;" ~/Downloads/$file
open ~/Downloads/$file; sleep 6; shot disk-image
ls -la /Volumes/Presswork*
ui 'tell application "System Events" to tell process "Finder" to get {name, position, size} of window 1'
note "== end"
