package io.github.leoho0722.lkaikit

/**
 * 判斷平台各自的、不是 `kotlinx.io.IOException` 的連線失敗例外。
 *
 * JVM 與 Android 是 `java.nio.channels.UnresolvedAddressException`（Ktor 的 CIO engine 解析不到網域時丟出）；iOS 沒有。
 *
 * @param throwable 送出請求或讀取回應時丟出的例外。
 * @return 是平台的連線失敗時為 `true`。
 */
internal expect fun isPlatformTransportFailure(throwable: Throwable): Boolean
