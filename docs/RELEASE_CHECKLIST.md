# Release checklist (Play Store, first release)

Run `python3 tools/release/preflight.py` (add `--strict` on a `release/*` branch). It checks the repo
parts. The rest only you can do, in this order:

## 1. Closed test (starts the 14-day clock, do this first)
- [ ] Play Console: Testing → Closed testing → create a track, upload a signed AAB.
- [ ] 12+ testers opted in **continuously for 14 days** (personal accounts created after 13 Nov 2023).
      Then Dashboard → Apply for production access.
- [ ] Add each tester's Google account to the tester list, send them the opt-in link.

## 2. Signing
- [ ] GitHub repo secrets set: `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEY_ALIAS`, `ANDROID_KEYSTORE_PASSWORD`.
- [ ] Play App Signing enabled (Play Console → Setup → App signing). Keep a backup of the keystore.
- [ ] The Android Build workflow produces `NammaAuto-release.aab`.

## 3. Ads
- [x] Real ads switched on (9 Dec 2026): `use_test_ads = false`, `is_real=true`.
- [ ] AdMob → Settings → Test devices: add **your phone and every tester's phone**. Only tap ads labelled "Test Ad".
- [ ] AdMob → Apps: link the app to its Play listing once it exists.
- [ ] **app-ads.txt**: it is in `site/app-ads.txt`, but GitHub Pages serves it under `/<repo>/app-ads.txt`.
      AdMob reads `https://<your-developer-website>/app-ads.txt` at the **root**. Either put the file in a
      user site (repo `DavidRajPaul.github.io`) and use that as the Play developer website, or use a domain you own.

## 4. Play Console forms
- [ ] Privacy policy URL (the GitHub Pages `/privacy/` page).
- [ ] Data safety: advertising ID (AdMob), crash logs (Sentry), approximate location only if the game uses it. Match `site/privacy`.
- [ ] Ads declaration: **Contains ads = Yes**.
- [ ] Content rating questionnaire (driving game, no violence to people, ads capped at PG).
- [ ] Target audience: **not** designed for children (ads are not child-safe settings).
- [ ] Store listing: icon 512×512, feature graphic 1024×500, at least 4 phone screenshots, short and full description, contact email `djmaxlabs@gmail.com`.

## 5. Release branch (when the closed test looks good)
1. `git checkout -b release/1.0 main`
2. `python3 tools/release/strip_devtools.py` (first commit on the branch, AGENTS.md Rule 7)
3. Set `version/name="1.0.0"` and raise `version/code` in **both** export presets.
4. `python3 tools/release/preflight.py --strict` → no FAIL.
5. Build the AAB, run `tools/release/check_package_clean.py` on it, upload to Play.

## 6. Licence audit
- [ ] Every CC BY model, sound and font has a credit line on the Credits screen (see `assets/models/CREDITS_models.md`).
