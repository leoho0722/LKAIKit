package io.github.leoho0722.lkaikit

import java.nio.channels.UnresolvedAddressException

internal actual fun isPlatformTransportFailure(throwable: Throwable): Boolean = throwable is UnresolvedAddressException
