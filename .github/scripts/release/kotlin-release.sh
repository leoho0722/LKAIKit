#!/usr/bin/env bash
# kotlin-release.sh prepare
# kotlin-release.sh publish
#
# Kotlin 版（kotlin/，Maven Central 的 io.github.leoho0722:lkaikit）合併到 main 之後的自動發版流程，在 git repo 的
# 根目錄執行。退出碼 0 表示完成（prepare 也包含沒有可發佈的變更），1 表示失敗。Swift 版是 release.sh，兩版的版號、
# tag 與 Release 互不影響：Kotlin 版的 tag 是 kmp-<版號>，這個 script 不改 kotlin/ 以外的檔案。
#
# prepare：決定要不要發佈、發佈哪一版，準備 Release Notes。不修改檔案、不建立 commit 與 tag、不推送、不建立 Release，
# 也不連 Maven Central。
#   1. 選擇模式（LKAI_RELEASE_DRY_RUN）。
#   2. 讀取 HEAD 的 VERSION_NAME，列出 Kotlin 版的版本 tag；版號不合格式或有更大的 tag 時失敗。
#   3. 選擇計畫（plan）：
#      - release-as-is：目前版號的 tag 不存在，照原樣發佈目前的版號。
#      - resume：tag 存在但沒有 GitHub Release，也就是上次的發佈沒有完成，接續發佈那個 tag 的 commit。
#      - nothing-to-release：tag 與 Release 都有，之後沒有會發版的檔案（release_relevant_patterns）的變更。
#      - version-bump：tag 與 Release 都有，之後有會發版的檔案的變更。請 AI 判斷升級等級，算出新版號。
#   4. Release Notes：version-bump 由 AI 撰寫，release-as-is 與 resume 用 kotlin/CHANGELOG.md 中那個版號的條目
#      （release-as-is 讀 HEAD 的，resume 讀 tag 的），不問 AI。
#   5. GITHUB_OUTPUT 有設定時寫入 publish、plan、version、commit、notes。publish 是 true 時才執行 publish job：
#      正式發版，而且計畫不是 nothing-to-release。
#
# publish：執行 prepare 準備好的計畫，只能在 GitHub Actions 中執行。計畫從環境變數讀取，不重新判斷，也不問 AI。
# 依序執行，任何一步失敗就停止：
#   1. 發佈前的檢查：計畫的每個值、發佈的憑證；升版與照原樣發佈時，準備的內容沒有過期、tag 還不在
#      remote，而且 Maven Central 還沒有這個版號。
#   2. 升版：把新版號寫進 kotlin/gradle.properties，Release Notes 加進 kotlin/CHANGELOG.md。
#   3. 升版與照原樣發佈：./gradlew check 與 publishToMavenLocal（暫存的資料夾），測試、編譯每個 target 並試簽章。
#   4. 推送：升版推送版號 commit 與 tag（main 前進而被拒絕時重試），照原樣發佈只推送 tag，接續不推送。
#      到這裡為止的失敗，remote 都沒有改變。
#   5. 在 tag 的 commit 執行 publishAndReleaseToMavenCentral。接續發佈時先查詢 Maven Central，已經有這個版號就略過。
#   6. 建立 GitHub Release，不標成 Latest（repo 的 Latest 是 Swift 版的）。
#   7. 接續發佈之後，tag 到 remote 最新的 main 之間還有會發版的檔案的變更時，開始下一次執行來發佈它們。
# 第 4 步之後才失敗時，tag 在 remote 上而沒有 Release：重新開始一次執行，prepare 的計畫就是 resume。
#
# 報告、AI 請求的 fallback、AI 文字的保護、錯誤處理的慣例與共用的環境變數，都和 release.sh 相同，說明與程式在
# release-lib.sh。另外讀的環境變數：
#   GITHUB_OUTPUT   prepare 寫入 job 的輸出
#   LKAI_RELEASE_PLAN、LKAI_RELEASE_VERSION、LKAI_RELEASE_COMMIT、LKAI_RELEASE_NOTES
#                   publish 讀取，依序是 prepare 的輸出 plan、version、commit、notes
#   ORG_GRADLE_PROJECT_mavenCentralUsername、ORG_GRADLE_PROJECT_mavenCentralPassword、
#   ORG_GRADLE_PROJECT_signingInMemoryKey、ORG_GRADLE_PROJECT_signingInMemoryKeyPassword
#                   發佈的憑證，由 Gradle 自己讀取；publish 只檢查有沒有值，不印、不放進引數
#
# 寫法的限制：相容 bash 3.2，只用 BSD 與 GNU 都有的寫法。

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# shellcheck source-path=SCRIPTDIR
# shellcheck source=release-lib.sh
. "$script_dir/release-lib.sh" || exit 1

