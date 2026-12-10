#!/bin/sh
set -eu

fail() {
    printf '%s\n' "$*" >&2
    exit 1
}

case $0 in
    /*) script=$0 ;;
    *) script=$PWD/$0 ;;
esac
project=$(CDPATH= cd -P "${script%/*}/.." && pwd -P)
output=$project/dist/Clipback.app
identity=-

while [ "$#" -gt 0 ]; do
    case $1 in
        --output)
            [ "$#" -ge 2 ] && [ -n "$2" ] || fail 'Missing path for --output'
            output=$2
            shift 2
            ;;
        --identity)
            [ "$#" -ge 2 ] && [ -n "$2" ] || fail 'Missing identity for --identity'
            identity=$2
            shift 2
            ;;
        -h|--help)
            printf '%s\n' "Usage: $0 [--output PATH] [--identity IDENTITY]"
            exit 0
            ;;
        *) fail "Unknown option: $1" ;;
    esac
done

case $output in
    *.app) ;;
    *) fail 'Output must be a path ending in .app' ;;
esac
case $output in
    /*) ;;
    *) output=$PWD/$output ;;
esac

work=$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/clipboardmanager-build.XXXXXXXX")
stage=
lock=
published=false
cleanup() {
    if [ -n "$stage" ]; then
        if [ "$published" = false ] && [ -d "$stage/previous.app" ]; then
            if [ -e "$output" ] || [ -L "$output" ] || ! /bin/mv "$stage/previous.app" "$output"; then
                printf 'Previous app preserved at %s\n' "$stage/previous.app" >&2
                stage=
            fi
        fi
        if [ -n "$stage" ]; then
            /bin/rm -rf "$stage"
        fi
    fi
    if [ -n "$lock" ]; then
        /bin/rmdir "$lock"
    fi
    /bin/rm -rf "$work"
}
trap cleanup 0
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM

parent=${output%/*}
parent=${parent:-/}
/bin/mkdir -p "$parent"
parent=$(CDPATH= cd -P "$parent" && pwd -P)
output=${parent%/}/${output##*/}
lock_path=$output.build-lock
/bin/mkdir "$lock_path" || fail "Cannot lock output: $output"
lock=$lock_path

if [ -L "$output" ]; then
    fail "Refusing to replace a symbolic link: $output"
fi
if [ -e "$output" ]; then
    [ -d "$output" ] &&
        [ -x "$output/Contents/MacOS/ClipboardManager" ] &&
        [ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$output/Contents/Info.plist" 2>/dev/null)" = local.clipboardmanager.app ] ||
        fail "Refusing to replace an unrelated path: $output"
fi

/usr/bin/xcodebuild \
    -project "$project/ClipboardManager.xcodeproj" \
    -scheme ClipboardManager \
    -configuration Release \
    -destination 'platform=macOS' \
    -derivedDataPath "$work/DerivedData" \
    CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO \
    EXCLUDED_SOURCE_FILE_NAMES=build-app.sh \
    build

built=$work/DerivedData/Build/Products/Release/ClipboardManager.app
[ -x "$built/Contents/MacOS/ClipboardManager" ] || fail 'Release bundle is missing its executable'

stage=$(/usr/bin/mktemp -d "$parent/.clipboardmanager-stage.XXXXXXXX")
candidate=$stage/Clipback.app
/usr/bin/ditto "$built" "$candidate"
/bin/rm -f "$candidate/Contents/Resources/build-app.sh"
/usr/bin/codesign --force --sign "$identity" --timestamp=none "$candidate"
/usr/bin/codesign --verify --deep --strict "$candidate"

if [ -d "$output" ]; then
    /bin/mv "$output" "$stage/previous.app"
fi
/bin/mv "$candidate" "$output"
published=true
printf 'Built and signed %s\n' "$output"
