"""Export the primary interface's own vector artwork as Android drawables.
The module carries these ready-made, so release builds do not require Chromium.
"""

import base64, os
from pathlib import Path
from playwright.sync_api import sync_playwright
from xml.etree.ElementTree import fromstring
from xml.sax.saxutils import escape

root = Path(__file__).resolve().parents[1]
drawing = (root / "assets" / "art.js").read_text(encoding="utf-8")
icons = [
    "home",
    "mosque",
    "book",
    "beads",
    "settings",
    "bell",
    "back",
    "right",
    "check",
    "undo",
    "compass",
    "timer",
    "stats",
    "search",
]
with sync_playwright() as pw:
    browser = pw.chromium.launch(
        executable_path=os.environ.get("CHROMIUM") or None,
        args=["--disable-gpu", "--no-sandbox", "--disable-dev-shm-usage"],
    )
    page = browser.new_page(offline=True)
    page.add_script_tag(content=drawing)
    visual = page.evaluate(
        """async iconNames=>{
      const files={};
      async function raster(name,svg,w,h,q){
        const image=new Image();
        image.src='data:image/svg+xml;charset=UTF-8,'+encodeURIComponent(svg.replace('<svg ','<svg xmlns="http://www.w3.org/2000/svg" width="'+w+'" height="'+h+'" '));
        await image.decode();
        const canvas=document.createElement('canvas');canvas.width=w;canvas.height=h;
        canvas.getContext('2d').drawImage(image,0,0,w,h);
        files[name]=canvas.toDataURL('image/webp',q).split(',')[1];
      }
      await raster('companion_dawn',art(false),960,607,.87);
      await raster('companion_dusk',art(true),960,607,.87);
      await raster('companion_quran',book(),198,229,.94);
      await raster('companion_day',mini(0),144,144,.95);
      await raster('companion_night',mini(1),144,144,.95);
      await raster('companion_rose','<svg viewBox="0 0 44 44">'+rose(22,22,20,'#fdd78a')+'</svg>',96,96,.98);
      return {files,icons:Object.fromEntries(iconNames.map(name=>[name,ic(name)]))}
    }""",
        icons,
    )
    browser.close()
folder = root / "res" / "drawable-nodpi"
folder.mkdir(exist_ok=True)
for name, data in visual["files"].items():
    payload = base64.b64decode(data)
    assert payload[8:12] == b"WEBP"
    (folder / (name + ".webp")).write_bytes(payload)
    print(name, len(payload))
for name, svg in visual["icons"].items():
    doc = fromstring(svg)
    dim = 22
    xml = [
        '<vector xmlns:android="http://schemas.android.com/apk/res/android" android:width="22dp" android:height="22dp" android:viewportWidth="24" android:viewportHeight="24">'
    ]
    for element in doc:
        width = element.attrib.get("stroke-width", "1.65")
        if element.tag == "circle":
            angle, cx, cy = element.attrib["transform"][7:-1].split()
            xml.append(
                f'  <group android:rotation="{angle}" android:pivotX="{cx}" android:pivotY="{cy}">'
            )
            x, y, r = [float(element.attrib[k]) for k in ("cx", "cy", "r")]
            path = f"M{x - r} {y}a{r} {r} 0 1 0 {r * 2} 0a{r} {r} 0 1 0 -{r * 2} 0"
        else:
            path = element.attrib["d"]
        assert "undefined" not in path
        xml.append(
            f'    <path android:strokeWidth="{width}" android:strokeColor="#115747" android:strokeLineCap="round" android:strokeLineJoin="round" android:pathData="{escape(path)}"/>'
        )
        if element.tag == "circle":
            xml.append("  </group>")
    xml.append("</vector>")
    (root / "res" / "drawable" / ("tab_" + name + ".xml")).write_text(
        "\n".join(xml) + "\n", encoding="utf-8"
    )
print("Vector icons", len(icons))
