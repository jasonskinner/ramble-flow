#!/bin/sh
# Trims xcodebuild's noise; fails unless the run explicitly succeeded.
out=$(cat)
echo "$out" | grep -E "error:|^Test Case .*(failed|skipped)|^INTEGRATION|Executed [0-9]+ test|\*\* TEST" | awk '!seen[$0]++'
echo "$out" | grep -q "\*\* TEST SUCCEEDED \*\*"
