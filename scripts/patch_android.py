manifest = "android/app/src/main/AndroidManifest.xml"
s = open(manifest).read()
perms = '\n    <uses-permission android:name="android.permission.INTERNET"/>\n    <uses-permission android:name="android.permission.READ_MEDIA_IMAGES"/>\n    <uses-permission android:name="android.permission.READ_MEDIA_VIDEO"/>\n    <uses-permission android:name="android.permission.ACCESS_MEDIA_LOCATION"/>\n    <uses-permission android:name="android.permission.READ_EXTERNAL_STORAGE" android:maxSdkVersion="32"/>\n'
if "READ_MEDIA_IMAGES" not in s:
    open(manifest, "w").write(s.replace("<application", perms + "    <application", 1))