# shellcheck disable=SC2034  # release-lib.sh 的函式使用
tag_prefix="kmp-"
version_file="kotlin/gradle.properties"
changelog_file="kotlin/CHANGELOG.md"
# 函式庫在 Maven repository 中的資料夾：io.github.leoho0722:lkaikit
maven_directory="io/github/leoho0722/lkaikit"
# 取用端讀取的 Maven Central
maven_central_url="https://repo1.maven.org/maven2"
# 這個流程自己的 workflow，接續發佈之後以它開始下一次執行
workflow_file="kotlin-release.yml"
# 版號 commit 與 tag 最多推送幾次
max_pushes=3
# 會發 Kotlin 版的檔案：決定發佈內容的檔案。測試、說明文件、CHANGELOG 與 Gradle wrapper 都不是。
# - 和 .github/workflows/kotlin-release.yml 的 paths、make-prompt.sh 的 use_kotlin_product 是同一份清單，順序也相同，
#   tests/test-kotlin-release.sh 檢查三份相同，並檢查 kotlin/lkaikit/src/ 的每個 *Main 資料夾都在清單中。
# - 寫法的限制和 release.sh 的清單相同：一行一條，兩個空格加 '<pattern>'，只用完整的路徑或 <資料夾>/**。
release_relevant_patterns=(
  'kotlin/lkaikit/src/commonMain/**'
  'kotlin/lkaikit/src/androidMain/**'
  'kotlin/lkaikit/src/iosMain/**'
  'kotlin/lkaikit/src/jvmMain/**'
  'kotlin/lkaikit/build.gradle.kts'
  'kotlin/build.gradle.kts'
  'kotlin/settings.gradle.kts'
  'kotlin/gradle.properties'
  'kotlin/gradle/libs.versions.toml'
)

# read_version_at_head：讀出 HEAD 的 VERSION_NAME，放進 current_version
current_version=""
read_version_at_head() {
  # package-version.sh 依檔名決定讀法，所以暫存檔也要叫 gradle.properties
  git show "HEAD:$version_file" >"$work_dir/gradle.properties" ||
    fail "無法讀取 HEAD 的 $version_file"
  current_version="$("$BASH" "$script_dir/package-version.sh" get "$work_dir/gradle.properties")" ||
    fail "讀不到 HEAD 的 Kotlin 版版號（${version_file} 的 VERSION_NAME）"
}

# read_changelog_entry <commit 或 tag> <版號>：把那個 commit 的 CHANGELOG 中這個版號的條目寫到 $work_dir/release-notes.out
read_changelog_entry() {
  git show "$1:$changelog_file" >"$work_dir/CHANGELOG.md" ||
    fail "無法讀取 $1 的 $changelog_file"
  "$BASH" "$script_dir/changelog.sh" get "$work_dir/CHANGELOG.md" "$2" >"$work_dir/release-notes.out" ||
    fail "$1 的 $changelog_file 沒有 $2 的條目，或條目是空的。自己指定版號時，要在同一個 PR 寫好「## $2」的條目"
}

# ---------------------------------------------------------------------------
# prepare
# ---------------------------------------------------------------------------

