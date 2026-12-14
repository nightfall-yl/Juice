#!/bin/zsh
set -euo pipefail

project_dir=${0:A:h:h}
build_dir="$project_dir/Build"
module_dir="$build_dir/Modules"
object_dir="$build_dir/Objects"
module_cache_dir="$build_dir/ModuleCache"
dist_dir="$project_dir/Dist"
app_dir="$dist_dir/Juice.app"
# Swift 6.2.4's Observation macro in the macOS 15.x SDKs is affected by
# swiftlang/swift#86778: @Observable expands generic parameter names as mangled
# Swift symbols ($s5Juice13...fMu1_), which the compiler rejects with
# "declaration name 'shouldNotifyObservers' is not covered by macro 'Observable'".
# The macOS 26 SDK ships a fixed Observation macro, so resolve the newest SDK
# instead of pinning 15.5. The deployment target below stays at 14.0.
sdk=$(xcrun --sdk macosx --show-sdk-path 2>/dev/null || true)
if [[ -z "$sdk" || ! -d "$sdk" ]]; then
    sdk="/Library/Developer/CommandLineTools/SDKs/MacOSX.sdk"
fi
target="arm64-apple-macosx14.0"
# 签名身份优先级：显式 JUICE_SIGNING_IDENTITY（Developer ID，严格无回退）
# > setup-signing.sh 生成的自签名证书（稳定身份，跨版本保住 TCC 权限）
# > 都找不到则警告后退回 ad-hoc。自签名不需要 Developer 账号，也不做公证。
requested_identity="${JUICE_SIGNING_IDENTITY:-}"
self_signed_identity="${JUICE_SIGN_IDENTITY:-Juice Self-Signed}"
signing_identity="-"
signing_options=(--timestamp=none)
using_developer_id=0
if [[ -n "$requested_identity" ]]; then
    if ! security find-identity -v -p codesigning | grep -F -- "$requested_identity" >/dev/null; then
        print -u2 "Requested signing identity is not available. No ad-hoc fallback."
        exit 1
    fi
    signing_identity="$requested_identity"
    signing_options=(--timestamp --options runtime)
    using_developer_id=1
elif security find-identity -p codesigning 2>/dev/null | grep -F "\"$self_signed_identity\"" >/dev/null; then
    # 注意：这里不能用 -v。自签名证书不受系统信任，-v 只列 valid identities，
    # 会把它过滤掉；不带 -v 才会列出（标注 CSSMERR_TP_NOT_TRUSTED，属正常）。
    signing_identity="$self_signed_identity"
    print -u2 "Self-signed identity '$signing_identity': stable TCC permissions across updates; no Apple notarization."
else
    print -u2 "Warning: signing identity '$self_signed_identity' not found; falling back to ad-hoc signing. Bluetooth/TCC permissions will reset after each update. Run BuildSupport/setup-signing.sh to enable stable signing."
fi
if [[ "$signing_identity" == "-" && "${JUICE_RELEASE_BUILD:-0}" == "1" ]]; then
    print -u2 "Release build requires a signing identity: run BuildSupport/setup-signing.sh (self-signed) or set JUICE_SIGNING_IDENTITY (Developer ID)."
    exit 1
fi

if [[ ! -d "$sdk" ]]; then
    sdk=$(xcrun --sdk macosx --show-sdk-path)
fi

mkdir -p "$module_dir" "$object_dir" "$module_cache_dir" "$dist_dir"

clang \
    -c "$project_dir/Vendor/SMCKit/Sources/SMC/smc.c" \
    -I "$project_dir/Vendor/SMCKit/Sources/SMC/include" \
    -isysroot "$sdk" \
    -mmacosx-version-min=14.0 \
    -fmodules \
    -fmodules-cache-path="$module_cache_dir" \
    -o "$object_dir/smc.o"

