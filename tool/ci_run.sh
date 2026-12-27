#!/usr/bin/env bash
# Runs a command; on failure puts the important output in a GitHub annotation.
log=$(mktemp)
"$@" > "$log" 2>&1
code=$?
cat "$log"
if [ $code -ne 0 ]; then
  msg=$( { grep -nE "error|Error|warning •|FAILED|Exception|went wrong|Expected|Actual" "$log" | head -80; echo ----; tail -50 "$log"; } | head -c 30000)
  msg=${msg//'%'/'%25'}
  msg=${msg//$'\r'/''}
  msg=${msg//$'\n'/'%0A'}
  echo "::error title=$1 $2 $3::$msg"
fi
exit $code
