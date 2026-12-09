#!/usr/bin/env python3
"""Release preflight: the things a Play release must get right that CI cannot judge.

    python3 tools/release/preflight.py            # warnings for owner-only items
    python3 tools/release/preflight.py --strict   # also fail on dev tools (use on release/* branches)

Checks: both export presets agree (version, package, target SDK, ABIs), release ads use real ids
(no Google test ids), the ad config and export config agree, app-ads.txt names the AdMob
publisher, the privacy page has the contact email, and (strict) no dev tools.
Exit 1 if any FAIL. WARN lines are things only the owner can confirm (see docs/RELEASE_CHECKLIST.md).
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
GOOGLE_TEST_PUB = "3940256099942544"
fails: list[str] = []
warns: list[str] = []


def ok(msg: str) -> None:
    print(f"  ok    {msg}")


def fail(msg: str) -> None:
    fails.append(msg)
    print(f"  FAIL  {msg}")


def warn(msg: str) -> None:
    warns.append(msg)
    print(f"  WARN  {msg}")


def presets() -> list[dict[str, str]]:
    out: list[dict[str, str]] = []
    cur: dict[str, str] | None = None
    for line in (ROOT / "export_presets.cfg").read_text().splitlines():
        if re.match(r"^\[preset\.\d+\]$", line):
            cur = {}
            out.append(cur)
        elif cur is not None and "=" in line and not line.startswith("["):
            k, v = line.split("=", 1)
            cur.setdefault(k.strip(), v.strip().strip('"'))
    return out


def main() -> int:
    strict = "--strict" in sys.argv
    print("Export presets")
    ps = [p for p in presets() if p.get("platform") == "Android"]
    if len(ps) < 2:
        fail("expected the Android APK and AAB presets")
    for key in ("version/code", "version/name", "package/unique_name", "gradle_build/target_sdk",
                "architectures/arm64-v8a", "architectures/armeabi-v7a"):
        vals = {p.get(key) for p in ps}
        (ok if len(vals) == 1 else fail)(f"{key} = {', '.join(map(str, vals))}" if len(vals) == 1 else f"{key} differs between presets: {vals}")
    if ps and int(ps[0].get("gradle_build/target_sdk", "0")) < 35:
        fail("target SDK is below what Play requires for new apps")
    if ps and ps[0].get("version/name", "").startswith("0."):
        warn(f"version name {ps[0]['version/name']} is a pre-release number; set the release version on the release branch")

    print("Ads")
    cfg = (ROOT / "data/monetization/ad_config.tres").read_text()
    exp = (ROOT / "addons/AdmobPlugin/android_export.cfg").read_text()
    use_test = re.search(r"^use_test_ads\s*=\s*(true|false)", cfg, re.M)
    test_mode = (use_test.group(1) == "true") if use_test else True
    is_real = re.search(r"^is_real\s*=\s*(true|false)", exp, re.M)
    real = bool(is_real and is_real.group(1) == "true")
    (ok if real == (not test_mode) else fail)(f"ad config and export config agree (use_test_ads={test_mode}, is_real={real})")
    if test_mode:
        warn("ads are in TEST mode: no earnings until use_test_ads=false and is_real=true")
    ids = re.findall(r'(?:admob_app_id|rewarded_unit_id|interstitial_unit_id|banner_unit_id)\s*=\s*"([^"]*)"', cfg)
    (ok if len(ids) == 4 and all(ids) else fail)("four real AdMob ids are filled in")
    if any(GOOGLE_TEST_PUB in i for i in ids) and not test_mode:
        fail("a Google test id is set while real ads are on")
    rel = re.search(r"\[Release\]\s*app_id=\"([^\"]+)\"", exp)
    app_id = re.search(r'admob_app_id\s*=\s*"([^"]*)"', cfg)
    (ok if rel and app_id and rel.group(1) == app_id.group(1) else fail)("[Release] app id matches the ad config")
    pub = (rel.group(1).split("~")[0].replace("ca-app-pub-", "") if rel else "")
    ads_txt = (ROOT / "site/app-ads.txt").read_text() if (ROOT / "site/app-ads.txt").exists() else ""
    (ok if pub and pub in ads_txt else fail)("site/app-ads.txt names the AdMob publisher")
    warn("app-ads.txt must be served at the ROOT of the website listed in the Play listing (see docs/RELEASE_CHECKLIST.md)")

    print("Policy pages")
    priv = ROOT / "site/privacy/index.html"
    (ok if priv.exists() and "djmaxlabs@gmail.com" in priv.read_text() else fail)("privacy page exists and shows the contact email")

    print("Dev tools (AGENTS.md Rule 7)")
    has_dev = (ROOT / "scripts/devtools").exists()
    if strict:
        (fail if has_dev else ok)("scripts/devtools is absent" if not has_dev else "scripts/devtools is still here: run tools/release/strip_devtools.py")
    else:
        ok("not a release branch: dev tools allowed")

    print("Owner-only (cannot be checked from the repo)")
    for w in ("Play Console closed test: 12 testers opted in for 14 days",
              "Signing secrets set: ANDROID_KEYSTORE_BASE64, ANDROID_KEY_ALIAS, ANDROID_KEYSTORE_PASSWORD",
              "AdMob: every tester phone added as a test device; app linked to the Play listing",
              "Play Console: Data safety, content rating, ads declaration, store listing"):
        warn(w)
    print(f"\n{len(fails)} fail, {len(warns)} warn")
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main())
