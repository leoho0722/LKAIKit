import com.vanniktech.maven.publish.DeploymentValidation
import com.vanniktech.maven.publish.JavadocJar
import com.vanniktech.maven.publish.KotlinMultiplatform
import com.vanniktech.maven.publish.SourcesJar
import org.gradle.api.attributes.java.TargetJvmVersion
import org.gradle.api.publish.maven.tasks.PublishToMavenRepository
import org.gradle.plugins.signing.SigningExtension
import org.jetbrains.kotlin.gradle.dsl.JvmTarget
import org.jetbrains.kotlin.gradle.targets.native.tasks.KotlinNativeSimulatorTest
import java.util.Properties
import java.util.concurrent.Callable

plugins {
    alias(libs.plugins.kotlin.multiplatform)
    alias(libs.plugins.android.kotlin.multiplatform.library)
    alias(libs.plugins.vanniktech.maven.publish)
}

kotlin {
    // 公開宣告一律寫明可見度，避免把內部型別公開；只套用在 main 的 source set。
    explicitApi()

    android {
        namespace = "io.github.leoho0722.lkaikit"
        compileSdk = 37
        minSdk = 31

        // host test 預設關閉；開啟後 commonTest 也在 Android host（JVM）上執行。
        withHostTest {}

        compilerOptions {
            jvmTarget.set(JvmTarget.JVM_17)
        }
    }

    jvm {
        compilerOptions {
            jvmTarget.set(JvmTarget.JVM_17)
            // 本機以較新的 JDK 編譯時，只看得到 JDK 17 的 API。
            freeCompilerArgs.add("-Xjdk-release=17")
        }
        // 不用 toolchain 時 KGP 不會在 Gradle module metadata 宣告 JVM 版本，自己加上；
        // JVM 版本較舊的取用端在解析依賴時就失敗，不會等到執行時。
        attributes.attribute(TargetJvmVersion.TARGET_JVM_VERSION_ATTRIBUTE, 17)
    }

    iosArm64()
    iosSimulatorArm64()

    sourceSets {
        commonMain.dependencies {
            // Flow 與 HttpClientEngine 出現在公開 API，所以是 api。
            api(libs.kotlinx.coroutines.core)
            api(libs.ktor.client.core)
            implementation(libs.kotlinx.serialization.json)
        }
        commonTest.dependencies {
            implementation(kotlin("test"))
            implementation(libs.kotlinx.coroutines.test)
            implementation(libs.ktor.client.mock)
        }
        // 實際 API 測試用的 engine，只在測試使用；函式庫本身不依賴任何 engine。
        jvmTest.dependencies {
            implementation(libs.ktor.client.okhttp)
        }
        getByName("androidHostTest").dependencies {
            implementation(libs.ktor.client.okhttp)
        }
        iosTest.dependencies {
            implementation(libs.ktor.client.darwin)
        }
    }
}

// Gradle 的測試預設開啟 assertion，kotlinx.coroutines 因此進入 debug 模式，例外跨過 coroutine 時會換成複本
// （cause 是原本的例外）。Android 與沒有 -ea 的 JVM 應用不會換，測試照它們的行為執行，關閉這項複製。
tasks.withType<Test>().configureEach {
    systemProperty("kotlinx.coroutines.stacktrace.recovery", "false")
}

// LKAIPackageDependencyJvmTest 直接讀 src/*Main 的原始檔。宣告成 jvmTest 的輸入，只改 iosMain 或 androidMain 的檔案時也會重跑。
tasks.named<Test>("jvmTest") {
    inputs.files(fileTree("src") { include("*Main/**/*.kt") })
        .withPropertyName("mainSourceFiles")
        .withPathSensitivity(PathSensitivity.RELATIVE)
}

// 實際 API 測試的金鑰不是測試 task 的輸入（也不該是：值會進到 Gradle 的狀態檔與 build cache 的 key），
// 所以設了金鑰執行時，Gradle 可能判斷 task 已是最新或從 build cache 取出上次的結果，沒有呼叫 API 卻顯示成功。
// 環境變數有任何一家的金鑰時（JVM 與 Android host 讀 LKAI_<供應商>_API_KEY，iOS 模擬器讀 SIMCTL_CHILD_ 開頭的那個），
// 所有測試 task 不追蹤狀態：一律執行，結果也不存進 build cache。只看值是不是空的，不把值放進任何地方。
// 以前綴與結尾判斷，新增供應商時不必修改；限定 LKAI_ 開頭，不受環境裡其他工具的 *_API_KEY 影響。
val liveTestApiKeyIsSet = listOf("LKAI_", "SIMCTL_CHILD_LKAI_").any { prefix ->
    providers.environmentVariablesPrefixedBy(prefix).get()
        .any { (name, value) -> name.endsWith("_API_KEY") && value.isNotEmpty() }
}
tasks.withType<AbstractTestTask>().configureEach {
    if (liveTestApiKeyIsSet) {
        doNotTrackState("設定了實際 API 測試的金鑰，每次都要真的呼叫 API")
    }
}

