//
//  LKAICommandProcessTests.swift
//  LKAIKitCLITests
//
//  Created by Leo Ho on 2026/11/23.
//

import Foundation
import LKAIKit
import Testing

@testable import LKAIKitCLI

/// `lkai` 行程的測試：以行程執行建置出的 `lkai`，檢查標準輸出、標準錯誤與退出碼
///
/// - Note: 行程的環境變數由 `LKAICommandTestSupport` 決定：沒有任何一家供應商讀取金鑰的環境變數，
///   說明的寬度固定
struct LKAICommandProcessTests {

    // spectra-scenario: cli-root-command / Run the executable without arguments
    // spectra-scenario: cli-root-command / Request help with the long flag
    // spectra-scenario: cli-root-command / Request help with the short flag
    /// 驗證不帶參數、`--help`、`-h` 時，標準輸出有一行以 `USAGE: lkai `（含結尾空格）開頭並列出 `--version`，
    /// 標準錯誤為空，退出碼為 0
    ///
    /// - Parameter arguments: 傳給 `lkai` 的命令列引數，空陣列表示不帶參數
    @Test(arguments: [[], ["--help"], ["-h"]])
    func lkai_不帶參數或要求說明_說明只印到標準輸出且退出碼為0(arguments: [String]) throws {
        // Given

        // When
        let output = try LKAICommandTestSupport.runLKAI(arguments: arguments)

        // Then
        let lines = output.standardOutput.split(separator: "\n")
        #expect(lines.contains { $0.hasPrefix("USAGE: lkai ") })
        #expect(output.standardOutput.contains("--version"))
        #expect(output.standardError.isEmpty)
        #expect(output.terminationStatus == 0)
    }

    // spectra-scenario: cli-root-command / Request the version
    /// 驗證 `--version` 只在標準輸出印出 `LKAIKitInfo.version` 加一個 LF（`\n`），標準錯誤為空，退出碼為 0
    @Test
    func lkai_要求版本_版本只印到標準輸出且退出碼為0() throws {
        // Given
        let expectedOutput = "\(LKAIKitInfo.version)\n"

        // When
        let output = try LKAICommandTestSupport.runLKAI(arguments: ["--version"])

        // Then
        #expect(output.standardOutput == expectedOutput)
        #expect(output.standardError.isEmpty)
        #expect(output.terminationStatus == 0)
    }

    // spectra-scenario: cli-root-command / Reject undefined input
    // spectra-scenario: cli-root-command / Reject undefined input / unknown option and unexpected argument
    /// 驗證未定義的選項或引數只在標準錯誤印出錯誤，第一行指出該輸入，標準輸出為空，退出碼為 64
    ///
    /// - Parameters:
    ///   - argument: 指令沒有定義的選項或引數
    ///   - expectedFirstLine: 標準錯誤的第一行，與 spec 範例的 stderr 第一行逐字相同
    @Test(
        arguments: zip(
            ["--bogus", "foo"],
            ["Error: Unknown option '--bogus'", "Error: Unexpected argument 'foo'"]
        )
    )
    func lkai_未定義的輸入_錯誤只印到標準錯誤且退出碼為64(argument: String, expectedFirstLine: String) throws {
        // Given

        // When
        let output = try LKAICommandTestSupport.runLKAI(arguments: [argument])

        // Then
        let lines = output.standardError.split(separator: "\n", omittingEmptySubsequences: false)
        let firstLine = try #require(lines.first)
        #expect(firstLine == expectedFirstLine)
        #expect(output.standardOutput.isEmpty)
        #expect(output.terminationStatus == 64)
    }

    // spectra-scenario: cli-root-command / Request the version with the short flag
    /// 驗證 `-v` 只在標準輸出印出 `LKAIKitInfo.version` 加一個 LF，標準錯誤為空，退出碼為 0
    @Test
    func lkai_短旗標要求版本_版本只印到標準輸出且退出碼為0() throws {
        // Given
        let expectedOutput = "\(LKAIKitInfo.version)\n"

        // When
        let output = try LKAICommandTestSupport.runLKAI(arguments: ["-v"])

        // Then
        #expect(output.standardOutput == expectedOutput)
        #expect(output.standardError.isEmpty)
        #expect(output.terminationStatus == 0)
    }

