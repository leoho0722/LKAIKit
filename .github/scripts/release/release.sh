#!/usr/bin/env bash
# release.sh：合併到 main 之後的自動發版流程。不收引數，在 git repo 的根目錄執行。
# 退出碼 0 表示已發佈、沒有可發佈的變更或 dry run 完成，1 表示失敗。
#
# 流程：
#   1. 選擇模式，解析供應商與模型，以及 fallback 的供應商與模型（兩個都沒有設定時不啟用；只設一個時失敗；
#      和主要的相同時這次不使用）。
#   2. 讀取 HEAD 的版號，列出版本 tag，版號不合格式或有更大的 tag 時失敗。
#   3. 目前版號的 tag 存在時：
#      - 以 gh release list 檢查它有沒有 Release，沒有就補建：請 AI 撰寫那個 tag 的 Release Notes
#        （範圍是比它小、而且是它祖先的最高版本 tag 到它），release 模式以 --verify-tag 建立 Release，
#        dry run 只保留文字給報告。
#      - 沒有新的 commit，或 tag 之後沒有會發版的檔案（release_relevant_patterns）的變更，就沒有可發佈的變更，
#        以 0 結束；
#        否則是升版。
#      tag 不存在時照原樣發佈。
#   4. 升版時請 AI 判斷升級等級，由 next-version.sh 算出新版號。
#   5. 請 AI 撰寫這次的 Release Notes。
#   6. dry run 在這裡結束：印出計畫與 Release Notes，以 0 結束，不改任何東西。
#   7. 正式發版：
#      - 升版：修改版號、重新建置並以 --show-bin-path 資料夾中的 lkai -v 確認，以 github-actions[bot]
#        的身分 commit 版號檔，在這個 commit 建立 tag，以一次 atomic push 推上 remote 的 branch 與 tag。
#      - 照原樣發佈：在 HEAD 建立 tag，只推 tag。
#   8. 以 --verify-tag 建立這個版號的 Release。
#   9. 以 0 結束。
# 所有會失敗的檢查（AI 的回答、修改版號、重新建置）都在寫入 remote 之前；失敗時 repo 的狀態見 design
# 的「失敗時的狀態」：補建的 Release 保留，其餘沒有改變；push 之後建立 Release 失敗時，remote 已有 commit
# 與 tag，下一次執行會補建 Release。
#
# 報告、AI 請求的 fallback、AI 文字的保護、錯誤處理的慣例與環境變數，都和 Kotlin 版的 kotlin-release.sh 相同，
# 說明與程式在 release-lib.sh。報告（write_report）中這個 script 用到的行：
#   模式、供應商、模型、fallback 供應商、fallback 模型、改用 fallback 的請求、計畫、升級等級、上一版、新版號、補建的 Release、失敗的步驟
# fallback 的三行只在啟用 fallback 時印；改用 fallback 的請求只在有請求改用 fallback 時印
#
# 寫法的限制：相容 bash 3.2，只用 BSD 與 GNU 都有的寫法。

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# shellcheck source-path=SCRIPTDIR
# shellcheck source=release-lib.sh
. "$script_dir/release-lib.sh" || exit 1

version_file="Sources/LKAICore/LKAIKitInfo.swift"
# 會發版的檔案：組成 Swift Package、lkai 與 setup action 的檔案。目前版號的 tag 之後沒有改到符合這些 pattern 的
# 檔案時，沒有可發佈的變更；其他檔案（包含 Kotlin 版的 kotlin/）都是不發版的檔案。
# - 和 .github/workflows/release.yml 的 paths 寫成同樣的清單，順序也相同：paths 決定要不要開 runner，這裡決定
#   要不要發版，手動觸發（workflow_dispatch）不經過 paths。tests/test-release.sh 檢查兩份清單相同。
# - 陣列中一行一條，寫成兩個空格加 '<pattern>'，不放註解與空行，測試才讀得到每一條。
# - 每一條以 :(glob)<pattern> 交給 git diff。只有兩種形狀可以照抄：檔案的完整路徑（不以 / 開頭或結尾，
#   不含 // 與 . 或 .. 的路徑片段，也不含 * ? + [ ] !），以及以 /** 結尾的資料夾。資料夾要寫成 <資料夾>/**：
#   git 把資料夾名稱或以 / 結尾的路徑當成整個資料夾，GitHub 只比對名稱相同的檔案。其他形狀在 GitHub 與 git 的
#   語意不同或沒有查證，要另外換算並擴充測試（見 docs/releasing.md 5.2）。
release_relevant_patterns=(
  'Sources/**'
  'Package.swift'
  'Package.resolved'
  'action.yml'
)

# ---------------------------------------------------------------------------
# 第 1 步：選擇模式，解析供應商與模型
# ---------------------------------------------------------------------------

select_mode

current_step="解析供應商與模型"
resolve_provider_and_model

# ---------------------------------------------------------------------------
# 第 2 步：讀取版號
# ---------------------------------------------------------------------------

current_step="讀取版號"

create_work_dir

