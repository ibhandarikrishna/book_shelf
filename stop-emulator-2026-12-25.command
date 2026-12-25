#!/bin/zsh
# Double-click to turn off the virtual Android phone, the virtual Samsung tablet
# and the build tools that run from the external drive. It does not eject the
# drive; do that in Finder.
cd ~
DRIVE=/Volumes/mac_data
ADB=$DRIVE/andriod_sdk/sdk/platform-tools/adb
EMULATOR="^$DRIVE/.*/qemu-system"
HELPERS="^$DRIVE/.*/(netsimd|crashpad_handler)( |$)"
DAEMONS="$DRIVE/.*(GradleDaemon|KotlinCompileDaemon)"
BUILDS="$DRIVE/.*(GradleWrapperMain|flutter_tools\.snapshot.* (build|run|test|install|drive)( |$))"

stop() {
  echo "\n$1"
  exit 1
}

# Waits up to $2 seconds for every process matching $1 to exit.
gone() {
  for i in {1..$2}; do
    pgrep -f "$1" > /dev/null || return 0
    sleep 1
  done
  ! pgrep -f "$1" > /dev/null
}

if [[ -d $DRIVE ]] && pgrep -f "$BUILDS" > /dev/null; then
  stop "The app is being built, run or tested. Let it finish or stop it, then try again."
fi

if pgrep -f "$EMULATOR" > /dev/null; then
  echo "Turning off the virtual devices..."
  phones=($($ADB devices 2>/dev/null | awk '/^emulator-/ {print $1}'))
  for phone in $phones; do
    $ADB -s $phone shell reboot -p > /dev/null 2>&1 &!
  done
  if ! gone "$EMULATOR" 45; then
    kill $(pgrep -f "$EMULATOR")
    gone "$EMULATOR" 25 || stop "A virtual device did not turn off. Close its window, then try again."
  fi
fi
gone "$HELPERS" 10 || kill $(pgrep -f "$HELPERS")

# Build tools stay running after a build, and get stuck if the drive goes away.
if pgrep -f "$DAEMONS" > /dev/null; then
  echo "Stopping background build tools..."
  kill $(pgrep -f "$DAEMONS")
  if ! gone "$DAEMONS" 10; then
    kill -9 $(pgrep -f "$DAEMONS")
    gone "$DAEMONS" 5 || stop "The background build tools did not stop. Restart the Mac before unplugging."
  fi
fi

[[ -x $ADB ]] && $ADB kill-server 2>/dev/null

echo "\nThe virtual devices and build tools are off."
[[ -d $DRIVE ]] || exit 0

sleep 1
users=$(lsof -nP +c 0 -- $DRIVE 2>/dev/null | awk 'NR > 1 {print "  " $1 " (process " $2 ")"}' | sort -u)
if [[ -n $users ]]; then
  echo "These are still using the drive, so quit them before you eject it:\n$users"
else
  echo "You can now eject the drive in Finder, then unplug it."
fi
