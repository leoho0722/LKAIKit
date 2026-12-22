// 根專案只宣告 plugin 的版本，由 lkaikit 模組套用。
plugins {
    alias(libs.plugins.kotlin.multiplatform) apply false
    alias(libs.plugins.android.kotlin.multiplatform.library) apply false
    alias(libs.plugins.vanniktech.maven.publish) apply false
}