swiftc \
    -parse-as-library \
    -emit-module \
    -emit-module-path "$module_dir/SMCKit.swiftmodule" \
    -emit-library \
    -static \
    -module-name SMCKit \
    "$project_dir"/Vendor/SMCKit/Sources/SMCKit/*.swift \
    -I "$project_dir/Vendor/SMCKit/Sources/SMC/include" \
    -sdk "$sdk" \
    -target "$target" \
    -module-cache-path "$module_cache_dir" \
    -o "$build_dir/libSMCKit.a"

swiftc \
    -parse-as-library \
    -emit-module \
    -emit-module-path "$module_dir/Defaults.swiftmodule" \
    -emit-library \
    -static \
    -module-name Defaults \
    "$project_dir"/Vendor/Defaults/Sources/Defaults/*.swift \
    -sdk "$sdk" \
    -target "$target" \
    -module-cache-path "$module_cache_dir" \
    -o "$build_dir/libDefaults.a"

swiftc \
    -parse-as-library \
    -emit-module \
    -emit-module-path "$module_dir/JuiceShared.swiftmodule" \
    -emit-library \
    -static \
    -module-name JuiceShared \
    "$project_dir"/Shared/*.swift \
    -sdk "$sdk" \
    -target "$target" \
    -module-cache-path "$module_cache_dir" \
    -o "$build_dir/libJuiceShared.a"

swiftc \
    -parse-as-library \
    -emit-module \
    -emit-module-path "$module_dir/smc_power.swiftmodule" \
    -emit-library \
    -static \
    -module-name smc_power \
    "$project_dir"/SMCPower/*.swift \
    -I "$module_dir" \
    -I "$project_dir/Vendor/SMCKit/Sources/SMC/include" \
    -sdk "$sdk" \
    -target "$target" \
    -module-cache-path "$module_cache_dir" \
    -o "$build_dir/libsmc_power.a"

app_sources=("$project_dir"/Juice/**/*.swift)

swiftc \
    -parse-as-library \
    -swift-version 5 \
    -strict-concurrency=minimal \
    -module-name Juice \
    "${app_sources[@]}" \
    -I "$module_dir" \
    -L "$build_dir" \
    -lDefaults \
    -lJuiceShared \
    -lsmc_power \
    -lSMCKit \
    "$object_dir/smc.o" \
    -I "$project_dir/Vendor/SMCKit/Sources/SMC/include" \
    -framework AppKit \
    -framework SwiftUI \
    -framework IOKit \
    -framework CoreBluetooth \
    -framework ServiceManagement \
    -sdk "$sdk" \
    -target "$target" \
    -module-cache-path "$module_cache_dir" \
    -o "$build_dir/Juice"

swiftc \
    -swift-version 5 \
    -strict-concurrency=minimal \
    -module-name JuiceReader \
    "$project_dir/Helper/Helper.swift" \
    "$project_dir/Helper/main.swift" \
    -I "$module_dir" \
    -L "$build_dir" \
    -lJuiceShared \
    -lsmc_power \
    -lSMCKit \
    "$object_dir/smc.o" \
    -I "$project_dir/Vendor/SMCKit/Sources/SMC/include" \
    -framework Foundation \
    -framework IOKit \
    -sdk "$sdk" \
    -target "$target" \
    -module-cache-path "$module_cache_dir" \
    -o "$build_dir/JuiceReader"

swiftc \
    -swift-version 5 \
    -strict-concurrency=minimal \
    -module-name JuiceControl \
    "$project_dir/ChargingHelper/ChargingHelper.swift" \
    "$project_dir/ChargingHelper/main.swift" \
    -I "$module_dir" \
    -L "$build_dir" \
    -lJuiceShared \
    -lsmc_power \
    -lSMCKit \
    "$object_dir/smc.o" \
    -I "$project_dir/Vendor/SMCKit/Sources/SMC/include" \
    -framework Foundation \
    -framework IOKit \
    -framework Security \
    -sdk "$sdk" \
    -target "$target" \
    -module-cache-path "$module_cache_dir" \
    -o "$build_dir/JuiceControl"

swiftc \
    -swift-version 5 \
    "$project_dir/CLI/main.swift" \
    -framework Foundation \
    -sdk "$sdk" \
    -target "$target" \
    -module-cache-path "$module_cache_dir" \
    -o "$build_dir/JuiceCLI"

swiftc \
    -swift-version 5 \
    "$project_dir/UpdaterHelper/main.swift" \
    -framework Foundation \
    -sdk "$sdk" \
    -target "$target" \
    -module-cache-path "$module_cache_dir" \
    -o "$build_dir/JuiceUpdater"

if [[ -e "$app_dir" ]]; then
    previous_app="$dist_dir/Juice.previous.$(date +%Y%m%d%H%M%S).app"
    mv "$app_dir" "$previous_app"