# choose_plan：設定 plan、previous_version，以及不用問 AI 的計畫的 next_version
choose_plan() {
  find_version_tag_commit "$current_version"
  local tag_commit="$version_tag_commit" tag="${tag_prefix}${current_version}"

  if [ -z "$tag_commit" ]; then
    plan="release-as-is"
    next_version="$current_version"
    previous_version="$(highest_ancestor_tag HEAD)" || fail "無法找出上一版"
    previous_version_known="true"
    current_step="檢查 Release"
    # 自己指定版號時，可能跳過還沒發佈完成的上一版。照常發佈，但要有人知道：之後的執行只看目前的版號
    if [ -n "$previous_version" ] && ! has_release "${tag_prefix}${previous_version}"; then
      report_note="${tag_prefix}${previous_version} 沒有 Release，那一版可能沒有發佈完成，之後的執行不會再接續它（處理方式見 kotlin/README.md）"
    fi
    return
  fi

  current_step="檢查 Release"
  list_release_relevant_changes "$tag_commit" HEAD ||
    fail "無法比較 tag $tag 與 HEAD 的檔案"
  if ! has_release "$tag"; then
    # 接續發佈的是 tag 的 commit，它要是 main 的歷史的一部分
    git merge-base --is-ancestor "$tag_commit" HEAD ||
      fail "tag $tag 沒有 Release，但它的 commit 不在 HEAD 的歷史中，不能接續發佈"
    plan="resume"
    next_version="$current_version"
    previous_version="$(highest_ancestor_tag "$tag_commit" "$current_version")" || fail "無法找出上一版"
    previous_version_known="true"
    if [ -n "$release_relevant_changes" ]; then
      report_note="$tag 之後的變更不在這次發佈中，這次發佈完成之後會自動開始下一次執行"
    fi
    return
  fi

  if [ -z "$release_relevant_changes" ]; then
    plan="nothing-to-release"
    nothing_to_release="true"
    return
  fi
  plan="version-bump"
  previous_version="$current_version"
  previous_version_known="true"
}

# prepare_version_bump：請 AI 判斷升級等級並撰寫 Release Notes，設定 next_version，寫出 $work_dir/release-notes.out
prepare_version_bump() {
  current_step="解析供應商與模型"
  resolve_provider_and_model

  current_step="判斷升級等級"
  "$BASH" "$script_dir/make-prompt.sh" --product kotlin bump-level "$previous_version" HEAD >"$work_dir/bump-level.md" ||
    fail "無法產生升級等級的 prompt"
  ask_bump_level "$work_dir/bump-level.md" "$work_dir/bump-level.out"
  next_version="$("$BASH" "$script_dir/next-version.sh" "$current_version" "$bump_level")" ||
    fail "無法由 $current_version 與 $bump_level 計算新版號"

  current_step="撰寫 Release Notes"
  "$BASH" "$script_dir/make-prompt.sh" --product kotlin release-notes "$previous_version" HEAD "$next_version" \
    >"$work_dir/release-notes.md" ||
    fail "無法產生 Release Notes 的 prompt"
  ask_release_notes "$work_dir/release-notes.md" "$work_dir/release-notes.out"
  # CHANGELOG 以「## 」開頭的行分隔版號：Release Notes 有這種行時，之後讀不出完整的條目
  if grep -q '^## ' "$work_dir/release-notes.out"; then
    fail_with_ai_text "AI 寫的 Release Notes 有以「## 」開頭的行，會被當成 CHANGELOG 的下一個版號，這次不發佈任何東西。全文如下：" \
      "$(cat "$work_dir/release-notes.out")"
  fi
}

