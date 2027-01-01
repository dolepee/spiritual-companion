#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"
mkdir -p .cache
fetch() {
  local path="$1" dest=".cache/${1##*/}"
  if [ ! -s "$dest" ]; then
    curl --retry 2 --max-time 100 -fsSL "https://repo.maven.apache.org/maven2/$path" -o "$dest.tmp"
    mv "$dest.tmp" "$dest"
  fi
}
fetch org/xerial/sqlite-jdbc/3.47.2.0/sqlite-jdbc-3.47.2.0.jar
fetch org/json/json/20240303/json-20240303.jar
fetch org/slf4j/slf4j-api/1.7.36/slf4j-api-1.7.36.jar
fetch org/slf4j/slf4j-nop/1.7.36/slf4j-nop-1.7.36.jar

use_or_fetch() {
  if [ -s "../tools/$1.jar" ]; then
    cp "../tools/$1.jar" ".cache/$1.jar"
  else
    fetch "$2"
    cp ".cache/${2##*/}" ".cache/$1.jar"
  fi
}
use_or_fetch ecj org/eclipse/jdt/ecj/3.40.0/ecj-3.40.0.jar
use_or_fetch adhan com/batoulapps/adhan/adhan/1.2.1/adhan-1.2.1.jar
