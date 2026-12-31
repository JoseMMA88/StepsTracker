#!/bin/bash
# Capture the actual simulator UI, including its localized sample history.
set -euo pipefail
device="${1:?Pass a simulator UUID}"
app="${2:?Pass the Debug simulator .app path}"
family="${3:?Pass iPhone, Duo, Watch or iPad}"
bundle=josemalagon.es.StepsTracker
case "$family" in
    iPhone|Duo|iPad) tabs=(today statistics progress settings) ;;
    Watch) bundle="$bundle.watchkitapp"; tabs=(today week) ;;
    *) exit 2 ;;
esac
[[ -d "$app" && "$(plutil -extract CFBundleIdentifier raw "$app/Info.plist")" == "$bundle" ]]
xcrun simctl bootstatus "$device" -b
xcrun simctl install "$device" "$app"
for lang in es en; do
    locale=es_ES
    if [[ "$lang" == en ]]; then locale=en_US; fi
    dir="release/screenshots/$lang/$family"
    mkdir -p "$dir"
    index=0
    for tab in "${tabs[@]}"; do
        index=$((index+1))
        flags=(-initialTab "$tab" -storeScreenshots)
        if [[ "$tab" == week ]]; then flags=(-ShowWatchWeek); fi
        xcrun simctl launch --terminate-running-process "$device" "$bundle" \
            -AppleLanguages "($lang)" -AppleLocale "$locale" "${flags[@]}"
        sleep "${CAPTURE_DELAY:-16}"
        xcrun simctl io "$device" screenshot --display="${CAPTURE_DISPLAY:-primary}" --type=jpeg "$dir/$index-$tab.jpg"
    done
done