    // spectra-scenario: cli-root-command / Request the version together with chat options
    /// 驗證 `-v` 與對話選項一起給時，版本旗標優先：只印出版本號，不檢查對話選項，退出碼為 0
    @Test
    func lkai_版本旗標加對話選項_只印出版本且退出碼為0() throws {
        // Given
        let expectedOutput = "\(LKAIKitInfo.version)\n"

        // When
        let output = try LKAICommandTestSupport.runLKAI(
            arguments: ["-v", "--provider", "openai", "-m", "gpt-6-luna", "-p", "hi"]
        )

        // Then
        #expect(output.standardOutput == expectedOutput)
        #expect(output.terminationStatus == 0)
    }

    /// 驗證版本旗標與解析器自己不接受的值一起給時，仍以退出碼 64 結束，標準輸出為空
    ///
    /// - Note: 依據 cli-root-command「Version output」的本文：版本旗標優先於對話選項的檢查，
    ///   但解析器自己拒絕的值（這裡是 `--provider bogus`）仍以退出碼 64 結束；
    ///   這條規則沒有對應的 Scenario，所以不加 `spectra-scenario` 標記
    /// - Note: 這是回歸防護：值由解析器檢查，在 `validate()` 之前就失敗
    @Test
    func lkai_版本旗標加解析器不接受的值_仍以退出碼64結束且標準輸出為空() throws {
        // Given

        // When
        let output = try LKAICommandTestSupport.runLKAI(arguments: ["-v", "--provider", "bogus"])

        // Then
        #expect(output.standardOutput.isEmpty)
        #expect(output.terminationStatus == 64)
    }

    // spectra-scenario: cli-root-command / Request the version together with undefined input
    // spectra-scenario: cli-root-command / Request the version together with undefined input / version with undefined input
    /// 驗證版本旗標與 `lkai` 沒有定義的選項或引數一起給時，版本旗標優先：標準輸出正好是
    /// `LKAIKitInfo.version` 加一個 LF（`\n`），標準錯誤為空，退出碼為 0
    ///
    /// - Parameter arguments: 傳給 `lkai` 的命令列引數，對應範例表的三列
    /// - Note: 內建的 `--version` 本來就優先於未定義輸入的拒絕，`-v` 沿用同樣的行為
    @Test(arguments: [
        ["-v", "--bogus"],
        ["-v", "foo"],
        ["--version", "--bogus"],
    ])
    func lkai_版本旗標加未定義的輸入_只印出版本且退出碼為0(arguments: [String]) throws {
        // Given
        let expectedOutput = "\(LKAIKitInfo.version)\n"

        // When
        let output = try LKAICommandTestSupport.runLKAI(arguments: arguments)

        // Then
        #expect(output.standardOutput == expectedOutput)
        #expect(output.standardError.isEmpty)
        #expect(output.terminationStatus == 0)
    }

    // spectra-scenario: cli-root-command / Request help together with the version flag
    // spectra-scenario: cli-root-command / Request help together with the version flag / help with the version flag
    /// 驗證說明旗標與版本旗標一起給時，不論先後都是說明優先：標準輸出有一行以 `USAGE: lkai `
    /// （含結尾空格）開頭，退出碼為 0
    ///
    /// - Parameter arguments: 傳給 `lkai` 的命令列引數，對應範例表的三列
    @Test(arguments: [
        ["-v", "-h"],
        ["-h", "-v"],
        ["--version", "--help"],
    ])
    func lkai_說明旗標加版本旗標_印出說明且退出碼為0(arguments: [String]) throws {
        // Given

        // When
        let output = try LKAICommandTestSupport.runLKAI(arguments: arguments)

        // Then
        let lines = output.standardOutput.split(separator: "\n")
        #expect(lines.contains { $0.hasPrefix("USAGE: lkai ") })
        #expect(output.terminationStatus == 0)
    }

