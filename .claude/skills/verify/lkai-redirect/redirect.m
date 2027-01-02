// 只供驗證：把 lkai 送往供應商官方網址的請求改送到本機的替身伺服器。
//
// 以 DYLD_INSERT_LIBRARIES 載入，執行的仍是沒有改過的 lkai；這個檔案不屬於 Package.swift 的任何 target。
// 替身伺服器的位置讀環境變數 LKAI_VERIFY_MOCK（例如 http://127.0.0.1:12345），沒有設定時直接結束程序，不讓請求照原樣送出。

#import <Foundation/Foundation.h>
#import <objc/runtime.h>

static NSString *const originalURLHeader = @"X-Verify-Original-URL";

static NSURLRequest *redirectedRequest(NSURLRequest *request) {
    if ([request valueForHTTPHeaderField:originalURLHeader] != nil) {
        return request;
    }
    NSURLComponents *mock = [NSURLComponents componentsWithString:@(getenv("LKAI_VERIFY_MOCK"))];
    NSURLComponents *target = [NSURLComponents componentsWithURL:request.URL resolvingAgainstBaseURL:NO];
    NSMutableURLRequest *redirected = [request mutableCopy];
    // 替身伺服器依原本的網址判斷是哪一家供應商
    [redirected setValue:request.URL.absoluteString forHTTPHeaderField:originalURLHeader];
    target.scheme = mock.scheme;
    target.host = mock.host;
    target.port = mock.port;
    redirected.URL = target.URL;
    return redirected;
}

__attribute__((constructor)) static void installRedirect(void) {
    if (getenv("LKAI_VERIFY_MOCK") == NULL) {
        fputs("verify: LKAI_VERIFY_MOCK is not set\n", stderr);
        _exit(99);
    }
    // URLSession.bytes(for:) 呼叫的是沒有公開的這個方法（macOS 27.3）。之後的系統改用別的方法時，重導不會生效，
    // 請求會被 verify.sh 的 sandbox 擋下，每個情境都失敗（Operation not permitted），不會送到真的 API；那時在這裡換成新的方法。
    SEL selector = NSSelectorFromString(@"_dataTaskWithRequest:delegate:");
    Method method = class_getInstanceMethod(NSURLSession.class, selector);
    if (method == NULL) {
        fputs("verify: URLSession no longer has the method to redirect\n", stderr);
        _exit(99);
    }
    NSURLSessionDataTask *(*original)(id, SEL, NSURLRequest *, id) = (void *)method_getImplementation(method);
    method_setImplementation(method, imp_implementationWithBlock(^(id receiver, NSURLRequest *request, id delegate) {
        return original(receiver, selector, redirectedRequest(request), delegate);
    }));
}