# 目前的版號是 HEAD 的檔案內容，不是工作目錄的；讀法和 package-version.sh 修改它時用同一個規則
git show "HEAD:$version_file" >"$work_dir/LKAIKitInfo.swift" ||
  fail "無法讀取 HEAD 的 $version_file"
current_version="$("$BASH" "$script_dir/package-version.sh" get "$work_dir/LKAIKitInfo.swift")" ||
  fail "讀不到 HEAD 的版號（${version_file}）"

# 版本 tag 是名稱符合版號格式的 tag；有比目前版號更大的就失敗
load_version_tags
fail_if_a_greater_tag_exists "$current_version"

# ---------------------------------------------------------------------------
# 第 3 步：選擇計畫
# ---------------------------------------------------------------------------

find_version_tag_commit "$current_version"
current_tag_commit="$version_tag_commit"
if [ -n "$current_tag_commit" ]; then
  # 目前版號的 tag 已存在：先檢查它有沒有 Release，沒有就補建，再照常判斷之後的變更
  current_step="檢查 Release"
  if ! has_release "$current_version"; then
    # 補建：撰寫這個 tag 的 Release Notes，範圍是比它小、而且是它祖先的最高版本 tag 到這個 tag。
    # release 模式以 --verify-tag 建立 Release；dry run 只保留文字給報告，不建立
    current_step="補建 Release"
    repair_previous="$(highest_ancestor_tag "$current_tag_commit" "$current_version")" ||
      fail "無法找出補建的 Release 的上一版"
    "$BASH" "$script_dir/make-prompt.sh" release-notes "$repair_previous" "refs/tags/$current_version" "$current_version" \
      >"$work_dir/repair-notes.md" ||
      fail "無法產生補建用的 Release Notes 的 prompt"
    ask_release_notes "$work_dir/repair-notes.md" "$work_dir/repair-notes.out" "補建用的 "
    if [ "$mode" = "release" ]; then
      gh release create "$current_version" --verify-tag --title "$current_version" --notes-file "$work_dir/repair-notes.out" ||
        fail "無法補建 Release ${current_version}（gh release create 失敗）"
    fi
    repaired_tag="$current_version"
    repair_notes_for_report="$(cat "$work_dir/repair-notes.out")"
  fi
  # 沒有新的 commit，或 tag 之後沒有會發版的檔案（release_relevant_patterns）的變更時，沒有可發佈的變更
  commits_after_tag="$(git rev-list --count "$current_tag_commit..HEAD")" ||
    fail "無法比較 tag $current_version 與 HEAD"
  list_release_relevant_changes "$current_tag_commit" HEAD ||
    fail "無法比較 tag $current_version 與 HEAD 的檔案"
  if [ "$commits_after_tag" = "0" ] || [ -z "$release_relevant_changes" ]; then
    plan="nothing-to-release"
    nothing_to_release="true"
    exit 0
  fi
  plan="version-bump"
  previous_version="$current_version"
  previous_version_known="true"
else
  # 目前版號還沒有 tag：照原樣發佈。上一版是 HEAD 的祖先中最高的版本 tag，沒有就是沒有上一版
  plan="release-as-is"
  next_version="$current_version"
  previous_version="$(highest_ancestor_tag HEAD)" || fail "無法找出上一版"
  previous_version_known="true"
fi

# ---------------------------------------------------------------------------
# 第 4 步：判斷升級等級（只有升版）
# ---------------------------------------------------------------------------

if [ "$plan" = "version-bump" ]; then
  current_step="判斷升級等級"

  "$BASH" "$script_dir/make-prompt.sh" bump-level "$previous_version" HEAD >"$work_dir/bump-level.md" ||
    fail "無法產生升級等級的 prompt"
  ask_bump_level "$work_dir/bump-level.md" "$work_dir/bump-level.out"

  next_version="$("$BASH" "$script_dir/next-version.sh" "$current_version" "$bump_level")" ||
    fail "無法由 $current_version 與 $bump_level 計算新版號"
fi

# ---------------------------------------------------------------------------
# 第 5 步：撰寫 Release Notes
# ---------------------------------------------------------------------------

current_step="撰寫 Release Notes"

"$BASH" "$script_dir/make-prompt.sh" release-notes "$previous_version" HEAD "$next_version" >"$work_dir/release-notes.md" ||
  fail "無法產生 Release Notes 的 prompt"
ask_release_notes "$work_dir/release-notes.md" "$work_dir/release-notes.out"

# ---------------------------------------------------------------------------
# 第 6 步：dry run 在這裡結束
# ---------------------------------------------------------------------------

# 退出碼是 0 時，報告在各行之後接這次的 Release Notes（dry run 是「將會建立」的那一份）
release_notes_for_report="$(cat "$work_dir/release-notes.out")"

# dry run：印出計畫與 Release Notes（由 EXIT trap 的報告），以 0 結束。
# 到這裡什麼都沒有改：沒有修改檔案、沒有 commit 與 tag、沒有 push、沒有呼叫 gh release create
if [ "$mode" = "dry-run" ]; then
  exit 0
