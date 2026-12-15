// PKCS12ClientIdentity.swift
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

#if canImport(Security)
import Foundation
import Security

/// A client identity for mutual TLS, made from a PKCS#12 file and its passphrase.
///
/// ```swift
/// let url = Bundle.main.url(forResource: "client", withExtension: "p12")!
/// let identity = try PKCS12ClientIdentity(
///     pkcs12: Data(contentsOf: url),
///     passphrase: passphrase
/// )
/// let session = URLSession.session(
///     config: DataFetch.urlSessionConfiguration(),
///     mutualTLS: MutualTLS(serverPins: serverPins, clientIdentity: identity)
/// )
/// ```
///
/// Use it when an app carries its client certificate and private key with it, as one PKCS#12
/// file (`.p12` or `.pfx`), and presents them to a server that asks for a client certificate.
///
/// The identity is imported in memory when you create the value: nothing is added to the
/// keychain, on any platform. A bad file or a wrong passphrase therefore fails here, at the
/// initializer, never later in the handshake.
///
/// The certificates the file carries after its leaf (its intermediates) are presented with the
/// identity, so the server can build the chain to its trusted root.
///
/// > Note: Available on Apple platforms only.
public struct PKCS12ClientIdentity: ClientIdentityProvider {
    private let credential: URLCredential

    /// Imports the identity from the contents of a PKCS#12 file.
    ///
    /// ```swift
    /// let identity = try PKCS12ClientIdentity(pkcs12: p12Data, passphrase: "secret")
    /// ```
    ///
    /// - Parameters:
    ///   - pkcs12: The contents of the PKCS#12 file. It must hold a certificate together with
    ///     its private key; when it holds more than one such pair, the first is used.
    ///   - passphrase: The passphrase that protects the file.
    /// - Throws: ``ImportError`` when the file cannot be read with `passphrase`, or holds no
    ///   certificate with its private key.
    public init(pkcs12: Data, passphrase: String) throws(ImportError) {
        let options: [String: Any] = [
            kSecImportExportPassphrase as String: passphrase,
            kSecImportToMemoryOnly as String: true
        ]
        var items: CFArray?
        let status = SecPKCS12Import(pkcs12 as CFData, options as CFDictionary, &items)

        switch status {
        case errSecSuccess:
            break
        case errSecAuthFailed:
            throw .wrongPassphrase
        default:
            throw .unreadable
        }

        guard let item = (items as? [[String: Any]])?.first,
              let identityRef = item[kSecImportItemIdentity as String],
              CFGetTypeID(identityRef as CFTypeRef) == SecIdentityGetTypeID() else {
            throw .noIdentity
        }
        // The type ID check above makes this cast safe.
        // swiftlint:disable:next force_cast
        let identity = identityRef as! SecIdentity

        // The chain is leaf first; URLCredential takes the identity plus the rest.
        let chain = item[kSecImportItemCertChain as String] as? [SecCertificate] ?? []
        self.credential = URLCredential(
            identity: identity,
            certificates: chain.count > 1 ? Array(chain.dropFirst()) : nil,
            persistence: .forSession
        )
    }

    /// Returns the imported identity as a credential for the client-certificate challenge.
    ///
    /// ``MutualTLS`` calls this during the handshake; you do not call it yourself.
    public func clientCredential() throws -> URLCredential {
        credential
    }
}

public extension PKCS12ClientIdentity {
    /// Why a PKCS#12 file could not be imported.
    ///
    /// ```swift
    /// do {
    ///     identity = try PKCS12ClientIdentity(pkcs12: p12Data, passphrase: passphrase)
    /// } catch .wrongPassphrase {
    ///     // The bundled passphrase does not match the bundled file.
    /// }
    /// ```
    enum ImportError: Error, Sendable {
        /// The passphrase does not open the file.
        case wrongPassphrase

        /// The data is not a PKCS#12 file this platform can read.
        case unreadable

        /// The file opened, but holds no certificate with its private key.
        case noIdentity
    }
}
#endif
