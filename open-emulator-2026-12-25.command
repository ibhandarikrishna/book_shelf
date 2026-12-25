#!/bin/zsh
# Double-click to open the virtual Android phone with Book Shelf on it.
# open-samsung-tablet-2026-12-25.command runs this with "tablet" to open the
# virtual Galaxy Tab S7+ instead. Both can be open at the same time.
cd "${0:A:h}"
SETUP=/Volumes/mac_data/andriod_sdk/env.sh
if [[ ! -f $SETUP ]]; then
  echo "Connect the mac_data drive first, then try again."
  exit 1
fi
source $SETUP

case ${1:-phone} in
  phone) AVD=bookshelf NAME="virtual phone" ;;
  tablet) AVD=galaxy_tab_s7_plus NAME="virtual Samsung tablet" ;;
  *) echo "Unknown device: $1. Use phone or tablet."; exit 1 ;;
esac
LOG=$ANDROID_USER_HOME/emulator-$AVD.log

# Sets SERIAL to the adb name of the running emulator for $AVD.
find_serial() {
  local s
  for s in $(adb devices | awk '/^emulator-.*device$/ {print $1}'); do
    if [[ "$(adb -s $s emu avd name 2>/dev/null | head -1 | tr -d '\r')" == $AVD ]]; then
      SERIAL=$s
      return 0
    fi
  done
  return 1
}

booted() {
  find_serial &&
    [[ "$(adb -s $SERIAL shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" == 1 ]]
}

running() {
  pgrep -f "qemu-system.* -avd $AVD( |$)" > /dev/null
}

STARTED=
for i in {1..90}; do
  booted && break
  # An emulator that was still shutting down is started again once it is gone.
  if ! running; then
    [[ -n $STARTED ]] && break
    echo "Starting the $NAME. This can take a minute..."
    nohup emulator -avd $AVD -no-snapshot -no-metrics > $LOG 2>&1 &!
    STARTED=1
  fi
  sleep 2
done
if ! booted; then
  echo "The $NAME did not start. Details: $LOG"
  exit 1
fi

RELEASE_APK=build/app/outputs/flutter-apk/app-release.apk
if [[ -f $RELEASE_APK ]]; then
  echo "Copying ${RELEASE_APK} to the $NAME..."
  if ! adb -s $SERIAL push "$RELEASE_APK" /sdcard/Download/app-release.apk; then
    echo "Failed to copy the release APK to the $NAME."
    exit 1
  fi
  echo "Installing the release APK..."
  if ! adb -s $SERIAL install -r "$RELEASE_APK"; then
    echo "Failed to install the release APK."
    exit 1
  fi
else
  APK=(book-shelf-*.apk(NOn))
  if (( $#APK )); then
    echo "Installing ${APK[1]}..."
    adb -s $SERIAL install -r "${APK[1]}"
  fi
fi

# Books placed in sample_books are copied to the device's Downloads folder.
for pdf in sample_books/*.pdf(N); do
  adb -s $SERIAL push "$pdf" /sdcard/Download/ > /dev/null && echo "Copied ${pdf:t}"
done

adb -s $SERIAL shell am start -n dev.bookshelf.book_shelf/.MainActivity > /dev/null
echo "Ready. You can close this Terminal window."
