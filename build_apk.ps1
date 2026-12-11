$env:PUB_CACHE = "D:\PubCache"
Set-Location "d:\Kersen\Antigravity\erp_mobile"
flutter build apk --release --target-platform android-arm64 --android-skip-build-dependency-validation
