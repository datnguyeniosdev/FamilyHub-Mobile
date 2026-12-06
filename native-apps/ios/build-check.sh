#!/bin/zsh
# Build and test the iOS app without trampling other builds: ./build-check.sh <name> [test]
# Uses its own DerivedData (build-<name>) and a lock around `xcodegen generate` (many people add files at once).
set -e
cd "$(dirname "$0")"
name=${1:?usage: build-check.sh <name> [test]}
lock=/tmp/fh-xcodegen.lock
until mkdir $lock 2>/dev/null; do sleep 1; done
trap 'rmdir $lock 2>/dev/null' EXIT
xcodegen generate >/dev/null
rmdir $lock; trap - EXIT
dest=${FH_SIM:-"id=F44E2DF2-63D1-4FA0-ACBD-B346D90C973D"}   # the one booted simulator; do not create more
action=build; [ "$2" = test ] && action=test
# One xcodebuild at a time on this machine: several in parallel exhausted the process table once.
block=/tmp/fh-build.lock
until mkdir $block 2>/dev/null; do sleep 2; done
trap 'rmdir $block 2>/dev/null' EXIT
xcodebuild -project FamilyHug.xcodeproj -scheme FamilyHug -destination "$dest" -derivedDataPath build-$name $action \
  -skipPackagePluginValidation ${FH_ONLY:+-only-testing:$FH_ONLY} 2>&1 | grep -E "error:|warning: unused|Test Case.*failed|Executed [0-9]+ tests|TEST (SUCCEEDED|FAILED)|BUILD (SUCCEEDED|FAILED)" | sort -u | head -40
