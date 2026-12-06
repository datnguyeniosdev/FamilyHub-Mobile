#!/bin/sh
# Type-check the watch sources against the watchOS simulator SDK (no Xcode project needed).
set -e
cd "$(dirname "$0")"
SDK=$(xcrun --sdk watchsimulator --show-sdk-path)
T="-sdk $SDK -target arm64-apple-watchos10.0-simulator -swift-version 5 -typecheck -parse-as-library"
echo "== app target"
xcrun swiftc $T *.swift
echo "== widget target (-D WIDGET_EXTENSION)"
xcrun swiftc $T -D WIDGET_EXTENSION Complications.swift WatchState.swift Theme.swift Strings.swift
echo "OK: 0 errors"
