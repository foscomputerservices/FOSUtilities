// PKCS12ClientIdentityTests.swift
//
// Copyright 2026 FOS Computer Services, LLC
//
// Licensed under the Apache License, Version 2.0 (the  License);
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//     http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.

// The fixtures were made once with OpenSSL's defaults:
//   a P-256 CA "fos-pkcs12-fixture-ca" signs a P-256 leaf "fos-pkcs12-fixture-client";
//   clientP12 = leaf key + leaf + CA (`openssl pkcs12 -export -certfile ca.pem`);
//   certificateOnlyP12 = leaf alone (`-nokeys`). Both use passphrase "fixture-passphrase".

#if canImport(Security)
import FOSNetworkSecurity
import Foundation
import Security
import Synchronization
import Testing

struct PKCS12ClientIdentityTests {
    @Test func credentialPresentsTheFilesLeafCertificate() throws {
        let credential = try PKCS12ClientIdentity(pkcs12: clientP12(), passphrase: passphrase)
            .clientCredential()

        let identity = try #require(credential.identity)
        var certificate: SecCertificate?
        #expect(SecIdentityCopyCertificate(identity, &certificate) == errSecSuccess)
        let der = try SecCertificateCopyData(#require(certificate)) as Data
        #expect(try der == leafCertificateDER())
    }

    @Test func credentialPresentsTheFilesIntermediates() throws {
        let credential = try PKCS12ClientIdentity(pkcs12: clientP12(), passphrase: passphrase)
            .clientCredential()

        let subjects = credential.certificates.map { certificate in
            // swiftlint:disable:next force_cast
            SecCertificateCopySubjectSummary(certificate as! SecCertificate) as String?
        }
        #expect(subjects == ["fos-pkcs12-fixture-ca"])
    }

    @Test func importLeavesNothingInTheKeychain() throws {
        _ = try PKCS12ClientIdentity(pkcs12: clientP12(), passphrase: passphrase)

        let query: [String: Any] = [
            kSecClass as String: kSecClassCertificate,
            kSecAttrLabel as String: "fos-pkcs12-fixture-client",
            kSecMatchLimit as String: kSecMatchLimitAll
        ]
        var found: CFTypeRef?
        #expect(SecItemCopyMatching(query as CFDictionary, &found) == errSecItemNotFound)
    }

    @Test func wrongPassphraseIsRefused() {
        #expect(throws: PKCS12ClientIdentity.ImportError.wrongPassphrase) {
            try PKCS12ClientIdentity(pkcs12: clientP12(), passphrase: "not-the-passphrase")
        }
    }

    @Test func dataThatIsNotPKCS12IsRefused() {
        #expect(throws: PKCS12ClientIdentity.ImportError.unreadable) {
            try PKCS12ClientIdentity(pkcs12: Data("not a PKCS#12 file".utf8), passphrase: passphrase)
        }
    }

    @Test func fileWithoutAPrivateKeyIsRefused() throws {
        let p12 = try #require(Data(base64Encoded: certificateOnlyP12B64))
        #expect(throws: PKCS12ClientIdentity.ImportError.noIdentity) {
            try PKCS12ClientIdentity(pkcs12: p12, passphrase: passphrase)
        }
    }

    @Test func mutualTLSSessionPresentsTheIdentity() throws {
        let identity = try PKCS12ClientIdentity(pkcs12: clientP12(), passphrase: passphrase)
        let session = URLSession.session(
            config: .ephemeral,
            mutualTLS: MutualTLS(serverPins: [], clientIdentity: identity)
        )
        defer { session.invalidateAndCancel() }
        let delegate = try #require(session.delegate)

        let challenge = URLAuthenticationChallenge(
            protectionSpace: URLProtectionSpace(
                host: "workspace.invalid",
                port: 443,
                protocol: NSURLProtectionSpaceHTTPS,
                realm: nil,
                authenticationMethod: NSURLAuthenticationMethodClientCertificate
            ),
            proposedCredential: nil,
            previousFailureCount: 0,
            failureResponse: nil,
            error: nil,
            sender: UnusedChallengeSender()
        )

        let answer = Mutex<(URLSession.AuthChallengeDisposition, URLCredential?)?>(nil)
        delegate.urlSession?(session, didReceive: challenge) { disposition, credential in
            answer.withLock { $0 = (disposition, credential) }
        }
        let received = answer.withLock { $0 }
        let (disposition, presented) = try #require(received)
        #expect(disposition == .useCredential)
        #expect(try presented == identity.clientCredential())
    }
}