# write_outputs <Release Notes>：GITHUB_OUTPUT 有設定時，寫入這個 job 的輸出。Release Notes 可能是 AI 寫的，
# 以每次隨機產生的分隔字串包起來，裡面的任何一行都不會被當成分隔字串或另一個輸出
write_outputs() {
  local publish="false" delimiter
  if [ -z "${GITHUB_OUTPUT:-}" ]; then
    return
  fi
  if [ "$mode" = "release" ] && [ "$plan" != "nothing-to-release" ]; then
    publish="true"
  fi
  delimiter="$(random_token)" || fail "無法產生輸出用的隨機分隔字串"
  # 一個簡單指令一次寫完，開檔失敗時才看得到自己的訊息（同 release-lib.sh 的 write_summary）
  printf 'publish=%s\nplan=%s\nversion=%s\ncommit=%s\nnotes<<%s\n%s\n%s\n' \
    "$publish" "$plan" "$next_version" "$plan_commit" "$delimiter" "$1" "$delimiter" 2>/dev/null >>"$GITHUB_OUTPUT" ||
    fail "無法寫入 GITHUB_OUTPUT（$(printable "$GITHUB_OUTPUT")）"
}

command_prepare() {
  local release_notes=""
  select_mode

  current_step="讀取版號"
  create_work_dir
  plan_commit="$(git rev-parse --verify --quiet 'HEAD^{commit}')" || fail "無法取得 HEAD 的 commit"
  read_version_at_head
  load_version_tags
  fail_if_a_greater_tag_exists "$current_version"
  choose_plan

  case "$plan" in
    release-as-is)
      current_step="讀取 CHANGELOG"
      read_changelog_entry HEAD "$next_version"
      ;;
    resume)
      current_step="讀取 CHANGELOG"
      read_changelog_entry "refs/tags/${tag_prefix}${next_version}" "$next_version"
      ;;
    version-bump)
      prepare_version_bump
      ;;
  esac
  if [ "$plan" != "nothing-to-release" ]; then
    release_notes="$(cat "$work_dir/release-notes.out")"
  fi

  current_step="寫入輸出"
  write_outputs "$release_notes"
  release_notes_for_report="$release_notes"
}

# ---------------------------------------------------------------------------
# publish
# ---------------------------------------------------------------------------

# 這次發佈的 tag（kmp-<版號>）
release_tag=""

# read_prepared_plan：讀取並檢查 prepare 的輸出，設定 plan、next_version、plan_commit、release_tag，
# 把 Release Notes 寫到 $work_dir/release-notes.out。輸出沒有傳進來或不合格式時失敗，不猜測
read_prepared_plan() {
  case "${LKAI_RELEASE_PLAN:-}" in
    release-as-is | version-bump | resume) plan="$LKAI_RELEASE_PLAN" ;;
    *) fail "LKAI_RELEASE_PLAN 不是可以發佈的計畫：$(printable "${LKAI_RELEASE_PLAN:-}")" ;;
  esac
  [[ "${LKAI_RELEASE_VERSION:-}" =~ $version_pattern ]] ||
    fail "LKAI_RELEASE_VERSION 不是 MAJOR.MINOR.PATCH 的版號：$(printable "${LKAI_RELEASE_VERSION:-}")"
  next_version="$LKAI_RELEASE_VERSION"
  release_tag="${tag_prefix}${next_version}"
  [[ "${LKAI_RELEASE_COMMIT:-}" =~ ^[0-9a-f]{40}$ ]] ||
    fail "LKAI_RELEASE_COMMIT 不是完整的 commit SHA：$(printable "${LKAI_RELEASE_COMMIT:-}")"
  plan_commit="$LKAI_RELEASE_COMMIT"
  [[ "${LKAI_RELEASE_NOTES:-}" =~ [^[:space:]] ]] ||
    fail "LKAI_RELEASE_NOTES 是空的，沒有這一版的 Release Notes"
  printf '%s\n' "$LKAI_RELEASE_NOTES" >"$work_dir/release-notes.out" ||
    fail "無法寫入 Release Notes 的暫存檔"
}

# check_credentials：發佈的憑證都有值。訊息只寫變數的名稱。簽章金鑰的密碼可以是空的（金鑰沒有設密碼），
# 密碼錯誤由推送之前的試簽章發現
check_credentials() {
  local name
  for name in ORG_GRADLE_PROJECT_mavenCentralUsername ORG_GRADLE_PROJECT_mavenCentralPassword \
    ORG_GRADLE_PROJECT_signingInMemoryKey; do
    [ -n "${!name:-}" ] || fail "沒有設定 ${name}，不能發佈到 Maven Central"
  done
}

