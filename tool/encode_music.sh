#!/bin/sh
# Shrinks the two music loops from WAV to AAC (macOS afconvert).
set -e
for m in music_menu music_game; do
  afconvert -f m4af -d aac -b 64000 "assets/audio/$m.wav" "assets/audio/$m.m4a"
  rm "assets/audio/$m.wav"
done
