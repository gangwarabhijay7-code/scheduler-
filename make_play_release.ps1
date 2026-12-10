# Builds a Google Play-ready, signed .aab. Run from the project folder:
#   .\make_play_release.ps1 -Org com.yourname
param([Parameter(Mandatory = $true)][string]$Org, [string]$AppName = 'Scheduler')
$ErrorActionPreference = 'Stop'
function Run { & $args[0] @($args[1..($args.Length - 1)]); if ($LASTEXITCODE) { throw "Failed: $args" } }
if ($Org -like 'com.example*') { throw 'Google Play rejects com.example. Use your own, e.g. com.yourname' }

# 1. Fresh Android project from YOUR Flutter version (needs a current Flutter, 3.50 at the time of writing)
Run flutter --version
if (Test-Path android) { Rename-Item android ('android_old_' + (Get-Date -Format yyyyMMddHHmm)) }
Run flutter create --platforms=android --org $Org --project-name scheduler .
Remove-Item test\widget_test.dart -ErrorAction SilentlyContinue
Run flutter pub upgrade

# 2. Manifest: label, notifications
$mf = 'android\app\src\main\AndroidManifest.xml'
$x = Get-Content $mf -Raw
$x = $x -replace 'android:label="[^"]*"', ('android:label="' + $AppName + '"')
$x = $x -replace '<application', ('<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>' + "`n    " + '<uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>' + "`n    " + '<application')
$p = 'com.dexterous.flutterlocalnotifications.'
$recv = '<receiver android:exported="false" android:name="' + $p + 'ScheduledNotificationReceiver"/>' + "`n        " +
        '<receiver android:exported="false" android:name="' + $p + 'ScheduledNotificationBootReceiver"><intent-filter><action android:name="android.intent.action.BOOT_COMPLETED"/></intent-filter></receiver>' + "`n    " + '</application>'
$x = $x -replace '</application>', $recv
Set-Content $mf $x -NoNewline

# 3. Signing key (keep the .jks file and password safe and backed up)
$ks = Join-Path $HOME 'scheduler-upload.jks'
$keytool = (Get-Command keytool -ErrorAction SilentlyContinue).Source
if (-not $keytool) { $keytool = 'C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe' }
$sec = Read-Host 'Keystore password (min 6 characters; write it down)' -AsSecureString
$pw = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($sec))
if (-not (Test-Path $ks)) { Run $keytool -genkeypair -keystore $ks -alias upload -keyalg RSA -keysize 2048 -validity 10000 -storepass $pw -keypass $pw -dname "CN=$AppName" }
Set-Content android\key.properties ("storePassword=$pw`nkeyPassword=$pw`nkeyAlias=upload`nstoreFile=" + $ks.Replace('\', '/'))

# 4. Gradle: signing, target API 36, desugaring (needed by notifications)
$g = 'android\app\build.gradle.kts'
if (-not (Test-Path $g)) { throw "Expected $g. Send me android\app\build.gradle and I will adapt this script." }
$k = Get-Content $g -Raw
$k = "import java.util.Properties`nimport java.io.FileInputStream`n" + $k + @'

val keyProps = Properties().apply {
    val f = rootProject.file("key.properties")
    if (f.exists()) load(FileInputStream(f))
}

android {
    defaultConfig { targetSdk = 36 }
    compileOptions { isCoreLibraryDesugaringEnabled = true }
    signingConfigs {
        create("release") {
            keyAlias = keyProps["keyAlias"] as String?
            keyPassword = keyProps["keyPassword"] as String?
            storeFile = (keyProps["storeFile"] as String?)?.let { file(it) }
            storePassword = keyProps["storePassword"] as String?
        }
    }
    buildTypes {
        getByName("release") {
            signingConfig = signingConfigs.getByName("release")
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
        }
    }
}

dependencies { coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5") }
'@
Set-Content $g $k -NoNewline
# Keep rules so scheduled reminders also work in the shrunk release build
Set-Content android\app\proguard-rules.pro @'
-keep class com.google.gson.reflect.TypeToken
-keep class * extends com.google.gson.reflect.TypeToken
-keep public class * implements java.lang.reflect.Type
-keep class com.dexterous.** { *; }
'@
Add-Content .gitignore "`nandroid/key.properties`n*.jks"

# 5. Generate code and icons, then build
Run dart run build_runner build --delete-conflicting-outputs
Run dart run flutter_launcher_icons
Run flutter build appbundle --release
Write-Host "`nDone: build\app\outputs\bundle\release\app-release.aab" -ForegroundColor Green
