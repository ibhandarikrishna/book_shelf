#!/bin/sh
# Downloads the natural reading voice (about 85 MB) into assets/voice, where
# the build picks it up. It is too large to keep in git. Without it the app
# still builds, and reads with the phone's own voice.
#
# Supertonic 2 by Supertone Inc. The model's licence is assets/voice/LICENSE.
set -eu
cd "$(dirname "$0")/.."
NAME=sherpa-onnx-supertonic-tts-int8-2026-03-06
URL=https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/$NAME.tar.bz2
SHA=8c74359f63edd5045d47747f65331f0f6dbcbc91d7e898dd756d631295fe3259
OUT=assets/voice
FILES="duration_predictor.int8.onnx text_encoder.int8.onnx vector_estimator.int8.onnx vocoder.int8.onnx tts.json unicode_indexer.bin voice.bin"

complete=yes
for f in $FILES; do [ -s "$OUT/$f" ] || complete=no; done
if [ $complete = yes ]; then echo "The voice is already in $OUT."; exit 0; fi

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
curl -fL --retry 3 -o "$work/voice.tar.bz2" "$URL"
if command -v sha256sum > /dev/null; then sum=$(sha256sum "$work/voice.tar.bz2"); else sum=$(shasum -a 256 "$work/voice.tar.bz2"); fi
if [ "${sum%% *}" != "$SHA" ]; then echo "The download is damaged or was changed."; exit 1; fi
tar xjf "$work/voice.tar.bz2" -C "$work"
mkdir -p "$OUT"
for f in $FILES; do cp "$work/$NAME/$f" "$OUT/$f"; done
echo "The voice is ready in $OUT."
