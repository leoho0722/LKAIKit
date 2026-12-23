package io.github.leoho0722.lkaikit

import java.io.File
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/**
 * 檢查套件的依賴方向：供應商套件只依賴共用套件 `io.github.leoho0722.lkaikit`，彼此不互相依賴，共用套件也不依賴供應商。
 *
 * 三者在同一個 Gradle 模組，編譯器不會擋，所以讀 `src/` 底下每個 `*Main` 的原始檔來比對。原始檔只需要讀一次，
 * 只在 JVM 執行；build script 把這些檔案宣告成 `jvmTest` 的輸入，只改 iOS 或 Android 的檔案時也會重跑。
 */
class LKAIPackageDependencyJvmTest {

    /** `src/` 底下的一個原始檔；[provider] 是它所屬的供應商套件，共用套件的檔案是 `null`。 */
    private class SourceFile(val path: String, val provider: String?, val text: String)

    // spectra-scenario: kotlin-library / Keep the providers independent of each other
    @Test
    fun 原始檔_共用套件與每個供應商套件_都沒有提到其他供應商的套件() {
        val files = readSourceFiles()
        val providers = files.mapNotNull { it.provider }.distinct().sorted()
        // 資料夾搬走或改名時，讀不到檔案或供應商，下面的比對會什麼都沒檢查就通過，所以先確認
        assertTrue(files.any { it.provider == null }, "沒有讀到共用套件的原始檔")
        assertTrue(providers.containsAll(KNOWN_PROVIDERS), "只找到這些供應商套件：$providers")

        val violations = files.flatMap { file ->
            providers
                .filter { it != file.provider && Regex("""\Q$SHARED_PACKAGE.$it\E\b""").containsMatchIn(file.text) }
                .map { "${file.path} 提到 $SHARED_PACKAGE.$it" }
        }

        assertEquals(emptyList(), violations)
    }

    /** 讀出 `src/` 底下每個 `*Main` 的 Kotlin 檔；測試 task 的工作目錄是 `lkaikit/`。 */
    private fun readSourceFiles(): List<SourceFile> {
        val sourceRoot = File("src")
        val sharedFolder = SHARED_PACKAGE.replace('.', '/')
        return sourceRoot.listFiles().orEmpty()
            .filter { it.isDirectory && it.name.endsWith("Main") }
            .flatMap { sourceSet ->
                val packageRoot = sourceSet.resolve("kotlin/$sharedFolder")
                sourceSet.walk().filter { it.extension == "kt" }.map { file ->
                    val path = file.relativeTo(sourceRoot).invariantSeparatorsPath
                    assertTrue(file.startsWith(packageRoot), "$path 不在 $SHARED_PACKAGE 的資料夾")
                    val folders = file.relativeTo(packageRoot).invariantSeparatorsPath.split('/').dropLast(1)
                    SourceFile(path = path, provider = folders.firstOrNull(), text = file.readText())
                }
            }
    }

    private companion object {

        const val SHARED_PACKAGE = "io.github.leoho0722.lkaikit"

        /** 一定要找到的供應商套件。 */
        val KNOWN_PROVIDERS = listOf("anthropic", "openai", "gemini")
    }
}
