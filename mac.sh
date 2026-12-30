# Records one way to install Presswork ("brew" or "dmg") up to its first window.
# Keeps a picture after each step. No step stops the test.
way=$1
mkdir -p out
N=0
begin=$SECONDS
app=/Applications/Presswork.app
limit() { perl -e 'alarm shift; exec @ARGV' "$@"; }
note() { echo "[$((SECONDS - begin))s] $*"; }
shot() { N=$((N + 1)); f=$(printf 'out/%02d-%s.png' $N "$1"); limit 15 screencapture -x "$f"; note "picture $f exit $?"; }
ui() { limit 25 osascript -e "$1" 2>&1; }
keys() { ui "tell application \"System Events\" to keystroke \"$1\""; }
code() { ui "tell application \"System Events\" to key code $1"; }
windows() { ui 'tell application "System Events" to get name of every process whose visible is true'; for p in CoreServicesUIAgent SecurityAgent "System Settings" UserNotificationCenter; do echo "$p: $(ui "tell application \"System Events\" to tell process \"$p\" to get {role, name, description} of every UI element of window 1" | cut -c1-700)"; done; }

note "== prepare"
brew install --quiet cliclick displayplacer 2>&1 | tail -1
id=$(displayplacer list | sed -n 's/^Persistent screen id: //p' | head -1)
displayplacer "id:$id res:1920x1080 hz:60 color_depth:7 enabled:true scaling:off origin:(0,0) degree:0"; note "display exit $?"
sudo scutil --set HostName mac; sudo chsh -s /bin/zsh runner
sudo sysadminctl -addUser alex -fullName Alex -password demo -admin 2>&1 | tail -1
dscl . -authonly alex demo && note "the test user works"
sleep 2; shot desktop

if [ "$way" = brew ]; then
  note "== Homebrew"
  ui 'tell application "System Events" to key code 49 using command down'; sleep 2
  keys terminal; sleep 2; code 36; sleep 4; shot terminal
  keys 'brew install --cask getpresswork/tap/presswork'; code 36; sleep 20; shot trust-question
  keys y; code 36
  for i in $(seq 40); do sleep 2; [ -d $app ] && break; done
  sleep 6; shot installed
else
  note "== the disk image"
  open -a Safari https://getpresswork.github.io/presswork/guide/install.html; sleep 10; shot safari
  file=presswork-v1.0.0-alpha.5-aarch64-apple-darwin.dmg
  limit 90 curl -fsSL -o ~/Downloads/$file https://github.com/getpresswork/presswork/releases/download/v1.0.0-alpha.5/$file; note "download $?"
  xattr -w com.apple.quarantine "0081;$(printf %x $(date +%s));Safari;" ~/Downloads/$file
  open ~/Downloads/$file; sleep 7; shot disk-image
  at=$(ui 'tell application "System Events" to tell process "Finder" to get position of window 1' | tr -d ' '); x=${at%,*}; y=${at#*,}; note "window at $x $y"
  cliclick -e 60 m:$((x + 264)),$((y + 70)) w:400 dd:. w:300 dm:$((x + 200)),$((y + 72)) w:200 dm:$((x + 94)),$((y + 70)) w:500; shot dragging
  cliclick du:$((x + 94)),$((y + 70)); for i in $(seq 15); do sleep 2; [ -d $app ] && break; done
  sleep 4; shot copied
fi
ls -d $app; xattr -p com.apple.quarantine $app; codesign -dv $app 2>&1 | grep Signature

note "== the first start"
(open $app 2>&1; note "open exit $?") &
sleep 9; shot stopped; windows
ui 'tell application "System Events" to tell process "CoreServicesUIAgent" to click button "Done" of window 1'; sleep 2; shot after-done

note "== Open Anyway"
open 'x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension'; sleep 6
cat > find.applescript <<'A'
tell application "System Events" to tell process "System Settings"
  set frontmost to true
  set names to ""
  repeat with e in (entire contents of window 1)
    try
      if role of e is "AXScrollArea" then set value of scroll bar 1 of e to 1.0
    end try
  end repeat
  delay 1
  repeat with e in (entire contents of window 1)
    try
      if role of e is "AXButton" then
        set names to names & name of e & "; "
        if name of e contains "Open Anyway" then return (position of e) & (size of e)
      end if
    end try
  end repeat
  return "no button. Seen: " & names
end tell
A
place=$(limit 120 osascript find.applescript 2>&1); note "button: $place"; shot settings
set -- $(echo "$place" | tr -d ' ' | tr ',' ' ')
if [ $# = 4 ]; then
  cliclick m:$(($1 + $3 / 2)),$(($2 + $4 / 2)) w:300 c:.; sleep 4; shot asked-again; windows
  ui 'tell application "System Events" to tell process "CoreServicesUIAgent" to click button "Open Anyway" of window 1'; sleep 4; shot password; windows
  ui 'tell application "System Events" to keystroke "a" using command down'; keys alex; code 48; sleep 1; keys demo; sleep 1; shot password-typed
  code 36; sleep 12; shot presswork; windows
fi
pgrep -lf Presswork.app || note "Presswork does not run"
note "== end"
