set shell := ["bash", "-euo", "pipefail", "-c"]

# yarn.lock is Yarn 4; the global `yarn` here is 1.x and would rewrite it.
yarn := "corepack yarn@4.18.1"
team_id := "CZK4R5DGMY"
proxy_url := "https://knowme-proxy.vercel.app"
signing_dir := env("KNOWME_SIGNING_DIR", home_directory() / ".knowme")

# CocoaPods is a user-level gem on this machine.
export PATH := home_directory() / ".gem/ruby/2.6.0/bin:" + env("PATH")
export LANG := "en_US.UTF-8"
export COREPACK_ENABLE_DOWNLOAD_PROMPT := "0"

# Show the 100 most recent Claude prompts
claude-history:
    @tail -n 100 ~/.claude_global_prompts.log

# Typecheck, lint, and test — run before every commit
check:
    yarn typecheck && yarn lint && yarn test

# Run the app
start:
    yarn start

ios:
    yarn ios

android:
    yarn android

# Install exactly what yarn.lock pins
install:
    {{yarn}} install --immutable

# Clean build: wipe caches and native projects, reinstall, regenerate ios/ and android/
cb: deep-clean install prebuild

# Remove node_modules, generated native projects, and Metro caches
deep-clean:
    command -v watchman >/dev/null && watchman watch-del-all >/dev/null || true
    rm -rf node_modules ios android .expo
    rm -rf "${TMPDIR:-/tmp}"/metro-* "${TMPDIR:-/tmp}"/haste-map-* ~/Library/Caches/metro

# Regenerate ios/ and android/ from app.json (also runs pod install)
prebuild:
    command -v pod >/dev/null || gem install cocoapods --user-install --no-document
    CI=1 npx expo prebuild --clean
    git checkout -- ios/ci_scripts

# Swift tests for the Apple Watch app's logic, against the shared fixtures
watch-test:
    swift test --package-path targets

# Live walk of the Apple Watch app on a simulator, from a fresh install. Needs `just prebuild` first.
# Screenshots land in dist/watch-walk/<device name>.
watch-walk device="Apple Watch Series 12 (42mm)":
    #!/usr/bin/env bash
    set -euo pipefail
    /usr/bin/ruby scripts/add-watch-uitests.rb
    out="$PWD/dist/watch-walk/{{device}}"
    rm -rf "$out" && mkdir -p "$out"
    xcrun simctl bootstatus "{{device}}" -b >/dev/null
    xcrun simctl uninstall "{{device}}" com.freiolabs.knowme.watchkitapp || true
    # Standalone means no phone app on the paired phone either, or the watch asks to link.
    phone="$(xcrun simctl list pairs -j | python3 -c 'import json,sys; print(next((p["phone"]["udid"] for p in json.load(sys.stdin)["pairs"].values() if p["watch"]["name"] == sys.argv[1]), ""))' "{{device}}")"
    [ -z "$phone" ] || xcrun simctl uninstall "$phone" com.freiolabs.knowme 2>/dev/null || true
    TEST_RUNNER_SHOTS_DIR="$out" xcodebuild test -project ios/KnowMe.xcodeproj -scheme KnowMeWatchUITests \
        -destination "platform=watchOS Simulator,name={{device}}" -derivedDataPath dist/watch-walk/build \
        -only-testing:KnowMeWatchUITests/WatchWalk \
        | grep -E "WATCH-WALK|error:|Test Case|TEST|BUILD"

# Wear OS app: its logic against the shared fixtures, and a walk of the real app on the JVM.
# Screenshots land in dist/wear-walk/<device>.
wear-test:
    cd wear && JAVA_HOME="$(/usr/libexec/java_home -v 17)" ANDROID_HOME="${ANDROID_HOME:-$HOME/Library/Android/sdk}" ./gradlew :app:testDebugUnitTest

# Unsigned Wear OS release bundle
wear-build:
    cd wear && JAVA_HOME="$(/usr/libexec/java_home -v 17)" ANDROID_HOME="${ANDROID_HOME:-$HOME/Library/Android/sdk}" ./gradlew :app:bundleRelease

# Confirm version and build, test, then make only the signed Wear OS .aab
deploy-wear: (release-confirm "Wear OS") wear-test android-keystore _ship-wear release-bump

# Live walk of the Apple link on a paired iPhone and Apple Watch simulator. Needs `just prebuild` first.
watch-link-walk:
    scripts/watch-link-walk.sh

# Confirm version and build, clean build, then ship to both stores. The Wear OS bundle is built
# before the bump, because it reads its build number from app.json.
deploy: (release-confirm "both Android and iOS") cb check wear-test android-keystore _ship-wear _ship-ios release-bump _ship-android

# Confirm version and build, clean build, then upload to App Store Connect (TestFlight)
deploy-ios: (release-confirm "iOS") cb check _ship-ios release-bump

# Confirm version and build, clean build, then make signed .aabs for Google Play: phone and Wear OS
deploy-android: (release-confirm "Android") cb check wear-test android-keystore _ship-wear _ship-android release-bump