    // spectra-scenario: cli-root-command / Request help together with undefined input
    // spectra-scenario: cli-root-command / Request help together with undefined input / help with undefined input
    /// 驗證說明旗標與 `lkai` 沒有定義的選項或引數一起給時，不論先後都是說明優先：
    /// 標準輸出有一行以 `USAGE: lkai `（含結尾空格）開頭，標準錯誤為空，退出碼為 0
    ///
    /// - Parameter arguments: 傳給 `lkai` 的命令列引數，對應範例表的三列
    /// - Note: 未定義輸入的拒絕（`lkai_未定義的輸入_…`）在沒有說明旗標時才成立
    @Test(arguments: [
        ["-h", "--bogus"],
        ["--help", "foo"],
        ["--bogus", "-h"],
    ])
    func lkai_說明旗標加未定義的輸入_印出說明且退出碼為0(arguments: [String]) throws {
        // Given

        // When
        let output = try LKAICommandTestSupport.runLKAI(arguments: arguments)

        // Then
        let lines = output.standardOutput.split(separator: "\n")
        #expect(lines.contains { $0.hasPrefix("USAGE: lkai ") })
        #expect(output.standardError.isEmpty)
        #expect(output.terminationStatus == 0)
    }

    // spectra-scenario: cli-output-language / Apply the language wherever the option appears
    // spectra-scenario: cli-output-language / Apply the language wherever the option appears / option positions
    /// 驗證 `--output-language zh-TW` 不論出現在哪個位置、寫成哪一種形式，說明的簡介都是 `zh-Hant`，退出碼為 0
    ///
    /// - Parameter arguments: 傳給 `lkai` 的命令列引數，對應範例表的五列
    /// - Note: 期望的簡介以 `LKAICLIText` 查出，說明以固定的寬度產生，簡介不會折行
    @Test(arguments: [
        ["--output-language", "zh-TW", "-h"],
        ["-h", "--output-language", "zh-TW"],
        ["--output-language=zh-TW", "--help"],
        ["--output-language", "en-US", "--output-language", "zh-TW", "-h"],
        ["--output-language", "zh-TW"],
    ])
    func lkai_輸出語言選項在各種位置_說明的簡介是正體中文且退出碼為0(arguments: [String]) throws {
        // Given
        let expectedAbstract = LKAICLIText.helpAbstract.string(in: .zhTW)

        // When
        let output = try LKAICommandTestSupport.runLKAI(arguments: arguments)

        // Then
        #expect(output.standardOutput.contains(expectedAbstract))
        #expect(output.terminationStatus == 0)
    }

    // spectra-scenario: cli-output-language / Reject an unsupported language
    // spectra-scenario: cli-output-language / Reject an unsupported language / unsupported values
    /// 驗證 `--output-language` 的值不支援時，標準錯誤第一行以 `Error: ` 開頭並含該值，
    /// 有一行以 `Help:` 開頭並含 `en` 的 `--output-language` 說明，標準輸出為空，退出碼為 64
    ///
    /// - Parameter arguments: 傳給 `lkai` 的命令列引數，對應範例表的兩列
    /// - Note: 期望的說明以 `LKAICLIText` 查出；`Help:` 那一行重複的是 `en` 的說明，即使前面還有合法的值
    @Test(arguments: [
        ["--output-language", "ja-JP", "--provider", "openai"],
        ["--output-language", "ja-JP", "--output-language", "zh-TW", "--provider", "openai"],
    ])
    func lkai_不支援的輸出語言_錯誤與選項說明都是英文且退出碼為64(arguments: [String]) throws {
        // Given
        let expectedHelp = LKAICLIText.helpOutputLanguage.string(in: .enUS)

        // When
        let output = try LKAICommandTestSupport.runLKAI(arguments: arguments)

        // Then
        let lines = output.standardError.split(separator: "\n", omittingEmptySubsequences: false)
        let firstLine = try #require(lines.first)
        let helpLine = lines.first { $0.hasPrefix("Help:") }
        #expect(firstLine.hasPrefix("Error: "))
        #expect(firstLine.contains("ja-JP"))
        #expect(helpLine?.contains(expectedHelp) == true)
        #expect(output.standardOutput.isEmpty)
        #expect(output.terminationStatus == 64)
    }

    // spectra-scenario: cli-output-language / Keep the help headings in English
    /// 驗證輸出語言是 `zh-TW` 時，說明的標題仍是英文：有一行以 `USAGE: lkai ` 開頭，有一行剛好是 `OPTIONS:`，
    /// 而簡介是 `zh-Hant`
    @Test
    func lkai_輸出語言為zhTW的說明_標題維持英文且簡介是正體中文() throws {
        // Given
        let expectedAbstract = LKAICLIText.helpAbstract.string(in: .zhTW)

        // When
        let output = try LKAICommandTestSupport.runLKAI(
            arguments: ["--output-language", "zh-TW", "-h"]
        )

        // Then
        let lines = output.standardOutput.split(separator: "\n")
        #expect(lines.contains { $0.hasPrefix("USAGE: lkai ") })
        #expect(lines.contains("OPTIONS:"))
        #expect(output.standardOutput.contains(expectedAbstract))
    }