fi

mkdir -p \
    "$app_dir/Contents/MacOS" \
    "$app_dir/Contents/Resources" \
    "$app_dir/Contents/XPCServices/com.juice.app.reader.xpc/Contents/MacOS"

cp "$build_dir/Juice" "$app_dir/Contents/MacOS/Juice"
cp "$project_dir/BuildSupport/Info.plist" "$app_dir/Contents/Info.plist"
cp "$project_dir/LICENSE" "$app_dir/Contents/Resources/LICENSE.txt"
cp "$project_dir/THIRD_PARTY_NOTICES.md" "$app_dir/Contents/Resources/THIRD_PARTY_NOTICES.md"
cp "$project_dir/BuildSupport/install_local_control.sh" "$app_dir/Contents/Resources/install_local_control.sh"
cp "$build_dir/JuiceCLI" "$app_dir/Contents/Resources/juice"
cp "$build_dir/JuiceUpdater" "$app_dir/Contents/Resources/JuiceUpdater"
cp "$project_dir/BuildSupport/SettingsBadge.png" "$app_dir/Contents/Resources/SettingsBadge.png"

reader_dir="$app_dir/Contents/XPCServices/com.juice.app.reader.xpc"
cp "$build_dir/JuiceReader" "$reader_dir/Contents/MacOS/JuiceReader"
cp "$project_dir/BuildSupport/ReaderInfo.plist" "$reader_dir/Contents/Info.plist"

cp "$build_dir/JuiceControl" "$app_dir/Contents/MacOS/JuiceControl"

# Single source of truth for the local service identity:
# Shared/LocalControlIdentity.swift. Render the launchd manifest from those
# constants so install_local_control.sh stays data-driven (it derives label,
# helper destination and plist path from this file at install time).
identity_file="$project_dir/Shared/LocalControlIdentity.swift"
identity_label=$(sed -n 's/.*static let label = "\(.*\)"/\1/p' "$identity_file")
identity_directory=$(sed -n 's/.*static let directory = "\(.*\)"/\1/p' "$identity_file")
boot_label=$(sed -n 's/.*static let bootLabel = "\(.*\)"/\1/p' "$identity_file")
if [[ -z "$identity_label" || -z "$identity_directory" || -z "$boot_label" ]]; then
    print -u2 "build_app.sh: could not parse LocalControlIdentity constants"
    exit 1
fi
if [[ "$identity_label" != *.local ]]; then
    print -u2 "build_app.sh: unexpected LocalControlIdentity.label format: $identity_label"
    exit 1
fi
# Data-driven guard: the installer must contain no hardcoded service label —
# it resolves everything from the manifest rendered below.
if grep -q "$identity_label" "$project_dir/BuildSupport/install_local_control.sh"; then
    print -u2 "build_app.sh: install_local_control.sh hardcodes the service label; keep it data-driven"
    exit 1
fi
launchd_manifest="$app_dir/Contents/Resources/install-launchd.plist"
cat > "$launchd_manifest" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>Label</key><string>$identity_label</string>
<key>ProgramArguments</key><array><string>$identity_directory/JuiceControl</string><string>--local-service</string></array>
<key>MachServices</key><dict><key>$identity_label</key><true/></dict>
<key>RunAtLoad</key><false/>
</dict></plist>
PLIST
plutil -lint "$launchd_manifest" >/dev/null
for required_key in "$identity_label" "$identity_directory/JuiceControl" "<key>MachServices</key>"; do
    grep -q "$required_key" "$launchd_manifest" || {
        print -u2 "build_app.sh: rendered launchd manifest is missing $required_key"
        exit 1
    }
done

# Boot-time one-shot restore. Separate label and manifest from the on-demand
# MachService daemon so launchd can run it at boot with --restore-on-boot
# without changing how the GUI reconnects after login. It applies the persisted
# policy once and exits; no MachServices, no KeepAlive, no daemon residency.
boot_manifest="$app_dir/Contents/Resources/install-boot-restore.plist"
cat > "$boot_manifest" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>Label</key><string>$boot_label</string>
<key>ProgramArguments</key><array><string>$identity_directory/JuiceControl</string><string>--restore-on-boot</string></array>
<key>RunAtLoad</key><true/>
</dict></plist>
PLIST
plutil -lint "$boot_manifest" >/dev/null
for required_key in "$boot_label" "$identity_directory/JuiceControl" "<string>--restore-on-boot</string>" "<key>RunAtLoad</key><true/>"; do
    grep -q -- "$required_key" "$boot_manifest" || {
        print -u2 "build_app.sh: rendered boot-restore manifest is missing $required_key"
        exit 1
    }
