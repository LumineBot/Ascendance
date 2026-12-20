#!/usr/bin/env bash
set -euo pipefail

archive=$1
git archive -o "$archive" HEAD -- natives reframework modinfo.ini ascendance_files.txt
unzip -tq "$archive"

{
  unzip -p "$archive" ascendance_files.txt | sed '/^#/d; s/^[* ] //'
  echo ascendance_files.txt
} | sort > "$RUNNER_TEMP/expected-files.txt"
unzip -Z1 "$archive" | sed '/\/$/d' | sort | diff -u "$RUNNER_TEMP/expected-files.txt" -
