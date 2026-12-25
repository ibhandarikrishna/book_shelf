#!/bin/zsh
# Double-click to turn off only the virtual Samsung tablet. To turn everything
# off before unplugging the drive, use stop-emulator-2026-12-25.command.
ADB=/Volumes/mac_data/andriod_sdk/sdk/platform-tools/adb
AVD=galaxy_tab_s7_plus
TABLET="qemu-system.* -avd $AVD( |$)"

# Waits up to $1 seconds for the tablet to exit.
gone() {
  for i in {1..$1}; do
    pgrep -f "$TABLET" > /dev/null || return 0
    sleep 1
  done
  ! pgrep -f "$TABLET" > /dev/null
}

if ! pgrep -f "$TABLET" > /dev/null; then
  echo "The virtual Samsung tablet is already off."
  exit 0
fi

echo "Turning off the virtual Samsung tablet..."
for s in $($ADB devices 2>/dev/null | awk '/^emulator-/ {print $1}'); do
  if [[ "$($ADB -s $s emu avd name 2>/dev/null | head -1 | tr -d '\r')" == $AVD ]]; then
    $ADB -s $s shell reboot -p > /dev/null 2>&1 &!
  fi
done
if ! gone 45; then
  kill $(pgrep -f "$TABLET")
  if ! gone 25; then
    echo "The tablet did not turn off. Close its window, then try again."
    exit 1
  fi
fi
echo "The virtual Samsung tablet is off."