done

cp \
    "$project_dir/BuildSupport/Juice.icns" \
    "$app_dir/Contents/Resources/Juice.icns"

codesign \
    --force \
    --sign "$signing_identity" \
    "${signing_options[@]}" \
    --identifier com.juice.app.updater \
    "$app_dir/Contents/Resources/JuiceUpdater"
codesign \
    --force \
    --sign "$signing_identity" \
    "${signing_options[@]}" \
    --identifier com.juice.app.control \
    "$app_dir/Contents/MacOS/JuiceControl"
codesign \
    --force \
    --sign "$signing_identity" \
    "${signing_options[@]}" \
    --identifier com.juice.app.reader \
    "$reader_dir"
codesign \
    --force \
    --sign "$signing_identity" \
    "${signing_options[@]}" \
    --identifier com.juice.app \
    "$app_dir"

codesign --verify --deep --strict --verbose=2 "$app_dir"
if [[ "${JUICE_RELEASE_BUILD:-0}" == "1" ]]; then
    for signed_component in "$app_dir" "$app_dir/Contents/MacOS/JuiceControl"; do
        if [[ "$using_developer_id" == "1" ]]; then
            codesign --verify --strict -R '=anchor apple generic and certificate leaf[field.1.2.840.113635.100.6.1.13] exists' "$signed_component"
        else
            # 自签名证书没有 Apple Developer ID 的 OID，Developer ID 专属校验
            # 必然失败。改为校验它确实带我们指定的签名身份，而非 adhoc。
            codesign --verify --strict "$signed_component"
            # -dv 默认详细级别不输出 Authority= 行，必须 --verbose=4。
            actual_identity=$(codesign -dv --verbose=4 "$signed_component" 2>&1 | sed -n 's/^Authority=//p' | head -1)
            test "$actual_identity" = "$self_signed_identity" || {
                print -u2 "Release build: component not signed by '$self_signed_identity' (got '$actual_identity')."
                exit 1
            }
        fi
    done
fi

# Each build replaces the bundle under a new inode. Finder/IconServices keys
# its thumbnail cache on the bundle identity, so without re-registration it
# keeps serving the stale (often blank generic) icon from the previous bundle.
/usr/bin/touch "$app_dir"
lsregister="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
if [[ -x "$lsregister" ]]; then
    "$lsregister" -f "$app_dir" >/dev/null 2>&1 || true
fi

# ---------------------------------------------------------------------------
# Distribution artifacts
#
# The signed app is ready. Emit the two updater-facing files the in-app updater
# consumes: a zip of the app and a SHA256SUMS file.
#
# IMPORTANT: Juice's updater (UpdateService.sha256(for:in:)) matches the
# checksum line's filename field against "Juice-<version>-macOS-arm64.zip".
# The checksum file MUST therefore carry the BARE asset name. Generate it from
# inside $dist_dir so `shasum` records no directory prefix (a "Dist/..." prefix
# previously caused "发行版没有提供 SHA-256 校验值，已拒绝安装").
# ---------------------------------------------------------------------------
dist_version=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$app_dir/Contents/Info.plist")

# Keep Finder / AppleDouble metadata out of the archive.
find "$app_dir" -name '.DS_Store' -delete
find "$app_dir" -name '._*' -delete

dist_zip="$dist_dir/Juice-$dist_version-macOS-arm64.zip"
rm -f "$dist_zip"
ditto -c -k --keepParent "$app_dir" "$dist_zip"

# Subshell keeps the working directory change local to this step.
( cd "$dist_dir" && shasum -a 256 "Juice-$dist_version-macOS-arm64.zip" > "SHA256SUMS-$dist_version.txt" )

echo "$app_dir"
echo "Distribution artifacts:"
echo "  $dist_zip"
echo "  $dist_dir/SHA256SUMS-$dist_version.txt"