    // spectra-scenario: cli-output-language / Keep a parse error in English
    /// 驗證輸出語言是 `zh-TW` 時，解析錯誤仍是英文：標準錯誤第一行剛好是 `Error: Unknown option '--bogus'`，
    /// 標準輸出為空，退出碼為 64
    ///
    /// - Note: 這是回歸防護：往後若把解析器的錯誤也翻譯，這個測試會失敗
    @Test
    func lkai_輸出語言為zhTW的解析錯誤_訊息維持英文且退出碼為64() throws {
        // Given

        // When
        let output = try LKAICommandTestSupport.runLKAI(
            arguments: ["--output-language", "zh-TW", "--bogus"]
        )

        // Then
        let lines = output.standardError.split(separator: "\n", omittingEmptySubsequences: false)
        let firstLine = try #require(lines.first)
        #expect(firstLine == "Error: Unknown option '--bogus'")
        #expect(output.standardOutput.isEmpty)
        #expect(output.terminationStatus == 64)
    }

    // spectra-scenario: cli-output-language / Use English by default even on a Chinese system
    /// 驗證沒有給 `--output-language` 時，說明的簡介是 `en`，不受系統偏好語言影響
    ///
    /// - Note: 只有系統偏好語言以 `zh-Hant` 開頭時，才驗得到「中文系統仍用英文」這個前提；
    ///   前提是否成立記在斷言的說明裡，前提不成立時測試照樣執行，不失敗也不略過
    /// - Note: 這是回歸防護：往後若說明改成跟隨系統語言，簡介在中文系統上變成中文，這個測試會失敗
    @Test
    func lkai_沒有給輸出語言_說明的簡介是英文且不受系統語言影響() throws {
        // Given
        let expectedAbstract = LKAICLIText.helpAbstract.string(in: .enUS)
        let preferredLanguages = Locale.preferredLanguages
        let isChineseSystem = preferredLanguages.first?.hasPrefix("zh-Hant") == true
        let comment: Comment = "系統偏好語言：\(preferredLanguages)；以 zh-Hant 開頭（前提成立）：\(isChineseSystem)"

        // When
        let output = try LKAICommandTestSupport.runLKAI(arguments: ["-h"])

        // Then
        #expect(output.standardOutput.contains(expectedAbstract), comment)
    }

