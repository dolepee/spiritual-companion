#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
bash fetch-deps.sh
sha256sum --check dependencies.sha256
mkdir -p .work
out=$(mktemp -d "$PWD/.work/run-XXXXXXXX")
mkdir -p "$out"/{classes,db,native}
src=../src/dev/dolepee/spiritualcompanion
cp=.cache/adhan.jar:.cache/json-20240303.jar:.cache/slf4j-api-1.7.36.jar:.cache/slf4j-nop-1.7.36.jar:.cache/sqlite-jdbc-3.47.2.0.jar
java -jar .cache/ecj.jar -8 -proc:none -encoding UTF-8 -cp "$cp" -d "$out/classes" stubs "$src/WorshipClock.java" "$src/Times.java" "$src/Routine.java" "$src/PageSurahs.java" TimeChecks.java ReadingChecks.java PageSurahChecks.java
db="$out/db"
run() {
    java -Dtests.db="$db" -Dorg.sqlite.tmpdir="$out/native" -cp "$out/classes:$cp" "dev.dolepee.spiritualcompanion.$1" "${@:2}"
}
run PageSurahChecks
run TimeChecks

run ReadingChecks first
run ReadingChecks reopen
for mode in five finish travel corrections; do
    db="$out/$mode"
    mkdir -p "$db"
    run ReadingChecks "$mode"
done
