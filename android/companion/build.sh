#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
case "${1:-}" in
 ""|--compile-only|--unsigned) ;;
 *) echo "Usage: bash build.sh [--compile-only|--unsigned]" >&2; exit 2 ;;
esac
mkdir -p build
if [ -r ../../assets/adhkar_data.json ]; then
 sha256sum -c tests/original.sha256
 python -B assemble_content.py
else
 echo "Missing original assets. Build android/companion inside the complete repository." >&2
 exit 1
fi
work=$(mktemp -d build/rev.XXXXXXXX)
mkdir -p "$work"/{gen,classes}
bin=tools/android-15
sdk=tools/android-35/android.jar
"$bin/aapt2" compile --dir res -o "$work/res.zip"
"$bin/aapt2" link -o "$work/base.apk" -I "$sdk" --manifest AndroidManifest.xml --java "$work/gen" "$work/res.zip"
java -jar tools/ecj.jar -8 -encoding UTF-8 -proc:none -nowarn -cp "$sdk:tools/adhan.jar" -d "$work/classes" src "$work/gen"
"$bin/d8" --min-api 26 --lib "$sdk" --output "$work" $(find "$work/classes" -name '*.class') tools/adhan.jar
if [ "${1:-}" = "--compile-only" ]; then echo "Compiled $work"; exit 0; fi
python -B - "$work" <<'PY'
from pathlib import Path
import sys,zipfile,json,hashlib
w=Path(sys.argv[1])
assert len(Path('assets/printed.idx').read_text().splitlines())==604
assert all((Path('assets')/f).is_file() for f in ('index.html','content.js','meanings.js','study.js','arabic.ttf','amiri.ttf','mushaf.js','art.js','page-surahs.json'))
with zipfile.ZipFile(w/'base.apk','a') as z:
 z.write(w/'classes.dex','classes.dex',compress_type=zipfile.ZIP_DEFLATED)
 for p in sorted(Path('assets').glob('*')):
  if p.is_file():
   assert p.suffix in {'.txt','.html','.js','.ttf','.idx','.json'}
   z.write(p,compress_type=zipfile.ZIP_DEFLATED,compresslevel=9)
PY
"$bin/zipalign" -f 4 "$work/base.apk" "$work/aligned.apk"
if [ "${1:-}" = "--unsigned" ]; then
  cp "$work/aligned.apk" build/Spiritual-Companion-unsigned.apk
  python -B tests/verify_apk.py build/Spiritual-Companion-unsigned.apk
  echo "Unsigned build for inspection. Signing is required for installation."
  exit 0
fi
umask 077
# Keep both signing inputs outside this source module. Never generate a new key by accident.
: "${COMPANION_KEYSTORE_FILE:?Supply the path of the encrypted release key}"
: "${COMPANION_PASSWORD_FILE:?Supply the path of the separate recovery code file}"
for item in "$COMPANION_KEYSTORE_FILE" "$COMPANION_PASSWORD_FILE"; do
  [[ -f "$item" && -r "$item" ]] || { echo "A release signing file is unavailable." >&2; exit 1; }
  case "$(realpath "$item")" in "$PWD"/*) echo "Keep release files outside this module." >&2; exit 1;; esac
done
expected=fc7fe94f61757b73acbd21d24d3a22a7d2d935228138630735e5e1893ea8af44
actual=$(keytool -exportcert -alias companion -keystore "$COMPANION_KEYSTORE_FILE" -storetype PKCS12 -storepass:file "$COMPANION_PASSWORD_FILE" | sha256sum | cut -d ' ' -f1)
[[ "$actual" == "$expected" ]] || { echo "Unexpected update certificate." >&2; exit 1; }
out=Spiritual-Companion.apk
"$bin/apksigner" sign --ks "$COMPANION_KEYSTORE_FILE" --ks-key-alias companion --ks-pass "file:$COMPANION_PASSWORD_FILE" --v4-signing-enabled false --out "$work/$out" "$work/aligned.apk"
"$bin/apksigner" verify --verbose --print-certs "$work/$out"
"$bin/zipalign" -c 4 "$work/$out"
cp "$work/$out" "$out"
sha256sum "$out" > "$out.sha256"
cat "$out.sha256"
python -B tests/verify_apk.py "$out"

python -B tests/verify_identity.py "$out"
