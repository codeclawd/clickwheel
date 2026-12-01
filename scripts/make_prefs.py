#!/usr/bin/env python3
"""Write the phone-side plists for direction B into build/phone/, starting from the backed-up originals.

- SnowBoard: Clickwheel.theme active, no corner mask, no touch overlays, labels hidden.
- Atria: one left column of word icons (frame 112pt), no dock, no dots, no badges, App Library on.
- IconState: page 1 = the six words from the approved mockup; every other app follows in pages of six
  (Utilities folder flattened so no folder icon shows). Nothing is removed.
Layout numbers are first guesses and get tuned against real screenshots.
"""
import json, pathlib, plistlib, sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
BK = ROOT / "device/backup/backup-2026-11-03-clickwheel"
OUT = ROOT / "build/phone"
OUT.mkdir(parents=True, exist_ok=True)
L = json.loads((ROOT / "scripts/layout.json").read_text())

sb = plistlib.load(open(BK / "Preferences/com.spark.snowboardprefs.plist", "rb"))
sb.update({"Enabled": True, "ActiveMenuItems": ["/Library/Themes/Clickwheel.theme"],
           "CustomCornerRadiusEnabled": True, "ForceCustomCornerRadius": True, "CustomCornerRadius": 0.0,
           "HideIconOverlays": True, "HideLabels": True, "HideLabelDots": True, "HidePopUp": True,
           "CustomIconSizeEnabled": False})
plistlib.dump(sb, open(OUT / "com.spark.snowboardprefs.plist", "wb"))

at = plistlib.load(open(BK / "Preferences/me.lau.AtriaPrefs.plist", "rb"))
at.update({"enabled": True, "layoutEnabled": True, "disableDock": True, "hideLabels": True,
           "hideLabelsFolders": True, "hideLabelsAppLibrary": False, "hidePageDots": True, "hideBadges": True,
           "hideFolderIconBG": True, "enableAppLibrary": True, "showWelcome": False, "showPageLabels": False,
           "showBackground": False, "showTooltips": False, "saveState": True,
           "hs_columns": 1, "hs_rows": L["rows"], "hs_iconScale": L["frame"] / 60.0,
           "hs_inset_left": float(L["inset_left"]), "hs_inset_right": float(L["inset_right"]),
           "hs_inset_top": float(L["inset_top"]), "hs_inset_bottom": float(L["inset_bottom"]),
           "hs_spacing_x": 0.0, "hs_spacing_y": float(L["spacing_y"]),
           "hs_offset_left": 0.0, "hs_offset_top": 0.0})
plistlib.dump(at, open(OUT / "me.lau.AtriaPrefs.plist", "wb"))

st = plistlib.load(open(BK / "SpringBoard/IconState.plist", "rb"))
apps = []
for x in st["buttonBar"] + [i for p in st["iconLists"] for i in p]:
    if isinstance(x, str):
        apps.append(x)
    else:
        apps += [i for lst in x.get("iconLists", []) for i in lst if isinstance(i, str)]
page1 = ["com.ak.clickwheel", "com.apple.podcasts", "com.apple.mobileslideshow", "com.apple.camera",
         "com.apple.MobileSMS", "com.apple.Preferences"]
# Clickwheel (tapedeck player) is installed after the backup, so it isn't in the backed-up layout yet.
if "com.ak.clickwheel" not in apps:
    apps.append("com.ak.clickwheel")
missing = [a for a in page1 if a not in apps]
if missing:
    sys.exit(f"page-1 apps not installed: {missing}")
rest = [a for a in apps if a not in page1]
pages = [page1] + [rest[i:i + 6] for i in range(0, len(rest), 6)]
new = dict(st)
new["buttonBar"] = []
new["iconLists"] = pages
plistlib.dump(new, open(OUT / "IconState.plist", "wb"))
total = sum(len(p) for p in pages)
assert total == len(set(apps)) == len(apps), (total, len(apps))
print(f"{len(apps)} apps kept, {len(pages)} pages, page 1 = {page1}")

# Reduce Motion: replaces the unlock zoom with a crossfade. Measured on the SE 2026-11-03: with the one-column
# word layout the zoom hid the words for ~0.75s after unlock; with Reduce Motion they are there in the first frame.
acc = plistlib.load(open(BK / "Preferences/com.apple.Accessibility.plist", "rb"))
acc["ReduceMotionEnabled"] = True
plistlib.dump(acc, open(OUT / "com.apple.Accessibility.plist", "wb"), fmt=plistlib.FMT_BINARY)
print("reduce motion on")