    // spectra-scenario: cli-chat / Report the first failing rule
    // spectra-scenario: cli-chat / Report the first failing rule / validation rules in order
    // spectra-scenario: cli-chat / Check the expiration of the Codex access token
    // spectra-scenario: cli-chat / Check the expiration of the Codex access token / access token expiry
    /// 驗證十一條輸入規則各自被破壞時，標準錯誤第一行以 `Error: ` 開頭並含範例表指定的詞，
    /// 標準錯誤有一行以 `Usage: lkai ` 開頭，標準輸出為空，退出碼為 64
    ///
    /// - Parameter testCase: 一列範例：傳給 `lkai` 的引數、錯誤訊息要含有的詞（可以有多個，
    ///   每一個都要含有），以及標準錯誤不可以含有的文字（有給才檢查）
    /// - Note: 用法那一行以 `Usage: lkai ` 開頭，含結尾的空格；2026-11-23 實測，輸入錯誤時標準錯誤的
    ///   第二行是 `Usage: lkai --provider <provider> ...`，說明畫面的 `USAGE:` 是全大寫，不是這一行
    /// - Note: 行程在新建的空資料夾內執行，第六列的 `missing.txt` 才一定不存在
    /// - Note: 預設的環境沒有任何一家供應商讀取金鑰的環境變數，第十列才會缺少金鑰
    /// - Note: 第十一列以 `--apiKey` 給一個已經到期的 Codex access token，標準錯誤不可以含有這個 token；
    ///   第一行要同時含有到期時間、`LKAI_CODEX_ACCESS_TOKEN` 與 `tokens.access_token`，
    ///   所以訊息中途被換行切開時，這個測試會失敗
    @Test(arguments: [
        ValidationCase(arguments: ["-m", "x", "-p", "hi"], expectedTokens: ["--provider"]),
        ValidationCase(
            arguments: ["--provider", "openai", "-p", "hi"],
            expectedTokens: ["--model"]
        ),
        ValidationCase(
            arguments: ["--provider", "openai", "-m", "x", "-p", "hi", "-f", "a.txt"],
            expectedTokens: ["--prompt-file"]
        ),
        ValidationCase(
            arguments: ["--provider", "openai", "-m", "x"],
            expectedTokens: ["--prompt"]
        ),
        ValidationCase(
            arguments: ["--provider", "openai", "-m", "x", "-f", "a.json"],
            expectedTokens: ["--prompt-file"]
        ),
        ValidationCase(
            arguments: ["--provider", "openai", "-m", "x", "-f", "missing.txt"],
            expectedTokens: ["missing.txt"]
        ),
        ValidationCase(
            arguments: ["--provider", "openai", "-m", "x", "-p", " "],
            expectedTokens: ["--prompt"]
        ),
        ValidationCase(
            arguments: ["--provider", "openai", "-m", "x", "-p", "hi", "--max-output-tokens", "0"],
            expectedTokens: ["--max-output-tokens"]
        ),
        ValidationCase(
            arguments: ["--provider", "openai", "-m", "x", "-p", "hi", "--timeout", "0"],
            expectedTokens: ["--timeout"]
        ),
        ValidationCase(
            arguments: ["--provider", "openai", "-m", "x", "-p", "hi"],
            expectedTokens: ["LKAI_OPENAI_API_KEY"]
        ),
        ValidationCase(
            arguments: [
                "--provider", "codex", "-m", "x", "-p", "hi",
                "--apiKey", "eyJhbGciOiJub25lIn0.eyJleHAiOjF9.c2ln",
            ],
            expectedTokens: [
                "1970-01-01T00:00:01Z",
                "LKAI_CODEX_ACCESS_TOKEN",
                "tokens.access_token",
            ],
            forbiddenText: "eyJhbGciOiJub25lIn0.eyJleHAiOjF9.c2ln"
        ),
    ])
    func lkai_違反輸入規則_錯誤訊息含指定的詞且退出碼為64(testCase: ValidationCase) throws {
        // Given
        let directory = try LKAICommandTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // 清理失敗可忽略，因為只是暫存資料夾

        // When
        let output = try LKAICommandTestSupport.runLKAI(
            arguments: testCase.arguments,
            currentDirectory: directory
        )

        // Then
        let lines = output.standardError.split(separator: "\n", omittingEmptySubsequences: false)
        let firstLine = try #require(lines.first)
        let hasUsageLine = lines.contains { $0.hasPrefix("Usage: lkai ") }
        #expect(firstLine.hasPrefix("Error: "))
        for token in testCase.expectedTokens {
            #expect(firstLine.contains(token), "第一行沒有含 \(token)：\(firstLine)")
        }
        #expect(hasUsageLine)
        #expect(output.standardOutput.isEmpty)
        #expect(output.terminationStatus == 64)
        if let forbiddenText = testCase.forbiddenText {
            #expect(!output.standardError.contains(forbiddenText))
        }
    }

    // spectra-scenario: cli-chat / Report a missing Codex access token
    /// 驗證 `--provider codex` 沒有給 `--apiKey`，環境變數也沒有值時，標準錯誤第一行以 `Error: ` 開頭並含
    /// `LKAI_CODEX_ACCESS_TOKEN`、`--apiKey` 與 `tokens.access_token`，而且不稱缺少的值為 API key，
    /// 標準輸出為空，退出碼為 64
    ///
    /// - Note: 預設的環境沒有任何一家供應商讀取金鑰的環境變數，所以 codex 才一定缺少 access token
    /// - Note: 這是範例表 validation rules in order 第十列（沒有 API 金鑰）在 codex 的情況；
    ///   第十列在 openai 的情況由 `lkai_違反輸入規則_…` 驗證
    @Test
    func lkai_codex沒有給access_token_錯誤含環境變數與tokens_access_token且退出碼為64() throws {
        // Given
        let arguments = ["--provider", "codex", "-m", "gpt-6-luna", "-p", "hi"]

        // When
        let output = try LKAICommandTestSupport.runLKAI(arguments: arguments)

        // Then
        let lines = output.standardError.split(separator: "\n", omittingEmptySubsequences: false)
        let firstLine = try #require(lines.first)
        #expect(firstLine.hasPrefix("Error: "))
        for token in ["LKAI_CODEX_ACCESS_TOKEN", "--apiKey", "tokens.access_token"] {
            #expect(firstLine.contains(token), "第一行沒有含 \(token)：\(firstLine)")
        }
        #expect(!firstLine.contains("API key"))
        #expect(output.standardOutput.isEmpty)
        #expect(output.terminationStatus == 64)
    }

