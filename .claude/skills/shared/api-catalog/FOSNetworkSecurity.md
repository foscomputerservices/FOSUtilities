# FOSNetworkSecurity API Catalog

Curated map of FOSNetworkSecurity's public API, organized by task — hardening
the connection between a client and its server. Before writing a
`URLSessionDelegate` that answers TLS challenges, or computing certificate
hashes by hand — check here first.

## Transport Security

Three pieces that compose: a server certificate pin, a mutual-TLS policy that
a `URLSession` enforces, and a client identity the policy presents. Pins work
on every platform; the session and the PKCS#12 identity are Apple-only.

### Pin a server's certificate — `SPKIPin` / `ServerCertPinning` / `spkiPin()`
Reach for this when: a client must trust exactly one server key, not whatever
certificate a public CA vouches for. A pin hashes the certificate's public-key
info, so it survives a renewal that keeps the same key. Pins are `Codable` as a
bare string, so a set of them rides a configuration file. `spkiPin()` takes
either a DER-encoded certificate or a parsed `Certificate` (the server side,
checking a TLS peer).
Don't hash the whole certificate — a renewal would break the pin.

```swift
let pin = try ServerCertPinning.spkiPin(ofCertificateDER: certificateDER)
let pins: Set<SPKIPin> = [SPKIPin(base64: pinnedBase64)]
```

### Pin the server and present a client certificate — `MutualTLS` / `ClientIdentityProvider` / `session()` <!-- apple-only -->
Reach for this when: building the `URLSession` for a server that must be
pinned, and may ask the client for a certificate (mutual TLS). The session
fails closed: a server whose key is not pinned is refused, and an identity that
cannot be loaded cancels the handshake rather than connecting anonymously.
With no `clientIdentity` the policy only pins the server. Hand the session to
`MVVMEnvironment(session:)` or `processRequest(session:)`; keep it alive while
its requests run.
Don't write the `URLSessionDelegate` that answers the TLS challenges — this is it.

```swift
let session = URLSession.session(
    config: DataFetch.urlSessionConfiguration(),
    mutualTLS: MutualTLS(serverPins: pins, clientIdentity: identity)
)
```

### Client identity from a bundled PKCS#12 file — `PKCS12ClientIdentity` <!-- apple-only -->
Reach for this when: the app carries its client certificate and private key as
one PKCS#12 file (`.p12`/`.pfx`) with a passphrase. The identity is imported in
memory — nothing is added to the keychain — and the file's intermediates are
presented with it. A bad file or wrong passphrase throws
`PKCS12ClientIdentity.ImportError` at the initializer, never later in the
handshake. Conform your own type to `ClientIdentityProvider` instead when the
identity lives somewhere else (for example, the keychain).
Don't call `SecPKCS12Import` and build the `URLCredential` yourself.

```swift
let p12 = try Data(contentsOf: Bundle.main.url(forResource: "client", withExtension: "p12")!)
let identity = try PKCS12ClientIdentity(pkcs12: p12, passphrase: passphrase)
```
