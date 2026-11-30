#!/bin/zsh
set -euo pipefail

MODULE_CACHE="/tmp/myforest-swift-module-cache"
TEST_BIN="/tmp/MyForestTestRunner"

cat > /tmp/MyForestTestEntry.swift <<EOF
import Foundation

@main
struct TestRunnerApp {
    @MainActor
    static func main() {
        let ok = MyForestTestSuite.runAll()
        exit(ok ? 0 : 1)
    }
}
EOF

swiftc \
    -module-cache-path "${MODULE_CACHE}" \
    -target arm64-apple-macosx14.0 \
    -parse-as-library \
    Sources/MyForest/Models/Models.swift \
    Sources/MyForest/Services/StorageService.swift \
    Sources/MyForest/Services/WindowAndAudioHelper.swift \
    Sources/MyForest/ViewModels/ForestStore.swift \
    Tests/MyForestTests/MyForestTests.swift \
    /tmp/MyForestTestEntry.swift \
    -o "${TEST_BIN}"

"${TEST_BIN}"