    // spectra-scenario: cli-chat / Reject a blank prompt
    // spectra-scenario: cli-chat / Reject a blank prompt / blank prompt sources
    /// 驗證提示詞檔案只有空格與 LF（`\n`）時，標準錯誤第一行以 `Error: ` 開頭並含檔名 `blank.md`，
    /// 標準輸出為空，退出碼為 64
    ///
    /// - Note: 這是範例表 blank prompt sources 的第二列；第一列（`--prompt` 只有空白）由
    ///   `LKAIChatInputTests` 驗證
    /// - Note: 行程以暫存資料夾為工作目錄，所以 `-f blank.md` 的相對路徑指到剛寫入的檔案；
    ///   預設的環境沒有任何一家供應商讀取金鑰的環境變數，空白提示詞的檢查排在金鑰之前，
    ///   錯誤才會指出 `blank.md`
    @Test
    func lkai_提示詞檔案只有空格與LF_錯誤含檔名且退出碼為64() throws {
        // Given
        let directory = try LKAICommandTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // 清理失敗可忽略，因為只是暫存資料夾
        let fileURL = directory.appending(path: "blank.md")
        try "  \n \n".write(to: fileURL, atomically: true, encoding: .utf8)

        // When
        let output = try LKAICommandTestSupport.runLKAI(
            arguments: ["--provider", "openai", "-m", "x", "-f", "blank.md"],
            currentDirectory: directory
        )

        // Then
        #expect(output.standardOutput.isEmpty)
        #expect(output.terminationStatus == 64)
        let lines = output.standardError.split(separator: "\n", omittingEmptySubsequences: false)
        let firstLine = try #require(lines.first)
        #expect(firstLine.hasPrefix("Error: "))
        #expect(firstLine.contains("blank.md"))
    }

    // spectra-scenario: cli-chat / Keep the key out of error output
    /// 驗證輸入檢查失敗時，標準輸出與標準錯誤都不含 `--apiKey` 給的金鑰
    ///
    /// - Note: 金鑰是 `sk-secret-123`，`--max-output-tokens 0` 讓檢查在金鑰之前失敗，
    ///   錯誤訊息只寫出選項名稱，不回顯任何選項的值
    @Test
    func lkai_輸入檢查失敗_輸出不含金鑰且退出碼為64() throws {
        // Given
        let arguments = [
            "--provider", "openai", "-m", "gpt-6-luna", "-p", "hi",
            "--apiKey", "sk-secret-123", "--max-output-tokens", "0",
        ]

        // When
        let output = try LKAICommandTestSupport.runLKAI(arguments: arguments)

        // Then
        let lines = output.standardError.split(separator: "\n", omittingEmptySubsequences: false)
        let firstLine = try #require(lines.first)
        #expect(firstLine.hasPrefix("Error: "))
        #expect(firstLine.contains("--max-output-tokens"))
        #expect(!output.standardOutput.contains("sk-secret-123"))
        #expect(!output.standardError.contains("sk-secret-123"))
        #expect(output.terminationStatus == 64)
    }

    // spectra-scenario: cli-output-language / Translate a validation failure
    /// 驗證輸出語言是 `zh-TW` 時，輸入檢查失敗的訊息是 `zh-Hant`：標準錯誤第一行正好是 `Error: `
    /// 加上缺少 `--provider` 的 `zh-Hant` 訊息，退出碼為 64
    ///
    /// - Note: 期望的訊息以 `LKAIChatInputError` 查出，不在測試裡寫死翻譯
    @Test
    func lkai_輸出語言為zhTW的輸入檢查失敗_訊息是正體中文且退出碼為64() throws {
        // Given
        let expectedFirstLine = "Error: " + LKAIChatInputError.missingProvider.message(in: .zhTW)

        // When
        let output = try LKAICommandTestSupport.runLKAI(
            arguments: ["--output-language", "zh-TW", "-m", "x", "-p", "hi"]
        )

        // Then
        let lines = output.standardError.split(separator: "\n", omittingEmptySubsequences: false)
        let firstLine = try #require(lines.first)
        #expect(firstLine == expectedFirstLine)
        #expect(output.terminationStatus == 64)
    }

