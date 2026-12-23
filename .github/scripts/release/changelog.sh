#!/usr/bin/env bash
# changelog.sh get <檔案> <版號>
# changelog.sh add <檔案> <版號> <Release Notes 檔>
#
# 讀寫 kotlin/CHANGELOG.md 裡一個版號的條目，也就是那一版的 Release Notes。
#
# - 條目是逐字等於「## <版號>」的那一行之後，到下一個以「## 」開頭的行或檔案結尾，不含前後的空行。
#   所以條目裡面的標題要用「### 」以下的層級。
# - get：把條目印到 stdout。沒有這個版號的條目、有兩個以上，或條目是空的時候失敗。
# - add：把條目加在第一個以「## 」開頭的行之前（也就是所有舊版號之前），還沒有任何條目時加在檔案最後；
#   其他行不變。已經有這個版號的條目、Release Notes 是空的，或裡面有以「## 」開頭的行時失敗。
# - 所有檢查都在印出或寫入之前完成：失敗時 stdout 為空、檔案不變、stderr 有訊息、退出碼 1。
#
# 訊息、版號的格式與暫存資料夾用 release-lib.sh 的函式。
#
# 寫法的限制：相容 bash 3.2，只用 BSD 與 GNU 都有的寫法。

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# shellcheck source-path=SCRIPTDIR
# shellcheck source=release-lib.sh
. "$script_dir/release-lib.sh" || exit 1

usage() {
  fail "用法：changelog.sh get <檔案> <版號>，或 changelog.sh add <檔案> <版號> <Release Notes 檔>"
}

# require_readable_file <檔案>
require_readable_file() {
  if [ ! -f "$1" ] || [ ! -r "$1" ]; then
    fail "找不到檔案，或讀不到：$(printable "$1")"
  fi
}

# require_version <版號>：格式檢查過之後只有數字與句點，才可以放進 awk 的 -v
require_version() {
  if ! [[ "$1" =~ $version_pattern ]]; then
    fail "版號不符合 MAJOR.MINOR.PATCH 的格式：$(printable "$1")"
  fi
}

# count_entries <檔案> <版號>：印出這個版號的條目有幾個
count_entries() {
  grep -c -x -F -- "## $2" "$1"
}

# trim_blank_lines：讀 stdin，去掉前後只有空白的行，中間的空行照留。LC_ALL=C 讓任何 byte 都原樣輸出
trim_blank_lines() {
  LC_ALL=C awk '
    /[^ \t\r]/ {
      for (i = 0; i < pending; i++) print blank[i]
      pending = 0
      started = 1
      print
      next
    }
    started { blank[pending++] = $0 }
  '
}

command_get() {
  if [ "$#" -ne 2 ]; then
    usage
  fi
  local file="$1" version="$2" count
  require_readable_file "$file"
  require_version "$version"

  count="$(count_entries "$file" "$version")"
  if [ "$count" != "1" ]; then
    fail "在 $(printable "$file") 找到 $count 個 $version 的條目，必須剛好一個（## ${version}）"
  fi
  create_work_dir
  LC_ALL=C awk -v heading="## $version" '
    $0 == heading { inside = 1; next }
    /^## / { inside = 0 }
    inside { print }
  ' "$file" | trim_blank_lines >"$work_dir/entry.md"
  if [ ! -s "$work_dir/entry.md" ]; then
    fail "$(printable "$file") 中 $version 的條目是空的"
  fi
  cat "$work_dir/entry.md"
}

command_add() {
  if [ "$#" -ne 3 ]; then
    usage
  fi
  local file="$1" version="$2" notes_file="$3"
  require_readable_file "$file"
  require_version "$version"
  require_readable_file "$notes_file"

  if [ "$(count_entries "$file" "$version")" != "0" ]; then
    fail "$(printable "$file") 已經有 $version 的條目"
  fi
  create_work_dir
  trim_blank_lines <"$notes_file" >"$work_dir/notes.md" || fail "無法讀取 $(printable "$notes_file")"
  if [ ! -s "$work_dir/notes.md" ]; then
    fail "Release Notes 是空的：$(printable "$notes_file")"
  fi
  if grep -q '^## ' "$work_dir/notes.md"; then
    fail "Release Notes 有以「## 」開頭的行，會被當成下一個版號的條目：$(printable "$notes_file")"
  fi

  # 條目的內容以檔案交給 awk，不放進 -v：-v 會解讀反斜線
  {
    printf '## %s\n\n' "$version"
    cat "$work_dir/notes.md"
  } >"$work_dir/entry.md" || fail "無法寫入暫存檔"
  LC_ALL=C awk -v entry_file="$work_dir/entry.md" '
    function print_entry(  line) {
      while ((getline line < entry_file) > 0) print line
      close(entry_file)
      added = 1
    }
    /^## / && !added { print_entry(); print "" }
    { print }
    END { if (!added) { print ""; print_entry() } }
  ' "$file" >"$work_dir/changelog.md" || fail "無法產生新的 $(printable "$file")"

  # 內容都準備好了才寫回去；用 cat 覆寫，檔案的權限不變
  cat "$work_dir/changelog.md" >"$file" || fail "無法寫入 $(printable "$file")"
}

subcommand="${1:-}"
if [ "$#" -gt 0 ]; then
  shift
fi
case "$subcommand" in
  get) command_get "$@" ;;
  add) command_add "$@" ;;
  *) usage ;;
esac