// iOS 模擬器的測試預設以 simctl spawn --standalone 在沒有開機的模擬器執行，這種程序無法驗證任何 TLS 憑證
// （Darwin engine 回報 NSURLErrorDomain -1202 或 -1200），只用 MockEngine 的測試不受影響，實際 API 測試卻連不上。
// 指定 Gradle property lkaikit.iosSimulatorDevice（已開機的模擬器的 UDID，或 booted）時，改在那台模擬器執行；
// 沒有指定時照 KGP 的預設，CI 與一般的 check 不需要先開機。
val iosSimulatorDevice = providers.gradleProperty("lkaikit.iosSimulatorDevice")
tasks.withType<KotlinNativeSimulatorTest>().configureEach {
    if (iosSimulatorDevice.isPresent) {
        standalone.set(false)
        device.set(iosSimulatorDevice)
    }
}

// 發佈到 Maven Central（Central Portal）。平常由 .github/workflows/kotlin-release.yml 自動執行，見 README「發佈」。
// 憑證與簽章金鑰只從環境變數（ORG_GRADLE_PROJECT_ 開頭）或 owner 的 ~/.gradle/gradle.properties 讀取
// （mavenCentralUsername、mavenCentralPassword、signingInMemoryKey、signingInMemoryKeyPassword），repo 裡沒有。
mavenPublishing {
    // 版號只寫在 gradle.properties 的 VERSION_NAME，plugin 自己讀取並鎖定，這裡不能再傳 version。
    coordinates(groupId = "io.github.leoho0722", artifactId = "lkaikit")

    // Central 要求每個 artifact 都有 javadoc jar，放空的；Android-KMP plugin 不需要指定要發佈的 variant。
    configure(KotlinMultiplatform(javadocJar = JavadocJar.Empty(), sourcesJar = SourcesJar.Sources()))

    // publishAndReleaseToMavenCentral 等到 Central 回報「已發佈」才成功；plugin 的預設只等到驗證通過。
    publishToMavenCentral(validateDeployment = DeploymentValidation.PUBLISHED)
    signAllPublications()

    pom {
        name.set("LKAIKit")
        description.set("Kotlin Multiplatform edition of LKAIKit: a provider-neutral chat client with streaming clients for Anthropic, OpenAI and Google Gemini.")
        url.set("https://github.com/leoho0722/LKAIKit")
        licenses {
            license {
                name.set("MIT License")
                url.set("https://opensource.org/licenses/MIT")
                distribution.set("repo")
            }
        }
        developers {
            developer {
                id.set("leoho0722")
                name.set("Leo Ho")
                url.set("https://github.com/leoho0722")
            }
        }
        scm {
            url.set("https://github.com/leoho0722/LKAIKit")
            connection.set("scm:git:git://github.com/leoho0722/LKAIKit.git")
            developerConnection.set("scm:git:ssh://git@github.com/leoho0722/LKAIKit.git")
        }
    }
}

