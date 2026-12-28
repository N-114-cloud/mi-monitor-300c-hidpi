#!/bin/bash
# macOS display diagnostics. No admin access, settings changes or background process.
set -eu
set -o pipefail
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
export LC_ALL=C
umask 077
cd "$(dirname "$0")"
report=$(mktemp "$PWD/闪屏记录-$(date +%Y%m%d-%H%M%S)-XXXXXX")
mv "$report" "$report.txt"
report="$report.txt"
{
    echo "检查时间 $(date '+%F %T %z')    macOS $(sw_vers -productVersion)"
    file=/Library/Displays/Contents/Resources/Overrides/DisplayVendorID-61a9/DisplayProductID-300c
    if [[ -e "$file" || -L "$file" ]]; then
        echo '小米显示配置文件存在，请核对版本。'
    else
        echo '未找到该型号的系统覆盖文件。'
    fi
    echo "系统 DisplayResolutionEnabled = $(defaults read /Library/Preferences/com.apple.windowserver DisplayResolutionEnabled 2>/dev/null || echo '未读到该键')"
    echo '当前屏幕与桌面模式'
    system_profiler SPDisplaysDataType | awk '/^        [^ ]+.*:$/ || /UI Looks like:|Resolution:|Main Display:|Mirror:|Rotation:|Online:/'
    echo '最近 5 分钟的显示事件（含所有屏幕，手动插拔与切换档位也会出现）'
    if ! /usr/bin/log show --last 5m --style compact --predicate '
       (process == "WindowServer" AND (
          eventMessage CONTAINS[c] "Inserting hotplug event" OR
          eventMessage CONTAINS[c] "Generating modes for display" OR
          eventMessage CONTAINS[c] "set digital mode" OR
          eventMessage CONTAINS[c] "setting mode " OR
          eventMessage CONTAINS[c] "for pipe reconfiguration"))
       OR (process == "kernel" AND (
          (eventMessage CONTAINS[c] "Removed transport!" AND eventMessage CONTAINS[c] "DisplayPort") OR
          eventMessage CONTAINS[c] "link training failed" OR
          eventMessage CONTAINS[c] "display underrun" OR
          eventMessage CONTAINS[c] "GPU Reset" OR eventMessage CONTAINS[c] "GPU panic" OR
          eventMessage CONTAINS[c] "DCP panic" OR
          (eventMessage CONTAINS[c] "modeset: fb" AND eventMessage CONTAINS[c] "is_dual=")))' |
       awk '/^[0-9][0-9][0-9][0-9]-/ {rows[n%250]=substr($0,1,300);n++}
            END{if(!n)print "未找到匹配记录，不能据此排除黑屏。"; if(n>250) print "匹配 "n" 条，仅显示最近 250 条。"; for(i=(n>250?n-250:0);i<n;i++)print rows[i%250]}'; then
        echo '系统日志读取失败，本次事件记录不完整。'
    fi
} > "$report"
cat "$report"
echo "记录已保存，仅保留在本机"
echo "$report"