# query_maven_central：查詢 Maven Central 有沒有這個版號的 POM，設定 is_published 為 true 或 false。
# 找得到（200）與找不到（404）以外的回答都失敗：不確定有沒有發佈過時，不能繼續
is_published=""
query_maven_central() {
  local pom_url="$maven_central_url/$maven_directory/$next_version/lkaikit-$next_version.pom" status
  status="$(curl --silent --show-error --output /dev/null --write-out '%{http_code}' --max-time 60 --retry 3 "$pom_url")" ||
    fail "無法查詢 Maven Central 上有沒有 ${next_version}（curl 失敗）"
  case "$status" in
    200) is_published="true" ;;
    404) is_published="false" ;;
    *) fail "查詢 Maven Central 上有沒有 $next_version 時，收到不認得的狀態碼 $(printable "$status")" ;;
  esac
}

# check_prepared_content：準備的內容可以用這個版號發佈：tag 還不在 remote，從準備時的 commit 到 HEAD，會發版的檔案
# 都沒有變更，而且 Maven Central 還沒有這個版號。推送被拒絕、取得新的 main 之後再檢查一次
check_prepared_content() {
  current_step="發佈前的檢查"
  git ls-remote --exit-code "$remote_name" "refs/tags/$release_tag" >/dev/null
  case $? in
    0) fail "tag ${release_tag} 已經在 remote 上。請重新開始一次執行（不是重跑這個 job），它會接續還沒完成的發佈" ;;
    2) ;; # 沒有這個 tag
    *) fail "無法查詢 remote 上的 tag ${release_tag}（git ls-remote 失敗）" ;;
  esac
  list_release_relevant_changes "$plan_commit" HEAD ||
    fail "無法比較準備時的 commit $plan_commit 與 HEAD 的檔案"
  if [ -n "$release_relevant_changes" ]; then
    fail "準備好的內容已經過期：$plan_commit 之後又有會發版的檔案的變更（$(printable "$release_relevant_changes")）。那次合併自己觸發的執行會一起發佈"
  fi
  # 沒有 tag 卻已經發佈過（例如太早刪除 tag）：上面的內容不是這次準備的內容，不能當成已經上傳
  query_maven_central
  if [ "$is_published" = "true" ]; then
    fail "Maven Central 已經有 ${next_version}，但 remote 沒有 tag ${release_tag}。已經發佈的版本不能覆蓋，請換一個版號（見 kotlin/README.md 的「指定版號」）"
  fi
}

# restore_release_files：把版號檔與 CHANGELOG 還原成 HEAD 的內容。還原失敗時只警告，原本的失敗照常結束
restore_release_files() {
  git checkout -q HEAD -- "$version_file" "$changelog_file" ||
    warning_line "無法把 $version_file 與 $changelog_file 還原成 HEAD 的內容，請檢查工作目錄"
}

# write_release_files：升版時，在工作目錄把版號改成新版號，並把 Release Notes 加進 CHANGELOG
write_release_files() {
  current_step="修改版號"
  "$BASH" "$script_dir/package-version.sh" set "$version_file" "$next_version" || {
    restore_release_files
    fail "無法把 $version_file 的版號改成 $next_version"
  }
  "$BASH" "$script_dir/changelog.sh" add "$changelog_file" "$next_version" "$work_dir/release-notes.out" || {
    restore_release_files
    fail "無法把 $next_version 的 Release Notes 加進 $changelog_file"
  }
}

