#!/bin/zsh
set -euo pipefail

APP_NAME="MyForest"
BUNDLE_ID="com.personal.myforest"
BUILD_DIR="build"
APP_BUNDLE="${BUILD_DIR}/${APP_NAME}.app"
CONTENTS_DIR="${APP_BUNDLE}/Contents"
MACOS_DIR="${CONTENTS_DIR}/MacOS"
RESOURCES_DIR="${CONTENTS_DIR}/Resources"
MODULE_CACHE="/tmp/myforest-swift-module-cache"

echo "🔨 Compilando ${APP_NAME} (Release)..."
rm -rf "${APP_BUNDLE}"
mkdir -p "${MACOS_DIR}" "${RESOURCES_DIR}"

swiftc \
    -O \
    -module-cache-path "${MODULE_CACHE}" \
    -target arm64-apple-macosx14.0 \
    -parse-as-library \
    Sources/MyForest/Models/Models.swift \
    Sources/MyForest/Services/StorageService.swift \
    Sources/MyForest/Services/WindowAndAudioHelper.swift \
    Sources/MyForest/Services/SnapshotExporter.swift \
    Sources/MyForest/ViewModels/ForestStore.swift \
    Sources/MyForest/Views/Components/TreeIllustrationView.swift \
    Sources/MyForest/Views/Components/IsometricForestCanvas.swift \
    Sources/MyForest/Views/Components/TaskEditorModalView.swift \
    Sources/MyForest/Views/TimerView.swift \
    Sources/MyForest/Views/TodoListView.swift \
    Sources/MyForest/Views/ForestOverviewView.swift \
    Sources/MyForest/Views/TasksAnalyticsView.swift \
    Sources/MyForest/Views/MainWindowView.swift \
    Sources/MyForest/Views/MenuBarPopoverView.swift \
    Sources/MyForest/MyForestApp.swift \
    -o "${MACOS_DIR}/${APP_NAME}"

chmod +x "${MACOS_DIR}/${APP_NAME}"

cat > "${CONTENTS_DIR}/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>es</string>
    <key>CFBundleExecutable</key>
    <string>${APP_NAME}</string>
    <key>CFBundleIdentifier</key>
    <string>${BUNDLE_ID}</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>${APP_NAME}</string>
    <key>CFBundleDisplayName</key>
    <string>${APP_NAME}</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
</dict>
</plist>
EOF

echo "✅ Bundle creado exitosamente en: ${APP_BUNDLE}"