alias cb-deploy := deploy
alias cb-deploy-ios := deploy-ios
alias cb-deploy-testflight := deploy-ios
alias cb-deploy-android := deploy-android

# Ask "Is this Version X, build N?" and fix the numbers in app.json if not
release-confirm label="both Android and iOS":
    @scripts/release-version.sh confirm "{{label}}"

# Mark the current build number spent: app.json moves to the next one
release-bump:
    @scripts/release-version.sh bump

# Archive, then sign the iPhone app and the Apple Watch app inside it into dist/ios/<build>/export/KnowMe.ipa
[private]
_ipa-ios:
    #!/usr/bin/env bash
    set -euo pipefail
    export EXPO_PUBLIC_PROXY_URL={{proxy_url}}
    build="$(node -p "require('./app.json').expo.ios.buildNumber")"
    out="dist/ios/$build"
    signing="{{signing_dir}}/ios-distribution"
    rm -rf "$out/export" && mkdir -p "$out"

    # Signing is by hand: the API key can't use Apple's cloud-managed certificates. The Apple
    # Distribution identity lives in its own keychain, and each app has an App Store profile.
    printf 'unlock-keychain -p "%s" "%s"\n' "$(cat "$signing/keychain.pass")" "$signing/freio-signing.keychain-db" | security -i 2>/dev/null \
      || echo "The stored password did not open the signing keychain. If it is locked, macOS will ask for it."
    profiles="$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles"
    mkdir -p "$profiles"
    for profile in KnowMe_App_Store KnowMe_Watch_App_Store; do
      uuid="$(security cms -D -i "$signing/$profile.mobileprovision" 2>/dev/null | plutil -extract UUID raw -)"
      cp "$signing/$profile.mobileprovision" "$profiles/$uuid.mobileprovision"
    done
    cat > "$out/ExportOptions.plist" <<EOF
    <?xml version="1.0" encoding="UTF-8"?>
    <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
    <plist version="1.0"><dict>
      <key>method</key><string>app-store-connect</string>
      <key>destination</key><string>export</string>
      <key>teamID</key><string>{{team_id}}</string>
      <key>signingStyle</key><string>manual</string>
      <key>signingCertificate</key><string>Apple Distribution</string>
      <key>provisioningProfiles</key><dict>
        <key>com.freiolabs.knowme</key><string>KnowMe App Store</string>
        <key>com.freiolabs.knowme.watchkitapp</key><string>KnowMe Watch App Store</string>
      </dict>
      <key>uploadSymbols</key><true/>
      <key>manageAppVersionAndBuildNumber</key><false/>
    </dict></plist>
    EOF

    echo "Archiving iOS build $build (log: $out/archive.log)…"
    xcodebuild -workspace ios/KnowMe.xcworkspace -scheme KnowMe -configuration Release \
      -destination 'generic/platform=iOS' -archivePath "$out/KnowMe.xcarchive" \
      CODE_SIGNING_ALLOWED=NO archive > "$out/archive.log" 2>&1 \
      || { tail -40 "$out/archive.log"; exit 1; }

    echo "Signing (log: $out/export.log)…"
    xcodebuild -exportArchive -archivePath "$out/KnowMe.xcarchive" \
      -exportOptionsPlist "$out/ExportOptions.plist" -exportPath "$out/export" > "$out/export.log" 2>&1 \
      || { tail -20 "$out/export.log"; exit 1; }
    echo "Signed app: $out/export/KnowMe.ipa"

[private]
_ship-ios: _ipa-ios
    #!/usr/bin/env bash
    set -euo pipefail
    build="$(node -p "require('./app.json').expo.ios.buildNumber")"
    out="dist/ios/$build"
    source "{{signing_dir}}/app-store-connect.env"
    : "${ASC_ISSUER_ID:?Add your Issuer ID to {{signing_dir}}/app-store-connect.env (App Store Connect → Users and Access → Integrations → Team Keys)}"

    echo "Uploading to App Store Connect (log: $out/upload.log)…"
    # altool finds AuthKey_<key id>.p8 in this folder.
    API_PRIVATE_KEYS_DIR="$(dirname "$ASC_KEY_PATH")" xcrun altool --upload-app -f "$out/export/KnowMe.ipa" -t ios \
      --apiKey "$ASC_KEY_ID" --apiIssuer "$ASC_ISSUER_ID" > "$out/upload.log" 2>&1 || true
    if ! grep -q "UPLOAD SUCCEEDED" "$out/upload.log"; then
      tail -20 "$out/upload.log"
      echo ""
      echo "Upload failed; build $build is not marked spent. The signed app is $out/export/KnowMe.ipa."
      echo "Once it is uploaded (Transporter works too), run: just release-bump"
      exit 1
    fi

    echo "iOS build $build uploaded. It shows up in TestFlight after processing."