# check_and_sign：執行全部測試，並發佈到暫存的 Maven 資料夾。後者編譯每個 target，也以真的金鑰簽章一次，
# 所以測試失敗、金鑰或密碼錯誤，都在推送之前發現
check_and_sign() {
  local pom="$work_dir/maven/$maven_directory/$next_version/lkaikit-$next_version.pom"
  current_step="測試與試簽章"
  (cd kotlin && ./gradlew check :lkaikit:publishToMavenLocal "-Dmaven.repo.local=$work_dir/maven") >&2 || {
    restore_release_files
    fail "測試或試簽章失敗（gradlew check :lkaikit:publishToMavenLocal），沒有推送任何東西"
  }
  if [ ! -f "$pom" ]; then
    restore_release_files
    fail "試發佈的結果中沒有 $next_version 的 POM：Gradle 生效的版號和 $version_file 不同"
  fi
  if [ ! -f "$pom.asc" ]; then
    restore_release_files
    fail "試發佈的結果中沒有 POM 的簽章：簽章金鑰沒有生效"
  fi
}

# commit_and_tag：升版時，只 commit 版號檔與 CHANGELOG（工作目錄中其他的修改不會進去），tag 建立在這個 commit 上。
# 身分只以環境變數套用在 commit 這一個指令上，不修改 git 設定
commit_and_tag() {
  current_step="建立 commit 與 tag"
  GIT_AUTHOR_NAME="$bot_name" GIT_AUTHOR_EMAIL="$bot_email" \
    GIT_COMMITTER_NAME="$bot_name" GIT_COMMITTER_EMAIL="$bot_email" \
    git commit -q -m "chore(kotlin): 版本號更新為 ${next_version}" -- "$version_file" "$changelog_file" || {
    restore_release_files
    fail "無法建立版號 commit"
  }
  git tag "$release_tag" || fail "無法建立 tag ${release_tag}"
}

# push_version_bump：建立版號 commit 與 tag，以一次 atomic push 推上去，不 force。推送被拒絕而且 remote 的 main
# 有新的 commit 時（例如 Swift 版的版號 commit），重新取得 main、再檢查一次，在新的 main 上重做，最多推送
# max_pushes 次。測試不重跑：檢查通過表示要發佈的檔案都沒有變
push_version_bump() {
  local pushes=0 base remote_main
  while :; do
    base="$(git rev-parse --verify --quiet 'HEAD^{commit}')" || fail "無法取得 HEAD 的 commit"
    commit_and_tag

    current_step="推送"
    pushes=$((pushes + 1))
    if git push --atomic -- "$remote_name" "HEAD:refs/heads/$branch_name" "refs/tags/$release_tag"; then
      return
    fi
    # 先讓本機回到推送之前，再判斷要不要重試
    git tag -d "$release_tag" >/dev/null || fail "推送被拒絕，而且無法刪除本機的 tag ${release_tag}"
    git reset -q --hard "$base" || fail "推送被拒絕，而且無法還原版號 commit"
    remote_main="$(git ls-remote --exit-code "$remote_name" "refs/heads/$branch_name")" ||
      fail "推送被拒絕，而且無法查詢 remote 的 ${branch_name}（git ls-remote 失敗）"
    if [ "${remote_main%%[[:space:]]*}" = "$base" ]; then
      fail "推送版號 commit 與 tag ${release_tag} 被拒絕，但 remote 的 $branch_name 沒有新的 commit，重試沒有用；請看上面 git 的訊息（例如 branch 的保護規則）"
    fi
    if [ "$pushes" -ge "$max_pushes" ]; then
      fail "推送版號 commit 與 tag $release_tag $pushes 次都被拒絕，remote 的 $branch_name 一直有新的 commit"
    fi

    warning_line "推送被拒絕：remote 的 $branch_name 有新的 commit。取得它之後重做版號 commit，再推送一次"
    git fetch -q "$remote_name" "refs/heads/$branch_name" || fail "無法取得 remote 的 $branch_name"
    git reset -q --hard FETCH_HEAD || fail "無法切換到 remote 最新的 $branch_name"
    check_prepared_content
    write_release_files
  done
}

# push_tag_only：照原樣發佈時，在 HEAD 建立 tag，只推送 tag
push_tag_only() {
  current_step="建立 commit 與 tag"
  git tag "$release_tag" || fail "無法建立 tag ${release_tag}"
  current_step="推送"
  git push -- "$remote_name" "refs/tags/$release_tag" || fail "無法推送 tag ${release_tag}"
}