fi

# ---------------------------------------------------------------------------
# 第 7 步：升版時修改版號、重新建置、commit 與 tag；然後推送
# ---------------------------------------------------------------------------

# restore_version_file：把版號檔還原成 HEAD 的內容。修改版號或重新建置失敗時，在失敗之前呼叫，
# 讓工作目錄回到原來的樣子。還原失敗時只警告，原本的失敗照常結束
restore_version_file() {
  git checkout -q HEAD -- "$version_file" ||
    warning_line "無法把 ${version_file} 還原成 HEAD 的內容，請檢查工作目錄"
}

# 要建立的 tag 就是版號，沒有 v 前綴。先確認本機沒有同名的 tag，有就在建立 commit 之前失敗。
# 這是測試走不到的防線：第 2、3 步已經擋下所有能造成它的情況（照原樣發佈時，這個版號的 tag 不存在，
# 否則它在第 3 步被當成目前版號的 tag 處理，指向 tree 的 tag 在那裡就失敗；升版時比目前版號大的 tag
# 在第 2 步就被擋下）。留著是因為建立 tag 之前先檢查，比 commit 之後才發現便宜
current_step="建立 commit 與 tag"
if git show-ref --verify --quiet "refs/tags/$next_version"; then
  fail "本機已經有 tag ${next_version}，不能再建立"
fi

if [ "$plan" = "version-bump" ]; then
  # 先通過所有會失敗的檢查（修改版號、重新建置）再寫入 remote
  current_step="修改版號"
  "$BASH" "$script_dir/package-version.sh" set "$version_file" "$next_version" || {
    restore_version_file
    fail "無法把 ${version_file} 的版號改成 ${next_version}"
  }

  # 以重新建置的 lkai 確認版號：用 --show-bin-path 資料夾中的 lkai，不用 PATH 上的 lkai
  # （之後 workflow 改用某個 tag 的 action 時，PATH 上的 lkai 是那個 tag 的版本）
  current_step="重新建置"
  swift build -c release --product lkai >&2 || {
    restore_version_file
    fail "重新建置 lkai 失敗（swift build）"
  }
  bin_path="$(swift build -c release --product lkai --show-bin-path)" || {
    restore_version_file
    fail "無法取得 lkai 的建置資料夾（swift build --show-bin-path）"
  }
  built_version="$("$bin_path/lkai" -v)" || built_version=""
  if [ "$built_version" != "$next_version" ]; then
    restore_version_file
    fail "重新建置的 lkai -v 印出 $(printable "$built_version")，不是新版號 ${next_version}"
  fi

  # 只 commit 版號檔（commit 指令限定這個檔案，工作目錄中其他的修改不會進去）；身分只以環境變數套用在
  # commit 這一個指令上，不修改 git 設定。tag 是 lightweight tag，建立在這個 commit 上
  current_step="建立 commit 與 tag"
  GIT_AUTHOR_NAME="$bot_name" GIT_AUTHOR_EMAIL="$bot_email" \
    GIT_COMMITTER_NAME="$bot_name" GIT_COMMITTER_EMAIL="$bot_email" \
    git commit -q -m "chore: 版本號更新為 ${next_version}" -- "$version_file" || {
    restore_version_file
    fail "無法建立版號 commit"
  }
  # git tag 在 commit 之後才失敗時，本機會多一個 commit；只保證 remote 不變（runner 用完即丟）
  git tag "$next_version" || fail "無法建立 tag ${next_version}"

  # commit 與 tag 以一次 atomic push 推上去，一起成功或一起失敗；不 force，
  # remote 的 branch 在執行期間前進時 push 被拒絕，remote 沒有任何改變
  current_step="推送"
  git push --atomic -- "$remote_name" "HEAD:refs/heads/$branch_name" "refs/tags/$next_version" ||
    fail "無法推送版號 commit 與 tag ${next_version}（remote ${remote_name} 的 ${branch_name} 可能在執行期間有新的 commit）"
else
  # 照原樣發佈：在 HEAD 建立 tag，只推 tag
  current_step="建立 commit 與 tag"
  git tag "$next_version" || fail "無法建立 tag ${next_version}"

  current_step="推送"
  git push -- "$remote_name" "refs/tags/$next_version" || fail "無法推送 tag ${next_version}"
fi

# ---------------------------------------------------------------------------
# 第 8 步：建立 Release
# ---------------------------------------------------------------------------

# --verify-tag：tag 已經在 remote，gh 不會自己建立 tag。失敗時 tag 留在 remote，下一次執行會補建 Release
current_step="建立 Release"
gh release create "$next_version" --verify-tag --title "$next_version" --notes-file "$work_dir/release-notes.out" ||
  fail "無法建立 Release ${next_version}（tag 已經在 remote，下一次執行會補建）"

# ---------------------------------------------------------------------------
# 第 9 步：結束
# ---------------------------------------------------------------------------

# 報告由 EXIT trap 印出
exit 0
