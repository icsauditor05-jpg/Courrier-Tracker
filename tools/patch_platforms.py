"""Run after `flutter create`: applies the few platform settings this app needs.
Safe to run on whichever platform folders exist (android and/or windows)."""
import os
import re

# ---------------- Android
man = "android/app/src/main/AndroidManifest.xml"
if os.path.exists(man):
    s = open(man, encoding="utf-8").read()
    perms = ""
    for p in ("INTERNET", "CAMERA", "VIBRATE"):
        if f"android.permission.{p}" not in s:
            perms += f'    <uses-permission android:name="android.permission.{p}"/>\n'
    if perms:
        s = s.replace("<application", perms + "    <application", 1)
    if "usesCleartextTraffic" not in s:
        s = s.replace("<application", '<application android:usesCleartextTraffic="true"', 1)  # PC is reached over plain http on the LAN
    s = re.sub(r'android:label="[^"]*"', 'android:label="Courier Desk"', s, count=1)
    open(man, "w", encoding="utf-8").write(s)

for gradle in ("android/app/build.gradle.kts", "android/app/build.gradle"):
    if os.path.exists(gradle):
        g = open(gradle, encoding="utf-8").read()
        g = re.sub(r"minSdk(Version)?\s*=?\s*flutter\.minSdkVersion", "minSdk = 24" if gradle.endswith("kts") else "minSdkVersion 24", g)
        # the release lint check crashes on some tool combinations and is not needed for the APK
        if "checkReleaseBuilds" not in g:
            if gradle.endswith("kts"):
                lint = "android {\n    lint {\n        checkReleaseBuilds = false\n        abortOnError = false\n    }\n"
            else:
                lint = "android {\n    lint {\n        checkReleaseBuilds false\n        abortOnError false\n    }\n"
            g = re.sub(r"android\s*\{\n", lint, g, count=1)
        open(gradle, "w", encoding="utf-8").write(g)

# ---------------- Windows
main_cpp = "windows/runner/main.cpp"
if os.path.exists(main_cpp):
    c = open(main_cpp, encoding="utf-8").read()
    c = re.sub(r'L"courier_desk"', 'L"Courier Desk"', c)
    c = re.sub(r"Size size\(1280, 720\)", "Size size(1360, 820)", c)
    open(main_cpp, "w", encoding="utf-8").write(c)

# generated sample test references a class that does not exist here
if os.path.exists("test/widget_test.dart"):
    os.remove("test/widget_test.dart")
print("platform settings applied")
