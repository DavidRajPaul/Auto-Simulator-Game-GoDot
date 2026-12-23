# Uploading a release to Google Play from GitHub

One click: **Actions → Android Build → Run workflow**, pick the `release/<x.y>` branch, tick
`publish_to_play`, choose the track (`internal` or `alpha` = closed testing) and run.

* The build is signed with the upload key (`ANDROID_KEYSTORE_*` secrets), then the signed
  `NammaAuto-release.aab` is uploaded with the Play version code = `github.run_number`, which
  goes up on every run, so Play never rejects an upload as "version code already used".
* Version name: `1.0.0.<run>` on release branches (testers can read out their build), plain
  `1.0.0` on a `v*` tag. The base number lives in `export_presets.cfg`.
* `play_status` defaults to `draft`: Play refuses `completed` until the app setup is finished and
  reviewed. Press Roll out in Play Console, and use `completed` once that is done.
* Guards: only `release/*` branches, only with the release key, no dev tools in the tree.
  Production is deliberately NOT offered: promote a tested build in Play Console.

## One-time setup (owner)

1. Upload the very first AAB by hand in Play Console (Test and release -> Internal testing):
   the API cannot create the first release or accept the Play App Signing terms.
2. Google Cloud: create a project, enable the **Google Play Android Developer API**, create a
   **service account** and a JSON key for it.
3. Play Console -> **Users and permissions** -> invite the service account's email and grant
   it release permissions (Release to testing tracks) for Namma Auto.
4. GitHub -> Settings -> Secrets and variables -> Actions -> new secret
   `PLAY_SERVICE_ACCOUNT_JSON` = the whole JSON file contents.

Never commit the JSON. If an upload fails with "draft app", run it once with
`play_status = draft` and press Roll out in Play Console.
