package io.github.leoho0722.lkaikit

// Darwin engine 的連線失敗都是 kotlinx.io.IOException 的子類別，沒有額外的型別。
internal actual fun isPlatformTransportFailure(throwable: Throwable): Boolean = false