// MARK: - Helpers

private let passphrase = "fixture-passphrase"

private func clientP12() throws -> Data {
    try #require(Data(base64Encoded: clientP12B64))
}

private func leafCertificateDER() throws -> Data {
    try #require(Data(base64Encoded: leafCertificateB64))
}

/// A delegate answers through its completion handler, so the sender is never called.
private final class UnusedChallengeSender: NSObject, URLAuthenticationChallengeSender, @unchecked Sendable {
    func use(_ credential: URLCredential, for challenge: URLAuthenticationChallenge) {}
    func continueWithoutCredential(for challenge: URLAuthenticationChallenge) {}
    func cancel(_ challenge: URLAuthenticationChallenge) {}
}

private let clientP12B64 = """
MIIF1AIBAzCCBYIGCSqGSIb3DQEHAaCCBXMEggVvMIIFazCCBBoGCSqGSIb3DQEHBqCCBAswggQHAgEAMIIEAAYJKoZIhvcNAQcBMF8GCSqGSIb3DQEFDTBSMDEGCSqGSIb3DQEFDDAkBBDK2zgTU0jtFCHVSRDX3qRZAgIIADAMBggqhkiG9w0CCQUAMB0GCWCGSAFlAwQBKgQQaEE1/JfE6y3b9zm07pWZQ4CCA5DL8kcxrY78cR15vABeWQaxXIF+Y1CxSp8W1hSzCwJVGf0C1+iEfB5cBzxC2/gI/rQ/iG2YmSbCShHu3qFOtI0KiGMEa9jJZ/gS4Qv7rwYqbWbVzTCA8ZnQ74P8vCmMxferkPkp3fL0MQqpiVq350ni9R8NdeQf+BPoWdnLNNdKxtJVFVw9jysmS5E2PdkfPBoLR75uPtMpPEzpODwH27nY4j0sCKwsdVzK2wJ5x8Goq2LwcGL1hcLy3WzHlu8cgMN1dhxGAABTzkDmLzxm/uAJocM37vIifB6xjeoSTUxpMrlY/PemjJXHRaNFvq2vSfGo8hTwVsKRfnX9Qmf105/BC+AzNn/UYeOBpB8lYPlV3i8Zgpt0I/0bxsntw4L6DMejGK46+5o++qoK8zi2Wg+ATDLzpcoGwAdb9o5FBrp7nGHtMBLofkBf+06HhJ5HqbMrqyaNXjxIQrLWMI2H2P8wTJMtO0OLJFRJ3YB/XcjLpahYcqDbIkNtFX7M5zhXgFkUfKLiaYCAusRlT1NPJIPYfjguqvTsxA/fAgKc2SwCeZKsYILVUlcaaKANFVvnOTkX/1kycaCnDSTYTFylgPAYG+4YRujYQrhUYk7PyCXOI2gr+//z2ttYi8vRV8vHg0MA5iX/+voqu3is9EcBG9m0xVk7Ai/rIRVVzgw5T+I8C939cNlVU/v0cbDDdq4o98wqystzAaMN2lUthoWeanKcZPwkYsxGNp+F8eKnjJC+guEI/LJjj65oqw6N9ByL2QP59Gzmvs/9CtFOIGd/VMQ2wyaEGkcK8MgKwmFe5cw3Qtzm20BqFVcClbggfn+P4jvk9hvl15cMcOcvRfYjqgWmSu3Wbp99Tgb2r0sEDxg+5CgY6b9r1JOwwDC2vyG69U0V4kX2Lrj8e8I/bNKf2fJ5BeuQo/EyVC5rwK7zsFa9IuQc2P9YctGXyMPgDq3bVYQo0EigeEv56xeDSQs8ZWnwMbAae5X0Q+bbCnxmtNRdR5iw+rpQTegAlHj/Guf9OMxz2zbbYwIJL4UEaLG5kF+2whWu+0CV8MxlN7mndL0zXL5f+VqSnoFFgJPewJARTeN2WNB5f3eclrt7T2rh18B+62/BjnXO87kq0JgKBb+p1TR3oj5QxZ/VZU4Tvn+bU6geyO+nrr+WAUKmoKmIjlGs5uasbBnIADx5ADqid7tcrGssSxVT0UBkBSdldSiH+fowggFJBgkqhkiG9w0BBwGgggE6BIIBNjCCATIwggEuBgsqhkiG9w0BDAoBAqCB9zCB9DBfBgkqhkiG9w0BBQ0wUjAxBgkqhkiG9w0BBQwwJAQQDmpjh1Em95MIrSvMup8ZkgICCAAwDAYIKoZIhvcNAgkFADAdBglghkgBZQMEASoEEMJCBowZs6ulY6VUB7zgEvEEgZCiC/82Gd9wMYvaZJJa9Bw5/N75Ai5eHhSyZjqoeCqDlwPDn8o5brCrdOAfrUpitIrkJz4OqGq9HsASI8PKFm7sAlLHT4dV6uAPP3F795JIARGOoKjLPb+atopeZ5O57x4yirLGgnGhd4S7pcfdfsUo5jdRLRp73V2T7gS79zqqmR0otbRPBna/w2n34x17J8IxJTAjBgkqhkiG9w0BCRUxFgQUJkH4XgiNIIpNy/v592wHGVxHzDkwSTAxMA0GCWCGSAFlAwQCAQUABCDyzBdeYJWdN+0g4F+op4d10FOy2poCTVVL9ggYaLaf/QQQVurLRi28gIaMlqbF3ECWrgICCAA=
"""