    // spectra-scenario: cli-chat / Only a non-chat option is given
    /// 驗證只給 `--stream` 這類不屬於對話的選項時，標準輸出印出用法，標準錯誤為空，退出碼為 0
    ///
    /// - Note: 這是回歸防護：往後若只給不屬於對話的選項時不再印出用法（例如改成丟出輸入錯誤），
    ///   這個測試會失敗
    @Test
    func lkai_只給stream_印出用法且退出碼為0() throws {
        // Given

        // When
        let output = try LKAICommandTestSupport.runLKAI(arguments: ["--stream"])

        // Then
        #expect(output.standardOutput.contains("USAGE: lkai"))
        #expect(output.standardError.isEmpty)
        #expect(output.terminationStatus == 0)
    }

    // spectra-scenario: cli-chat / Reject a value the parser does not accept
    /// 驗證 `--provider` 的值解析器不接受時，標準錯誤第一行以 `Error: ` 開頭並含該值，
    /// 標準輸出為空，退出碼為 64
    ///
    /// - Note: 這是回歸防護：往後若 `--provider` 的值不再由解析器檢查（例如改成接受任何字串，
    ///   到後面才丟出別的錯誤），這個測試會失敗
    @Test
    func lkai_provider的值不被接受_錯誤含該值且退出碼為64() throws {
        // Given

        // When
        let output = try LKAICommandTestSupport.runLKAI(
            arguments: ["--provider", "bogus", "-m", "x", "-p", "hi"]
        )

        // Then
        let lines = output.standardError.split(separator: "\n", omittingEmptySubsequences: false)
        let firstLine = try #require(lines.first)
        #expect(firstLine.hasPrefix("Error: "))
        #expect(firstLine.contains("bogus"))
        #expect(output.standardOutput.isEmpty)
        #expect(output.terminationStatus == 64)
    }

    /// 驗證輸出語言是 `zh-TW`、`--provider` 的值被解析器拒絕時，標準錯誤有一行以 `Help:` 開頭，
    /// 內容含 `--provider` 的 `zh-Hant` 說明，退出碼為 64
    ///
    /// - Note: 2026-11-23 實測，這一行是 `Help:  --provider <provider>  要使用的 AI 服務。送出提示詞時必填。`；
    ///   `Help:` 行由 swift-argument-parser 直接接上選項說明，不依終端機寬度折行：
    ///   2026-11-23 以 `COLUMNS=40` 實測，這一行仍是完整的一行
    /// - Note: 依據 cli-output-language「Translated command text」的本文：錯誤訊息附的選項說明也是
    ///   輸出語言的翻譯；這一點沒有對應的 Scenario，所以不加 `spectra-scenario` 標記
    /// - Note: 期望的說明以 `LKAICLIText` 查出，不在測試裡寫死翻譯
    @Test
    func lkai_輸出語言為zhTW且provider的值被拒絕_Help行含正體中文的選項說明且退出碼為64() throws {
        // Given
        let expectedHelp = LKAICLIText.helpProvider.string(in: .zhTW)

        // When
        let output = try LKAICommandTestSupport.runLKAI(
            arguments: ["--output-language", "zh-TW", "--provider", "bogus"]
        )

        // Then
        let lines = output.standardError.split(separator: "\n")
        let hasTranslatedHelpLine = lines.contains {
            $0.hasPrefix("Help:") && $0.contains(expectedHelp)
        }
        #expect(hasTranslatedHelpLine)
        #expect(output.terminationStatus == 64)
    }

