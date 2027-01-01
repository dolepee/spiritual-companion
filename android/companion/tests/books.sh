#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
apk=${1:?Supply the full 0.1 or 0.2 Test APK path}
mkdir -p build
out=$(mktemp -d build/printing.XXXXXXXX)
java -jar tools/ecj.jar -8 -proc:none -encoding UTF-8 -d "$out" tests/BookChecks.java src/dev/dolepee/spiritualcompanion/PrintedBook.java
for method in install picker; do
 java -cp "$out" dev.dolepee.spiritualcompanion.BookChecks "$out/$method" "$apk" "$method"
done
