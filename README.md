# PM Learn

Android app for learning project controls (Persian): lessons, flashcards, quizzes, and every WBS activity with its W.V% and W.F%.

**Install:** open [PM-Learn-2.0.0.apk](https://github.com/chobakk/pm-learn/raw/main/PM-Learn-2.0.0.apk) on the phone and allow installs from the browser when Android asks.

**Update:** every time the app is opened it reads `latest.json` in this repository, downloads a newer version in the background and then asks once to install it. The button "بررسی نسخه جدید" in "درباره" (About) checks by hand.

Works on Android 7 and newer. The app works offline. It uses the internet for updates and for the reports below.

**What is sent:** this app tells its developer the device's name, a device code, the app version and when the app was last used. If the app crashes, it sends a technical error report. Your own data is not sent. Text typed on the page "ارسال بازخورد" (feedback) is sent when you press send.

**Source:** the Flutter source is in [`app/`](app/), with the build steps in its README. Installed apps read `latest.json` and the APK files from the top folder of branch `main`, so keep them there.
