# Build
flutter create --org com.smartmoney --project-name smart_money .   # run once in this folder
# Android: set minSdkVersion 21 (android/app/build.gradle). No INTERNET permission needed.
flutter pub get
flutter run
flutter build apk --release        # build/app/outputs/flutter-apk/app-release.apk
