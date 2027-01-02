// 只供驗證的使用者程式：和 App 一樣以 Maven 座標引用 lkaikit，來源是工作區裡的 Maven repository（不是 ~/.m2）。
pluginManagement {
    repositories {
        mavenCentral()
        gradlePluginPortal()
    }
    plugins {
        id("org.jetbrains.kotlin.jvm") version providers.gradleProperty("verify.kotlin").get()
    }
}

dependencyResolutionManagement {
    repositoriesMode.set(RepositoriesMode.FAIL_ON_PROJECT_REPOS)
    repositories {
        exclusiveContent {
            forRepository {
                maven { url = uri(providers.gradleProperty("verify.repository").get()) }
            }
            // lkaikit 只從工作區取得，取不到時失敗，不會改用 Maven Central 上已經發佈的版本
            filter { includeGroup("io.github.leoho0722") }
        }
        mavenCentral()
    }
    versionCatalogs {
        create("libs") { from(files(providers.gradleProperty("verify.catalog").get())) }
    }
}

rootProject.name = "lkaikit-consumer"
