#!/usr/bin/env python3
"""Run once after `flutter create`: adds INTERNET permission, the https <queries> entry and sets the app name."""
import re, sys, pathlib
p = pathlib.Path('android/app/src/main/AndroidManifest.xml')
if not p.exists(): sys.exit('Run this from the project root after `flutter create`.')
s = p.read_text(encoding='utf-8')
if 'android.permission.INTERNET' not in s:
    s = s.replace('<manifest xmlns:android="http://schemas.android.com/apk/res/android">',
                  '<manifest xmlns:android="http://schemas.android.com/apk/res/android">\n    <uses-permission android:name="android.permission.INTERNET"/>', 1)
if '<queries>' not in s and '</manifest>' in s:
    s = s.replace('</manifest>', '    <queries>\n        <intent>\n            <action android:name="android.intent.action.VIEW"/>\n            <data android:scheme="https"/>\n        </intent>\n    </queries>\n</manifest>', 1)
s = re.sub(r'android:label="[^"]*"', 'android:label="SkyBase"', s, count=1)
p.write_text(s, encoding='utf-8'); print('Patched', p)
