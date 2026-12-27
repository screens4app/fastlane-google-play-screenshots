# Automate Google Play screenshots with fastlane

A working sample: a small Jetpack Compose app and two scripts that take its Google Play screenshots in the Android Emulator, in four languages, and upload them to the store listing with `fastlane supply`. In between, an AI agent designs the set over MCP. Works for phones and for 7" and 10" tablets, on macOS, Linux and Windows.

![Google Play screenshots of the sample app: four screens with headlines, a Pixel frame and a gradient background](docs/google-play-screenshots.webp)

*The finished set: captured by `capture.sh`, designed by an AI agent in screens4app.*

| Step | Tool | Needs |
|---|---|---|
| [1. Capture](#1-capture-screenshots-in-the-android-emulator) | [capture.sh](capture.sh): Gradle, `emulator` and `adb` | Android Studio |
| [2. Design](#2-design-the-set-with-an-ai-agent) | [screens4app](https://screens4app.com) over MCP, or any other editor | An agent with MCP, such as Claude Code |
| [3. Check](#3-check-the-files-before-the-upload) | [upload.sh](upload.sh) `--check` | Docker |
| [4. Upload](#4-upload-screenshots-to-google-play) | [upload.sh](upload.sh): `fastlane supply` in Docker | Docker and a service account key |

The steps do not depend on each other. If you already have finished PNG files, start at step 3. fastlane does the upload only: the captures are taken with `adb`, not with `fastlane screengrab`, so they need no UI tests.

The same for the App Store: [fastlane-app-store-screenshots](https://github.com/screens4app/fastlane-app-store-screenshots).

## Quick start

```
git clone https://github.com/screens4app/fastlane-google-play-screenshots.git
cd fastlane-google-play-screenshots
./capture.sh
```

In two to three minutes `out/phone` has 16 files: `en-night.png`, `ja-week.png` and so on.

You need Android Studio with the emulator and one system image of Android 13 or newer (SDK Manager, SDK Platforms). Gradle needs a JDK: if `java` is not in your `PATH`, point `JAVA_HOME` to the one inside Android Studio, the `jbr` folder. On Windows run the scripts in Git Bash.

## 1. Capture screenshots in the Android Emulator

`capture.sh` starts an emulator of its own, builds the app, sets the status bar to 9:41 with a full battery, takes four screens in every language and deletes the emulator. The emulators you made in Android Studio are not touched.

`DEVICE` chooses the device:

| Device | Command | Size, px |
|---|---|---|
| Phone | `./capture.sh` | 1280 × 2856 |
| 7" tablet | `DEVICE=tablet-7 ./capture.sh` | 1200 × 1920 |
| 10" tablet | `DEVICE=tablet-10 ./capture.sh` | 1848 × 2960 |

![Raw captures of the sample app in English, German, Russian and Japanese, taken by capture.sh](docs/emulator-captures.webp)

To take all three at once, give each run a port of its own, an even number:

```
DEVICE=phone PORT=5580 ./capture.sh &
DEVICE=tablet-7 PORT=5582 ./capture.sh &
DEVICE=tablet-10 PORT=5584 ./capture.sh &
wait
```

These are pictures for a device frame. They have an alpha channel, as every `adb screencap` does, and Google Play asks for PNG files without one.

### A clean status bar in the emulator

Android has a demo mode for the status bar, controlled with `adb shell am broadcast -a com.android.systemui.demo`. On Android 16 we ran into three things, and the script works around them:

- Right after the start the system can miss `sysui_demo_allowed`, and the commands do nothing. The script repeats the setting until the system reports it.
- `network -e wifi show` sometimes draws the Wi-Fi icon twice. The script hides the icon, so that all captures look the same.
- An emulator without a skin has a plain rectangular screen, and the round corner of a device frame cuts the clock off. For the phone the script turns on the Pixel 9 Pro profile of the system image (`cmd overlay enable`), which moves the status bar to its place on a real Pixel. Older system images do not have it.

### Use it with your own app

1. **Open a screen from an intent extra.** In the sample it is a line in [MainActivity.kt](app/src/main/kotlin/com/example/sleeptracker/MainActivity.kt):

   ```kotlin
   val name = intent.getStringExtra("screen")
   ```

2. **Use fixed data and a fixed date,** so that every run gives the same pictures.
3. **Change the settings at the top of `capture.sh`:** `SCREENS`, `LANGUAGES`, `APP_ID` and `APK`, and the Gradle task if the module is not `app`.

The language needs no code: the script sets it with `adb shell cmd locale set-app-locales`, which works since Android 13.

## 2. Design the set with an AI agent

Create an access token in your [screens4app](https://screens4app.com) profile and connect the MCP server. For Claude Code:

```
claude mcp add --transport http screens4app https://screens4app.com/mcp --header "Authorization: Bearer s4a_YOUR_TOKEN"
```

The token opens every project of the account: keep it out of the repository. Other agents are covered in the [connection guide](https://screens4app.com/developers/connect).

Then start the agent in this folder and give it the task:

> The folder out/phone has captures of an Android app, a sleep tracker: four screens (night, week, score, bedtime) in en, ru, de and ja. Make a new Google Play project in screens4app, 1080 × 1920, source language en. Put a short headline and a Pixel 11 Pro with the capture on each screen. Add the other languages: translate the headlines and use the captures of that language. Look at the preview of every language, then export and save the archive as out/phone.zip.

![The first screenshot in English, German, Russian and Japanese](docs/google-play-screenshots-languages.webp)

The set on this page was made over MCP from the captures of this sample. The project stays in the editor, where you can change it by hand. Have the translated headlines read by someone who knows the language.

New accounts export every language for three months. After that the Free plan exports the source language only, see [pricing](https://screens4app.com/pricing).

Each size is a project of its own:

| Device | Project size | Device model |
|---|---|---|
| Phone | 1080 × 1920 | `pixel-11-pro` |
| 7" tablet | 1440 × 2560 | `android-tablet` |
| 10" tablet | 2160 × 3840 | `galaxy-tab-s8-ultra` |

**With another editor,** save the files as `en/01.png`, `en/02.png`, `de/01.png`: a folder for each language, in the order of the store. The next steps take such a folder or a ZIP of it.

## 3. Check the files before the upload

```
./upload.sh --check phone=out/phone.zip tablet-10=out/tablet-10.zip
```

This sends nothing and needs no key. fastlane does not check the pictures itself, so [check.rb](fastlane/check.rb) compares them with [the rules of Google Play](https://support.google.com/googleplay/android-developer/answer/9866151):

| | Phone | 7" and 10" tablet |
|---|---|---|
| Files for each language | 2 to 8 | 4 to 8 |
| Side, px | 320 to 3840 | 1080 to 3840 |
| Format | JPEG or PNG without alpha, up to 8 MB | the same |

The long side may be up to 2.3 times the short one. The first run builds a Docker image with fastlane 2.243.0, which takes a few minutes.

Google Play names most languages with a region. The script renames `en` to `en-US`, `de` to `de-DE`, `ja` to `ja-JP` and so on. A language with several regions, such as Portuguese, needs the full name of the folder: `pt-BR` or `pt-PT`.

## 4. Upload screenshots to Google Play

**The upload replaces the screenshots in the store listing.** They do not wait for the next version of the app: after the review by Google they are live. Only the languages and devices you send are changed.

1. The app must be in Play Console with a release in one of the tracks. If it is not in production yet, set `TRACK=internal`, `alpha` or `beta`.
2. In Google Cloud, enable the Google Play Android Developer API, create a service account and download a key for it as JSON.
3. In Play Console, open Users and permissions, invite the email address of the service account and let it manage the store presence of the app.
4. Keep the key outside the repository and close it to other users with `chmod 600`.
5. Ask Google Play to check the files without publishing them:

   ```
   PACKAGE_NAME=com.example.app PLAY_KEY=~/.play/key.json ./upload.sh --validate phone=out/phone.zip tablet-10=out/tablet-10.zip
   ```

6. Run the same command without `--validate` to publish.

Files that are in the store already are not sent again. When fastlane is done, [states.rb](fastlane/states.rb) compares every file in the store with the one you sent, by checksum. If a file is missing, differs or is in another place, the script fails, and so does a CI job that runs it.

## Troubleshooting fastlane supply

- **"Could not find release for version code".** fastlane looks for a release in the production track, even when it uploads pictures only. Set `TRACK` to a track that has one.
- **"More than one release found in this track".** This happens during a staged rollout. Set `TRACK` to a track with one release.
- **The changes wait in Play Console.** For some apps Google asks to send changes for review by hand: open Publishing overview.

## Without fastlane: Gradle Play Publisher

[Gradle Play Publisher](https://github.com/Triple-T/gradle-play-publisher) is a Gradle plugin that uploads the listing with `./gradlew publishListing`. It fits if only Android developers publish the app and everything is in Gradle already. It reads the pictures from the app module, from other folders. The same sample with this plugin: [gradle-play-publisher-screenshots](https://github.com/screens4app/gradle-play-publisher-screenshots).

| fastlane, `fastlane/metadata/android` | Gradle Play Publisher, `src/main/play/listings` |
|---|---|
| `en-US/images/phoneScreenshots` | `en-US/graphics/phone-screenshots` |
| `en-US/images/sevenInchScreenshots` | `en-US/graphics/tablet-screenshots` |
| `en-US/images/tenInchScreenshots` | `en-US/graphics/large-tablet-screenshots` |

This sample uses fastlane because it works with any folder of files, needs no change in the app and does the App Store as well.

## What is in the repository

| Path | Contents |
|---|---|
| `app` | The Compose app: four screens in English, Russian, German and Japanese |
| `capture.sh` | Takes the screenshots |
| `upload.sh`, `fastlane` | Check and upload the files |

The app is made for screenshots only and is not in Google Play. There is no Wear OS version.

## License

[MIT](LICENSE). Not affiliated with Google or fastlane.
