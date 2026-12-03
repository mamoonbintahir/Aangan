#!/usr/bin/env bash
# Applies Aangan's release settings to the Gradle files that `flutter create`
# generates: final application ID, minSdk, and release signing from
# android/key.properties (falls back to debug signing when absent, which is
# fine for testing but NOT accepted by Google Play).
# Safe to run more than once. Run from mobile/.
set -euo pipefail
APP_ID="pk.aangan.app"
MIN_SDK=23

python3 - "$APP_ID" "$MIN_SDK" <<'PY'
import os, re, sys
app_id, min_sdk = sys.argv[1], sys.argv[2]
kts = 'android/app/build.gradle.kts'
groovy = 'android/app/build.gradle'
path = kts if os.path.exists(kts) else groovy
s = open(path).read()
if 'AANGAN_RELEASE_CONFIG' in s:
    print('already configured:', path); sys.exit(0)

if path.endswith('.kts'):
    s = re.sub(r'applicationId\s*=\s*"[^"]+"', f'applicationId = "{app_id}"', s)
    s = re.sub(r'minSdk\s*=\s*[^\n]+', f'minSdk = {min_sdk}', s)
    s = 'import java.util.Properties\nimport java.io.FileInputStream\n' + s
    loader = '''
// AANGAN_RELEASE_CONFIG
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}
'''
    s = s.replace('\nandroid {', loader + '\nandroid {', 1)
    signing = '''
    signingConfigs {
        create("release") {
            if (keystorePropertiesFile.exists()) {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }
'''
    signing += '''
    // Lint still runs in CI via `flutter analyze`; Android lint crashes on some
    // third-party plugins and must not block release builds.
    lint {
        checkReleaseBuilds = false
        abortOnError = false
    }
'''
    s = s.replace('\n    buildTypes {', signing + '\n    buildTypes {', 1)
    # Java 8+ APIs on older Android (required by flutter_local_notifications).
    s = s.replace('compileOptions {', 'compileOptions {\n        isCoreLibraryDesugaringEnabled = true', 1)
    s += '\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n}\n'
    s = re.sub(r'signingConfig\s*=\s*signingConfigs\.getByName\("debug"\)',
               'signingConfig = if (keystorePropertiesFile.exists()) signingConfigs.getByName("release") else signingConfigs.getByName("debug")', s)
else:
    s = re.sub(r'applicationId\s*=?\s*"[^"]+"', f'applicationId = "{app_id}"', s)
    s = re.sub(r'minSdk(Version)?\s*=?\s*[^\n]+', f'minSdk = {min_sdk}', s)
    loader = '''
// AANGAN_RELEASE_CONFIG
def keystoreProperties = new Properties()
def keystorePropertiesFile = rootProject.file('key.properties')
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(new FileInputStream(keystorePropertiesFile))
}
'''
    s = s.replace('\nandroid {', loader + '\nandroid {', 1)
    signing = '''
    signingConfigs {
        release {
            if (keystorePropertiesFile.exists()) {
                keyAlias keystoreProperties['keyAlias']
                keyPassword keystoreProperties['keyPassword']
                storeFile file(keystoreProperties['storeFile'])
                storePassword keystoreProperties['storePassword']
            }
        }
    }
'''
    signing += '''
    lintOptions {
        checkReleaseBuilds false
        abortOnError false
    }
'''
    s = s.replace('\n    buildTypes {', signing + '\n    buildTypes {', 1)
    s = s.replace('compileOptions {', 'compileOptions {\n        coreLibraryDesugaringEnabled true', 1)
    s += "\ndependencies {\n    coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.1.4'\n}\n"
    s = re.sub(r'signingConfig\s*=?\s*signingConfigs\.debug',
               'signingConfig = keystorePropertiesFile.exists() ? signingConfigs.release : signingConfigs.debug', s)
open(path, 'w').write(s)
print('configured', path)
PY
echo "--- resulting gradle file ---"
cat android/app/build.gradle.kts 2>/dev/null || cat android/app/build.gradle