// 發佈到 Maven Central 之前的檢查。Central 上的版本不能覆蓋也不能刪除，所以只從「乾淨、在 origin 的 main 的歷史中、
// origin 上的 kmp-<版號> tag 指向它」的 commit 發佈，並在同一次執行先跑完 check。只檢查發佈到 Central 的 task；
// publishToMavenLocal 不檢查。
// 先推送 tag 再上傳：上傳失敗時，tag 記住要發佈的是哪個 commit，之後從同一個 commit 接續。那時 main 可能已經有別的
// commit，所以不要求 HEAD 是 main 最新的 commit。
// main 與 tag 都直接問 origin（git fetch、git ls-remote），不看本機的 tag 與 remote-tracking branch。
// 版號以 commit 裡的 gradle.properties 為準：-PVERSION_NAME、ORG_GRADLE_PROJECT_VERSION_NAME 或 ~/.gradle/gradle.properties
// 都能蓋過檔案的值，發佈 plugin 讀的是蓋過之後的值，所以兩者不同時不發佈。
// 本專案關閉 configuration cache（gradle.properties），這個 task 在執行階段讀 script 的值與 git，不相容 configuration cache。
val repositoryDirectory: File = rootDir
val versionName: String = providers.gradleProperty("VERSION_NAME").get()
val checkReleaseState = tasks.register("checkReleaseState") {
    group = "publishing"
    description = "Checks that the working tree, HEAD and VERSION_NAME can be published to Maven Central."
    doNotTrackState("每次發佈都要重新檢查 git 的狀態")
    notCompatibleWithConfigurationCache("在執行階段讀取 script 的值並執行 git")
    doLast {
        // 執行 git，回傳去掉前後空白的標準輸出；結束碼不是 0 時失敗
        fun git(vararg arguments: String): String {
            val process = ProcessBuilder("git", *arguments).directory(repositoryDirectory).start()
            val output = process.inputStream.bufferedReader().readText().trim()
            val error = process.errorStream.bufferedReader().readText().trim()
            if (process.waitFor() != 0) {
                throw GradleException("git ${arguments.joinToString(" ")} 失敗：$error")
            }
            return output
        }

        val tag = "kmp-$versionName"
        val fileVersionName = repositoryDirectory.resolve("gradle.properties").reader(Charsets.UTF_8).use { reader ->
            Properties().apply { load(reader) }.getProperty("VERSION_NAME")
        }
        val problems = buildList {
            if (!Regex("""(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)""").matches(versionName)) {
                add("gradle.properties 的 VERSION_NAME「$versionName」不是 MAJOR.MINOR.PATCH")
            }
            if (versionName != fileVersionName) {
                add("生效的 VERSION_NAME「$versionName」不等於 gradle.properties 的「$fileVersionName」（命令列或其他設定蓋過了檔案的值）")
            }
            // --untracked-files=all：不受使用者的 status.showUntrackedFiles 設定影響
            if (git("status", "--porcelain", "--untracked-files=all").isNotEmpty()) {
                add("工作目錄有沒有提交的修改或沒有追蹤的檔案")
            }
            git("fetch", "--quiet", "origin", "refs/heads/main")
            if (git("rev-list", "--count", "FETCH_HEAD..HEAD") != "0") {
                add("HEAD 不在 origin 的 main 的歷史中")
            }
            // annotated tag 另有一行 refs/tags/<tag>^{}，是它指向的 commit；lightweight tag 只有一行，本身就是 commit
            val remoteTag = git("ls-remote", "origin", "refs/tags/$tag", "refs/tags/$tag^{}").lines().filter { it.isNotEmpty() }
            val taggedCommit = (remoteTag.find { it.endsWith("^{}") } ?: remoteTag.firstOrNull())?.substringBefore('\t')
            if (taggedCommit == null) {
                add("origin 上沒有 tag $tag：先把它推送到要發佈的 commit")
            } else if (taggedCommit != git("rev-parse", "HEAD")) {
                add("origin 上的 tag $tag 不是指向 HEAD，而是 $taggedCommit")
            }
        }
        if (problems.isNotEmpty()) {
            throw GradleException(problems.joinToString(separator = "\n", prefix = "不能發佈到 Maven Central：\n") { "- $it" })
        }
    }
}
// 檢查排在每個測試 task 之前，不能發佈時不必先跑完測試（mustRunAfter 只在兩者都要執行時生效，不影響平常的 check）。
tasks.withType<AbstractTestTask>().configureEach { mustRunAfter(checkReleaseState) }
tasks.named("check") { mustRunAfter(checkReleaseState) }
tasks.named("prepareMavenCentralPublishing") { dependsOn(checkReleaseState, "check") }
// 上傳的 task 以 Gradle 的型別認，不靠 plugin 的 task 名稱：PublishToMavenRepository 是發佈到遠端 repository，
// publishToMavenLocal 用的是另一個型別 PublishToMavenLocal；本模組唯一的遠端 repository 是 plugin 加的 mavenCentral。
// 升級發佈 plugin、KGP 或 Gradle 之後，依 README「開發規範」以 --dry-run 重新確認順序。
tasks.withType<PublishToMavenRepository>().configureEach { dependsOn(checkReleaseState, "check") }

// plugin 的 signAllPublications() 讓不是 SNAPSHOT 的版本一律必須簽章，連 publishToMavenLocal 也要金鑰。
// 改成只有發佈到遠端 repository（也就是 Maven Central，見上方）時必須簽章：本機發佈在沒有金鑰時略過簽章，有金鑰時照常簽章。
// signing plugin 由 vanniktech plugin 在 signAllPublications() 時套用，沒有 signing {} 的 accessor。
// 在執行階段讀 task graph，不相容 configuration cache（本專案關閉，見 gradle.properties）。
extensions.configure<SigningExtension> {
    setRequired(Callable { gradle.taskGraph.allTasks.any { it is PublishToMavenRepository } })
}