[private]
_ship-android:
    #!/usr/bin/env bash
    set -euo pipefail
    export EXPO_PUBLIC_PROXY_URL={{proxy_url}} JAVA_HOME="$(/usr/libexec/java_home -v 17)"
    export ANDROID_HOME="${ANDROID_HOME:-$HOME/Library/Android/sdk}"
    source "{{signing_dir}}/android-signing.env"
    read -r version build < <(node -p "const {expo} = require('./app.json'); expo.version + ' ' + expo.android.versionCode")
    out="dist/android/$build"
    mkdir -p "$out"

    echo "Building Android bundle $build (log: $out/build.log)…"
    # Signing goes in through env, so the password never shows up in `ps`.
    (cd android && env \
      "ORG_GRADLE_PROJECT_android.injected.signing.store.file={{signing_dir}}/upload.jks" \
      "ORG_GRADLE_PROJECT_android.injected.signing.store.password=$KNOWME_UPLOAD_PASSWORD" \
      "ORG_GRADLE_PROJECT_android.injected.signing.key.alias=upload" \
      "ORG_GRADLE_PROJECT_android.injected.signing.key.password=$KNOWME_UPLOAD_PASSWORD" \
      ./gradlew bundleRelease) > "$out/build.log" 2>&1 \
      || { tail -40 "$out/build.log"; exit 1; }

    aab="$out/knowme-$version-$build.aab"
    cp android/app/build/outputs/bundle/release/app-release.aab "$aab"
    # Play reads crash reports with these (plugins/withPlayCrashSymbols.js). Upload this
    # whole file: a copy with BUNDLE-METADATA stripped brings both Play warnings back.
    for meta in com.android.tools.build.obfuscation/proguard.map com.android.tools.build.debugsymbols/; do
      unzip -l "$aab" | grep -q "BUNDLE-METADATA/$meta" || { echo "$aab lacks BUNDLE-METADATA/$meta"; exit 1; }
    done
    echo "Signed bundle: $aab"
    echo "Upload it in Play Console → KnowMe → Test and release."
    open -R "$aab"
    open "https://play.google.com/console"

[private]
_ship-wear:
    #!/usr/bin/env bash
    set -euo pipefail
    export JAVA_HOME="$(/usr/libexec/java_home -v 17)" ANDROID_HOME="${ANDROID_HOME:-$HOME/Library/Android/sdk}"
    source "{{signing_dir}}/android-signing.env"
    # The watch build number is the phone's plus 100000 (wear/app/build.gradle.kts).
    read -r version build < <(node -p "const {expo} = require('./app.json'); expo.version + ' ' + (100000 + expo.android.versionCode)")
    out="dist/wear/$build"
    mkdir -p "$out"

    echo "Building Wear OS bundle $build (log: $out/build.log)…"
    # The same upload key as the phone app: Play and the watch link both need one signature.
    (cd wear && env \
      "ORG_GRADLE_PROJECT_android.injected.signing.store.file={{signing_dir}}/upload.jks" \
      "ORG_GRADLE_PROJECT_android.injected.signing.store.password=$KNOWME_UPLOAD_PASSWORD" \
      "ORG_GRADLE_PROJECT_android.injected.signing.key.alias=upload" \
      "ORG_GRADLE_PROJECT_android.injected.signing.key.password=$KNOWME_UPLOAD_PASSWORD" \
      ./gradlew :app:bundleRelease) > "$out/build.log" 2>&1 \
      || { tail -40 "$out/build.log"; exit 1; }

    aab="$out/knowme-wear-$version-$build.aab"
    cp wear/app/build/outputs/bundle/release/app-release.aab "$aab"
    # Gradle builds an unsigned bundle without complaint if the key never reached it.
    "$JAVA_HOME/bin/jarsigner" -verify "$aab" | grep -q "jar verified" || { echo "$aab is not signed"; exit 1; }
    echo "Signed Wear OS bundle: $aab"
    echo "Upload it in Play Console → KnowMe → Test and release → Wear OS."
    open -R "$aab"

# Create the Play upload key once (kept outside the repo)
android-keystore:
    #!/usr/bin/env bash
    set -euo pipefail
    dir="{{signing_dir}}"
    [ -f "$dir/upload.jks" ] && exit 0
    mkdir -p "$dir" && chmod 700 "$dir"
    pass="$(openssl rand -hex 24)"
    "$(/usr/libexec/java_home -v 17)/bin/keytool" -genkeypair -storetype PKCS12 \
      -keystore "$dir/upload.jks" -alias upload -keyalg RSA -keysize 2048 -validity 10000 \
      -storepass "$pass" -keypass "$pass" -dname "CN=Freio Labs, O=Freio Labs LLC" >/dev/null
    printf 'KNOWME_UPLOAD_PASSWORD=%s\n' "$pass" > "$dir/android-signing.env"
    chmod 600 "$dir/upload.jks" "$dir/android-signing.env"
    echo "Created the Play upload key in $dir. Back up that folder somewhere safe (a password manager works)."
