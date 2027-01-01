# PM Learn

Flutter app (Android) for learning project controls, in Persian: lessons, flashcards, quizzes, and every WBS activity with its W.V% and W.F%.

- `lib/logic.dart` text, search, marking (no widgets), `lib/store.dart` content, progress and the Android bridge, `lib/ui.dart` theme and shared pieces, `lib/learn.dart`, `lib/wbs.dart`, `lib/test.dart` pages.
- Content: edit `content/*.txt`, then `python3 -I tools/build_data.py` writes `assets/data.json` and `assets/wbs.json` (needs `ref/`, which is not in the repository).
- Test: `flutter analyze && flutter test`. The download code (`Net.java`): `javac -d /tmp/up android/app/src/main/java/com/chobakk/pmlearn/Net.java tools/UpTest.java && java -cp /tmp/up com.chobakk.pmlearn.UpTest`. Pictures of every page: `flutter test test/shots_test.dart --dart-define=OUT=/tmp/shots` (set `FLUTTER_ROOT`).
- Build (Flutter 3.50.4, Android SDK): put `release.jks` and `key.properties` in `android/`, raise `version` in `pubspec.yaml`, then
  `flutter build apk --release --target-platform android-arm,android-arm64`. One APK for both; `--split-per-abi` changes the version code and breaks later updates.
- Publish: on branch main, in the top folder of the repository (not in `app/`), put `PM-Learn-<version>.apk` next to `latest.json` and write version, file name, size in bytes and notes in `latest.json`. The app reads it from there.
