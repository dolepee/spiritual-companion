#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p tools
cd tools
fetch(){
 if [ ! -f "$2" ]; then
  curl --retry 2 -fsSL "$1" -o "$2.tmp"
  echo "$3  $2.tmp" | sha256sum -c -
  mv "$2.tmp" "$2"
 else
  echo "$3  $2" | sha256sum -c -
 fi
}
fetch https://dl.google.com/android/repository/build-tools_r35_linux.zip build-tools.zip bd3a4966912eb8b30ed0d00b0cda6b6543b949d5ffe00bea54c04c81e1561d88
fetch https://dl.google.com/android/repository/platform-35_r02.zip platform.zip 0988cacad01b38a18a47bac14a0695f246bc76c1b06c0eeb8eb0dc825ab0c8e0
fetch https://repo.maven.apache.org/maven2/com/batoulapps/adhan/adhan/1.2.1/adhan-1.2.1.jar adhan.jar eba99a3d6a3ab47cd6a622bdece60fff75aaf02f801b54bdb9d3b6edd867bdd8
fetch https://repo.maven.apache.org/maven2/org/eclipse/jdt/ecj/3.40.0/ecj-3.40.0.jar ecj.jar 05cc22a24e7982970f63a405fc6c820bc80b806f27f3c5a6236fc475f8f7152b
unzip -qn build-tools.zip
unzip -qn platform.zip
