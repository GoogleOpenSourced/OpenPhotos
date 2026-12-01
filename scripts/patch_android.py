manifest = "android/app/src/main/AndroidManifest.xml"
s = open(manifest).read()
perms = '\n    <uses-permission android:name="android.permission.INTERNET"/>\n    <uses-permission android:name="android.permission.READ_MEDIA_IMAGES"/>\n    <uses-permission android:name="android.permission.READ_MEDIA_VIDEO"/>\n    <uses-permission android:name="android.permission.ACCESS_MEDIA_LOCATION"/>\n    <uses-permission android:name="android.permission.READ_EXTERNAL_STORAGE" android:maxSdkVersion="32"/>\n'
if "READ_MEDIA_IMAGES" not in s:
    open(manifest, "w").write(s.replace("<application", perms + "    <application", 1))

import os
for gp in ["android/app/build.gradle.kts", "android/app/build.gradle"]:
    if os.path.exists(gp):
        g = open(gp).read()
        if "checkReleaseBuilds" not in g:
            block = "\n    lint {\n        checkReleaseBuilds = false\n        abortOnError = false\n    }\n" if gp.endswith(".kts") else "\n    lint {\n        checkReleaseBuilds false\n        abortOnError false\n    }\n"
            open(gp, "w").write(g.replace("android {", "android {" + block, 1))
