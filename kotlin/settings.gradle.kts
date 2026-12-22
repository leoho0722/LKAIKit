// Kotlin Multiplatform 版 LKAIKit 的 Gradle 專案。只有一個模組 lkaikit，說明見 README.md。
pluginManagement {
    repositories {
        google {
            content {
                includeGroupByRegex("com\\.android.*")
                includeGroupByRegex("com\\.google.*")
                includeGroupByRegex("androidx.*")
            }
        }
        mavenCentral()
        gradlePluginPortal()
    }
}

dependencyResolutionManagement {
    // 依賴的來源只在這裡宣告，模組不可以自己加 repository。
    repositoriesMode.set(RepositoriesMode.FAIL_ON_PROJECT_REPOS)
    repositories {
        google()
        mavenCentral()
    }
}

rootProject.name = "lkaikit-kotlin"
include(":lkaikit")