    // spectra-scenario: cli-chat / Reject an unknown effort value
    /// 驗證 `--effort` 的值解析器不接受時，標準錯誤第一行以 `Error: ` 開頭並含該值，
    /// 標準輸出為空，退出碼為 64
    ///
    /// - Note: 沒有送出對話請求，由退出碼 64 與標準輸出為空確認：值在解析時就被拒絕，
    ///   請求若真的送出，會是別的退出碼，或標準輸出有內容
    /// - Note: 這是回歸防護：往後若 `--effort` 的值不再由解析器檢查（例如改成接受任何字串，
    ///   到後面才丟出別的錯誤），這個測試會失敗
    @Test
    func lkai_effort的值不被接受_錯誤含該值且退出碼為64() throws {
        // Given
        let arguments = [
            "--provider", "openai", "-m", "x", "-p", "hi", "--apiKey", "sk-test",
            "--effort", "bogus",
        ]

        // When
        let output = try LKAICommandTestSupport.runLKAI(arguments: arguments)

        // Then
        let lines = output.standardError.split(separator: "\n", omittingEmptySubsequences: false)
        let firstLine = try #require(lines.first)
        #expect(firstLine.hasPrefix("Error: "))
        #expect(firstLine.contains("bogus"))
        #expect(output.standardOutput.isEmpty)
        #expect(output.terminationStatus == 64)
    }

    // spectra-scenario: cli-chat / List the effort values in the help
    /// 驗證 `--help` 的標準輸出列出 `--effort <effort>`，以及它的七個值，退出碼為 0
    ///
    /// - Note: 七個值以 `(values: none, minimal, low, medium, high, xhigh, max)` 一整段比對，
    ///   順序也要一致；`--provider` 的值清單不同，所以這一段只可能來自 `--effort`
    /// - Note: 說明以固定的寬度產生，`(values: …)` 不會被折行切開
    @Test
    func lkai_要求說明_列出effort選項與七個值且退出碼為0() throws {
        // Given
        let expectedOption = "--effort <effort>"
        let expectedValues = "(values: none, minimal, low, medium, high, xhigh, max)"

        // When
        let output = try LKAICommandTestSupport.runLKAI(arguments: ["--help"])

        // Then
        #expect(output.standardOutput.contains(expectedOption))
        #expect(output.standardOutput.contains(expectedValues))
        #expect(output.terminationStatus == 0)
    }

    // spectra-scenario: cli-chat / Pass a prompt that begins with a dash
    // spectra-scenario: cli-chat / Pass a prompt that begins with a dash / dash-prefixed prompt text
    /// 驗證以 `-` 開頭的提示詞，以獨立的引數傳給 `-p` 時被解析器拒絕：標準錯誤第一行與範例表逐字相同，
    /// 退出碼為 64
    ///
    /// - Parameters:
    ///   - promptArguments: `-p` 加上以 `-` 開頭的提示詞，對應範例表中被拒絕的兩列
    ///   - expectedFirstLine: 標準錯誤的第一行
    /// - Note: 被接受的三列由 `LKAICommandTests` 驗證請求的訊息文字
    /// - Note: 這是回歸防護：往後若以 `-` 開頭的提示詞改成被接受，或解析器的錯誤訊息改變寫法，
    ///   這個測試會失敗
    @Test(arguments: [
        (["-p", "- item"], "Error: Missing value for '-p <prompt>'"),
        (["-p", "--- a/file"], "Error: Invalid option: --- a/file"),
    ] as [([String], String)])
    func lkai_以破折號開頭的提示詞當獨立引數_被拒絕且退出碼為64(
        promptArguments: [String],
        expectedFirstLine: String
    ) throws {
        // Given
        let arguments = ["--provider", "openai", "-m", "x"] + promptArguments

        // When
        let output = try LKAICommandTestSupport.runLKAI(arguments: arguments)

        // Then
        let lines = output.standardError.split(separator: "\n", omittingEmptySubsequences: false)
        let firstLine = try #require(lines.first)
        #expect(firstLine == expectedFirstLine)
        #expect(output.terminationStatus == 64)
    }
}

// MARK: - Nested Types

extension LKAICommandProcessTests {

    /// 輸入規則被破壞的一列範例：傳給 `lkai` 的引數，以及錯誤訊息要含有的詞
    struct ValidationCase: Sendable {

        /// 傳給 `lkai` 的命令列引數
        let arguments: [String]

        /// 標準錯誤第一行要含有的詞，每一個都要含有：選項名稱、檔案路徑、環境變數名稱或到期時間
        let expectedTokens: [String]

        /// 標準錯誤不可以含有的文字，例如 `--apiKey` 給的 token；沒給為 nil，就不檢查
        var forbiddenText: String?
    }
}
