#!/bin/zsh
# Double-click to open the virtual Android phone with Book Shelf on it.
cd "${0:A:h}"
SETUP=/Volumes/mac_data/andriod_sdk/env.sh
if [[ ! -f $SETUP ]]; then
  echo "Connect the mac_data drive first, then try again."
  exit 1
fi
source $SETUP

if ! adb devices | grep -q '^emulator-.*device$'; then
  echo "Starting the virtual phone. This can take a minute..."
  nohup emulator -avd bookshelf -no-snapshot -no-metrics \
    > $ANDROID_USER_HOME/emulator.log 2>&1 &!
fi

for i in {1..90}; do
  [[ "$(adb -e shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" == 1 ]] && break
  sleep 2
done
if [[ "$(adb -e shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" != 1 ]]; then
  echo "The virtual phone did not start. Details: $ANDROID_USER_HOME/emulator.log"
  exit 1
fi

APK=(book-shelf-*.apk(NOn))
if (( $#APK )); then
  echo "Installing ${APK[1]}..."
  adb -e install -r "${APK[1]}"
fi

# Books placed in sample_books are copied to the phone's Downloads folder.
for pdf in sample_books/*.pdf(N); do
  adb -e push "$pdf" /sdcard/Download/ > /dev/null && echo "Copied ${pdf:t}"
done

adb -e shell am start -n dev.bookshelf.book_shelf/.MainActivity > /dev/null
echo "Ready. You can close this Terminal window."