# upload_to_maven_central：在 tag 的 commit 上傳，並等到發佈完成。只有接續發佈可以因為 Maven Central 已經有這個版號
# 而略過：上次上傳的就是這個 tag 的 commit（owner 刪除 tag 重打時的例外，見 kotlin/README.md）。其他計畫在推送之前已經確認過沒有（check_prepared_content）
upload_to_maven_central() {
  local source_dir="."
  current_step="上傳到 Maven Central"
  if [ "$plan" = "resume" ]; then
    query_maven_central
    if [ "$is_published" = "true" ]; then
      echo "Maven Central 已經有 ${next_version}，略過上傳" >&2
      return
    fi
    # HEAD 可能已經不是 tag 的 commit：在另一個 worktree 取出 tag，不改動目前的工作目錄
    source_dir="$work_dir/source"
    git worktree add -q --detach "$source_dir" "refs/tags/$release_tag" ||
      fail "無法取出 tag $release_tag 的原始碼"
  fi
  (cd "$source_dir/kotlin" && ./gradlew :lkaikit:publishAndReleaseToMavenCentral) >&2 ||
    fail "上傳到 Maven Central 失敗。tag $release_tag 已經在 remote 上，修正原因之後重新開始一次執行，它會接續發佈 ${next_version}。Maven Central 回報版本已經存在時，先看 kotlin/README.md 的「失敗時怎麼接續」"
}

create_release() {
  current_step="建立 Release"
  gh release create "$release_tag" --verify-tag --latest=false --title "$release_tag" \
    --notes-file "$work_dir/release-notes.out" ||
    fail "無法建立 Release ${release_tag}（gh release create 失敗）。$next_version 已經在 Maven Central 上，重新開始一次執行就會補上"
}

# start_next_run：接續發佈只完成舊的那一版。tag 之後還有會發版的變更時，開始下一次執行來發佈它們：
# 以 GITHUB_TOKEN 推送的 commit 不會觸發 workflow，不在這裡開始就要等到下一次合併
start_next_run() {
  current_step="開始下一次執行"
  git fetch -q "$remote_name" "refs/heads/$branch_name" ||
    fail "$release_tag 已經發佈完成，但無法取得 remote 的 ${branch_name}，不知道之後有沒有還沒發佈的變更"
  list_release_relevant_changes "refs/tags/$release_tag" FETCH_HEAD ||
    fail "$release_tag 已經發佈完成，但無法比較它與 remote 的 $branch_name"
  if [ -z "$release_relevant_changes" ]; then
    return
  fi
  gh workflow run "$workflow_file" --ref "$branch_name" >&2 ||
    fail "$release_tag 已經發佈完成，但無法開始下一次執行（gh workflow run 失敗）。之後的變更還沒有發佈，請手動執行 $workflow_file"
  report_note="$release_tag 之後還有沒發佈的變更，已經開始下一次執行"
}

command_publish() {
  if [ "${GITHUB_ACTIONS:-}" != "true" ]; then
    fail_before_mode "發佈到 Maven Central 只能在 GitHub Actions 中執行"
  fi
  mode="release"
  report_enabled="true"

  current_step="發佈前的檢查"
  create_work_dir
  read_prepared_plan
  check_credentials

  case "$plan" in
    version-bump)
      check_prepared_content
      write_release_files
      check_and_sign
      push_version_bump
      ;;
    release-as-is)
      check_prepared_content
      check_and_sign
      push_tag_only
      ;;
  esac
  upload_to_maven_central
  create_release
  if [ "$plan" = "resume" ]; then
    start_next_run
  fi

  release_notes_for_report="$LKAI_RELEASE_NOTES"
}

# ---------------------------------------------------------------------------

if [ "$#" -ne 1 ]; then
  fail "用法：kotlin-release.sh prepare，或 kotlin-release.sh publish"
fi
case "$1" in
  prepare) command_prepare ;;
  publish) command_publish ;;
  *) fail "用法：kotlin-release.sh prepare，或 kotlin-release.sh publish；不認得 $(printable "$1")" ;;
esac
