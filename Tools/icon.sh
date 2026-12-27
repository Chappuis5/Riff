#!/bin/bash
set -eu
mkdir -p .build/Riff.iconset
swift Tools/DrawIcon.swift
for size in 16 32 128 256 512; do
    cp ".build/Riff.iconset/icon_$((size*2))x$((size*2)).png" ".build/Riff.iconset/icon_${size}x${size}@2x.png"
done
rm .build/Riff.iconset/icon_{64x64,1024x1024}.png
iconutil -c icns .build/Riff.iconset -o Riff/Assets/Riff.icns
