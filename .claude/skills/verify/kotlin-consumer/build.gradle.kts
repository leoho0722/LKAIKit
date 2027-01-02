import org.jetbrains.kotlin.gradle.dsl.JvmTarget

plugins {
    // 版本由執行的腳本從 kotlin/gradle/libs.versions.toml 讀出，和函式庫相同
    id("org.jetbrains.kotlin.jvm")
    application
}

dependencies {
    implementation("io.github.leoho0722:lkaikit:${providers.gradleProperty("verify.version").get()}")
    implementation(libs.ktor.client.okhttp)
    implementation(libs.kotlinx.serialization.json)
}

kotlin {
    compilerOptions { jvmTarget.set(JvmTarget.JVM_17) }
}

java {
    sourceCompatibility = JavaVersion.VERSION_17
    targetCompatibility = JavaVersion.VERSION_17
}

application {
    mainClass.set("MainKt")
}
