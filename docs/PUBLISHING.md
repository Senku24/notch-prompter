# Publish CueRafter

Run the Terminal commands from the repository root. Replace `TEAMID` with your Apple Developer team ID and `NAME` with the name shown in your signing identity.

## 1. Create and back up a Developer ID certificate

In Xcode, open Settings > Accounts. Select your team, click Manage Certificates, then click + and choose Developer ID Application. Xcode creates the private key in your login keychain.

If Developer ID Application is unavailable in Xcode, open Keychain Access > Certificate Assistant > Request a Certificate From a Certificate Authority. Save the request to disk. Open the [Apple Developer certificates page](https://developer.apple.com/account/resources/certificates), click + and choose Developer ID Application. Choose the G2 Sub-CA, upload the request, download the `.cer` file and double-click it to install it.

Open Keychain Access > My Certificates. Right-click the Developer ID identity and export it as a `.p12` file. Protect it with a strong password and store it outside the repository. Only the Account Holder can create a Developer ID Application certificate. Apple allows up to five. You need the matching private key to sign.

**Check.** The command lists `Developer ID Application: NAME (TEAMID)` as a valid signing identity. The password-protected `.p12` backup is outside the repository.

```sh
security find-identity -v -p codesigning
```

## 2. Set up notarization credentials

Open [Apple Account](https://account.apple.com) > Sign-In and Security > App-Specific Passwords. Create an app-specific password.

Run the command below with your Apple Account in place of `YOUR_APPLE_ID`. Enter the app-specific password when prompted. The command stores the credentials in your keychain.

```sh
xcrun notarytool store-credentials notchprompt --apple-id "YOUR_APPLE_ID" --team-id TEAMID
```

**Check.** The history command returns without an error. The history can be empty.

```sh
xcrun notarytool history --keychain-profile notchprompt
```

## 3. Build the signed direct download

Quit CueRafter. Use the signing identity from step 1 and the keychain profile from step 2.

```sh
SIGN_IDENTITY="Developer ID Application: NAME (TEAMID)" NOTARY_PROFILE=notchprompt scripts/release.sh
```

The script runs the tests, builds the app, signs it, notarizes and staples the app and DMG, and checks both with Gatekeeper.

**Check.** The script prints “Gatekeeper accepts it” and finishes with a DMG, ZIP and `SHA256SUMS` in `dist/`.

## 4. Publish the signed files on GitHub

From the merged `main`, tag the release and push the tag.

```sh
git tag v2.0.4
git push origin v2.0.4
```

The tag starts the Release workflow. If all six secrets in step 5 are set up, it signs, notarizes and publishes the build, and this step is done. Without them it would publish an ad hoc build, so cancel it and publish your own files.

```sh
gh run cancel $(gh run list --workflow release.yml --limit 1 --json databaseId -q '.[0].databaseId')
sed 's|<!-- SIGNING -->|This build is signed with Developer ID and notarized by Apple.|' docs/RELEASE_NOTES_2.0.4.md > build/notes.md
gh release create v2.0.4 dist/* --verify-tag --title "CueRafter 2.0.4" --notes-file build/notes.md
```

**Check.** The `v2.0.4` release shows the signed DMG, ZIP and `SHA256SUMS`, and the notes say the build is signed and notarized. Then update the website download as described in step 6.

## 5. Set up signing for future GitHub releases

Add these GitHub repository secrets:

| Secret | Value |
| --- | --- |
| `DEVELOPER_ID_P12` | Base64 text of the exported `.p12` |
| `DEVELOPER_ID_PASSWORD` | Password for the `.p12` |
| `SIGN_IDENTITY` | `Developer ID Application: NAME (TEAMID)` |
| `NOTARY_KEY_P8` | Contents of the App Store Connect team API key `.p8` file |
| `NOTARY_KEY_ID` | ID of the team API key |
| `NOTARY_ISSUER` | Issuer ID for the team API key |

Use the path to your exported `.p12` in place of `cert.p12`. Paste the clipboard contents into `DEVELOPER_ID_P12`.

```sh
base64 -i cert.p12 | pbcopy
```

If `DEVELOPER_ID_P12` is absent, the workflow publishes an ad hoc build that macOS blocks on first launch. If the certificate is configured and required signing or notarization values are missing or invalid, the workflow can fail.

**Check.** GitHub lists all six repository secrets.

## 6. Publish a later version from a tag

Raise `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` in [`project.yml`](../project.yml). Add `docs/RELEASE_NOTES_<version>.md` and include the `<!-- SIGNING -->` marker for the workflow's signing sentence. Merge to `main` and tag the merged commit. For example, with your local checkout on the merged `main` for version `2.0.4`:

```sh
git tag v2.0.4
git push origin v2.0.4
```

The Release workflow tests, builds and publishes the tagged version. When a release already exists for the tag, the workflow replaces its files. Edit the notes separately if they need to change.

**Check.** The Release workflow succeeds for the tag and the GitHub release has the DMG, ZIP and `SHA256SUMS` for that version.

### Update the website download

Once the GitHub release is live and its DMG is available, update the version in both the tag and the filename in the `/download` destination in [vercel.json](../website/vercel.json). For 2.0.4, use:

```text
https://github.com/Senku24/notch-prompter/releases/download/v2.0.4/CueRafter-2.0.4.dmg
```

The static files live in [website/](../website/CONTEXT.md). Deploy them to the Vercel project `cuerafter`. Replace `<team>` with the Vercel team slug.

```sh
vercel deploy --prod --cwd website --scope <team>
```

**Check.** Open [the website](https://cuerafter.paulnixon.in) and confirm that its Download link redirects to the new GitHub DMG.

## 7. Confirm the Mac App Store name

The name is CueRafter. Set it through `APP_DISPLAY_NAME` in [`project.yml`](../project.yml). Keep the bundle ID `dev.notchprompt.NotchPrompt` so the app can still access scripts in its existing container.

App Store Connect accepted the name on December 26, 2026, when the app record was created. A trademark search is still open.

The store listing uses the longer name “CueRafter: Teleprompter” so search can find it. The app keeps the short name.

To use another name, change `APP_DISPLAY_NAME`, build again and change the name in App Store Connect.

```sh
xcodegen generate
xcodebuild -project NotchPrompt.xcodeproj -scheme NotchPrompt -configuration Release -derivedDataPath build/release -jobs 4 build
```

**Check.** The built `.app` in `build/release/Build/Products/Release/` uses the chosen name and retains `dev.notchprompt.NotchPrompt` as its bundle ID.

## 8. Register the bundle ID and create the app record

Both exist since December 26, 2026 (Apple ID 6852238309, SKU `cuerafter-mac`). These are the steps for a new app.

In Certificates, Identifiers & Profiles > Identifiers, register `dev.notchprompt.NotchPrompt` as a macOS App ID.

In App Store Connect, open Apps > + > New App. Choose macOS, enter the new name, choose a primary language, select the registered bundle ID and enter a SKU of your choice.

**Check.** App Store Connect shows the macOS app record under the new name with bundle ID `dev.notchprompt.NotchPrompt`.

## 9. Complete the store listing

Use the subtitle, description, keywords and review notes in [the listing draft](store/listing.md). Set the category to Productivity. Add the support URL, privacy policy URL, marketing URL and copyright from the same draft. Set App Privacy to “Data Not Collected,” complete the age rating and set the price. Upload the [store screenshots](store/screenshots). A short screen recording of voice following can help App Review.

**Check.** The app record shows the completed metadata, privacy answers, age rating, price and screenshots.

## 10. Upload the App Store build

Sign in to Xcode with the Apple Account for your developer team. The script uses automatic signing so Xcode can create the App Store certificates and provisioning profile as needed. Raise `CURRENT_PROJECT_VERSION` before every further upload.

```sh
TEAM_ID=TEAMID scripts/appstore.sh --upload
```

**Check.** After processing, App Store Connect shows the uploaded build with the expected version and build number.

## 11. Test before announcing either release

Run these checks on the signed direct download and the App Store build. Install the App Store build through TestFlight. These checks are pending.

- On a MacBook with a notch, open the prompter and check that the first line is readable below the camera.
- On macOS 26 or later, enable voice following and check the microphone permission prompt. Read into the live microphone and confirm the script advances as you speak.
- In each calling app you use, share a single window and check the attendee view for the prompter. Record what appears for each calling app.
- With another app in focus, press the global shortcuts and check that they control the prompter.
- On macOS 14 or 15, launch the app, open a script and test timed reading.
- Update from 0.9 and open an existing script. Confirm its text is intact.

**Check.** Record the results for both builds. Resolve failures before announcing, and report any sharing limitations you observed.

## 12. Submit the App Store build for review

Select the tested build on the version page. Answer the export compliance questions based on the app's behavior. It uses no encryption of its own and has no app network access. Choose “Manually release this version” if you want to control when it goes live. Submit for review.

**Check.** App Store Connect shows the version submitted for review with the tested build selected.

## Common problems

| Problem | What to do |
| --- | --- |
| Signing identity is missing | Run the identity check in step 1. Confirm that `SIGN_IDENTITY` matches the listed identity and that the certificate has its matching private key in Keychain Access. Import your `.p12` backup if needed. |
| Notarization returns `Invalid` | Get the submission ID from the output. Run the command below and fix the issues Apple reports before retrying. |
| “A Developer ID build also needs NOTARY_PROFILE” | For a local release, verify the `notchprompt` profile in step 2 and set `NOTARY_PROFILE` as shown in step 3. |
| The Release workflow says `SIGN_IDENTITY`, `NOTARY_KEY_P8`, `NOTARY_KEY_ID` and `NOTARY_ISSUER` are needed too | Add the missing repository secrets from step 5 and rerun the workflow. |
| App Store upload rejects a duplicate build number | Raise `CURRENT_PROJECT_VERSION` in `project.yml` and rerun the upload in step 10. |

```sh
xcrun notarytool log SUBMISSION_ID --keychain-profile notchprompt
```
