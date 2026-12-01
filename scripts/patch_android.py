import glob, os

manifest = "android/app/src/main/AndroidManifest.xml"
s = open(manifest, encoding="utf-8").read()
s = s.replace('android:label="openphotos"', 'android:label="OpenPhotos"')

perms = """
    <uses-permission android:name="android.permission.INTERNET"/>
    <uses-permission android:name="android.permission.USE_BIOMETRIC"/>
    <uses-permission android:name="android.permission.READ_MEDIA_IMAGES"/>
    <uses-permission android:name="android.permission.READ_MEDIA_VIDEO"/>
    <uses-permission android:name="android.permission.ACCESS_MEDIA_LOCATION"/>
    <uses-permission android:name="android.permission.READ_EXTERNAL_STORAGE" android:maxSdkVersion="32"/>
"""
if "READ_MEDIA_IMAGES" not in s:
    s = s.replace("<application", perms + "    <application", 1)
if "usesCleartextTraffic" not in s:
    s = s.replace("<application", '<application android:usesCleartextTraffic="true"', 1)
open(manifest, "w", encoding="utf-8").write(s)

for f in glob.glob("android/app/src/main/kotlin/**/MainActivity.kt", recursive=True):
    txt = open(f, encoding="utf-8").read()
    txt = txt.replace("FlutterActivity", "FlutterFragmentActivity")
    if "enableEdgeToEdge" not in txt:
        txt = txt.replace(
            "import io.flutter.embedding.android.FlutterFragmentActivity",
            "import android.os.Bundle\nimport androidx.activity.enableEdgeToEdge\nimport io.flutter.embedding.android.FlutterFragmentActivity"
        )
        if "override fun onCreate" not in txt:
            txt = txt.replace(
                "class MainActivity : FlutterFragmentActivity()",
                "class MainActivity : FlutterFragmentActivity() {\n    override fun onCreate(savedInstanceState: Bundle?) {\n        enableEdgeToEdge()\n        super.onCreate(savedInstanceState)\n    }\n}"
            ).replace("{}", "")
    open(f, "w", encoding="utf-8").write(txt)

edge_items = """
        <item name="android:navigationBarColor">@android:color/transparent</item>
        <item name="android:statusBarColor">@android:color/transparent</item>
        <item name="android:windowLayoutInDisplayCutoutMode">shortEdges</item>
        <item name="android:enforceNavigationBarContrast">false</item>
        <item name="android:enforceStatusBarContrast">false</item>"""

for sp in glob.glob("android/app/src/main/res/values*/styles.xml"):
    st = open(sp, encoding="utf-8").read()
    if "enforceNavigationBarContrast" not in st:
        st = st.replace("</style>", edge_items + "\n    </style>", 1)
        open(sp, "w", encoding="utf-8").write(st)

for gp in ["android/app/build.gradle.kts", "android/app/build.gradle"]:
    if os.path.exists(gp):
        g = open(gp, encoding="utf-8").read()
        if "checkReleaseBuilds" not in g:
            block = "\n    lint {\n        checkReleaseBuilds = false\n        abortOnError = false\n    }\n" if gp.endswith(".kts") else "\n    lint {\n        checkReleaseBuilds false\n        abortOnError false\n    }\n"
            open(gp, "w", encoding="utf-8").write(g.replace("android {", "android {" + block, 1))