private let certificateOnlyP12B64 = """
MIICtwIBAzCCAmUGCSqGSIb3DQEHAaCCAlYEggJSMIICTjCCAkoGCSqGSIb3DQEHBqCCAjswggI3AgEAMIICMAYJKoZIhvcNAQcBMF8GCSqGSIb3DQEFDTBSMDEGCSqGSIb3DQEFDDAkBBAvz57P0qudd/1bkfnJqAAAAgIIADAMBggqhkiG9w0CCQUAMB0GCWCGSAFlAwQBKgQQ+SKVuztj9CRWkqOXhn12i4CCAcANM8TgE1qCVep+bt8loDct4oJ6oSzcutxtIfUElL/RIcOHInwDikFC8yfMIsGDtlsrgYsr7txL9PZXAJLAU27TmaSw7OvsYBCbZOnYGTrukhd/Uy8nBpFW8o5I6wp3my40+RUICfILJlpNNg1WOfeN0Y+PhWGyipTQgQ7c6tAc9vRlrPCPfNp4crHksOUalav9t6KcshUYcYxDNkxTF+iOmd39JFbCgV/iPGSmTT7Ish+YL1KUJpsTC55opOm2IP8np1os+ngUJ+jmMHgnxNgWLXnNn5WcobfgLwsH957aCm5Gkzy6FrGrEK3HAYqdZemVasdp4pC4Fr1IBjVqF/K29dLfF3gucS5xnQjprNaAXfJ93C8lrU4pvs9Jr7mxT3jKmPLFSppxY6nLs5hlrZZXmnUmtzaRsw2lszP4mw8mlN8nNOiyJqKDkdPS6DjbvI6IIiW3vYLARvcVdIGqDoGiFVPa/s6sk12y+9jxBl0OanQM0ECgQNjh9LEvqD4JhLjnFFPTGOEN4s/gd+2Ts6mCFCC0aBP98hDYLinY0T7P+aLLsJBRmpaQCn3pleVC0uLCBx9RUGvWeY2aD1YLr59FMEkwMTANBglghkgBZQMEAgEFAAQgkgpIehXrlnn/KEJH0F86FPbFkNj92utXDGV09EYx9OEEEKCKdxPw9hlDIuvjSQVscDcCAggA
"""

private let leafCertificateB64 = """
MIIBijCCATCgAwIBAgIUcatEJeINFtHdLXOUgtbl7AwxLIMwCgYIKoZIzj0EAwIwIDEeMBwGA1UEAwwVZm9zLXBrY3MxMi1maXh0dXJlLWNhMCAXDTI2MTIxNTE1NTY0NVoYDzIxMjYxMTIxMTU1NjQ1WjAkMSIwIAYDVQQDDBlmb3MtcGtjczEyLWZpeHR1cmUtY2xpZW50MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAEm6Puq7ic2i6oH37eI3sw01o/aM3aaFU15wDC0wOBWJvH+j9G9rbaGdsSLrmJf668enV1PlD/pYXRSeC0kEwvAaNCMEAwHQYDVR0OBBYEFNCLKLUfSwgEjmw0yGLmYw55JpReMB8GA1UdIwQYMBaAFDzpiD8YVjXjgplQFE6W84HyZGz8MAoGCCqGSM49BAMCA0gAMEUCIH/ZtxMrSMHrzEN8ZFwC8s4TVeeENDT5XtAuySWHGK5hAiEA5sJjesUwELVYN2u2AP9Jq1wtplnEKBl+9v/dj2iVSfo=
"""
#endif
