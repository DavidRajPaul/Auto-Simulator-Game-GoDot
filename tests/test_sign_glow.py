#!/usr/bin/env python3
"""AGENTS.md "Signs glow": every script that makes lettering or a painted sign material must
register it with SignGlow."""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
# Lettering that is not a street sign (game markers, tutorial and steering arrows, ride labels).
NOT_SIGNS = {"QuestMarkers.gd", "TutorialDirector.gd", "ComfortAssist.gd", "SavariManager.gd"}

bad = []
for path in sorted((ROOT / "scripts").rglob("*.gd")):
    text = path.read_text()
    if path.name in NOT_SIGNS or path.name == "SignGlow.gd":
        continue
    labels = len(re.findall(r"Label3D\.new\(\)", text))
    if labels > text.count("SignGlow.label("):
        bad.append(f"{path.relative_to(ROOT)}: a Label3D without SignGlow.label()")
    if re.search(r"emission_texture\s*=.*sign|sign\w*\.emission_enabled", text):
        bad.append(f"{path.relative_to(ROOT)}: a sign material set up by hand, use SignGlow.material()")
    if re.search(r"load\([^)]*sign[^)]*\.png", text, re.I) and "SignGlow." not in text:
        bad.append(f"{path.relative_to(ROOT)}: loads a sign picture without SignGlow")
for line in bad:
    print("FAIL", line)
print(f"sign glow: {len(bad)} problems")
sys.exit(1 if bad else 0)
