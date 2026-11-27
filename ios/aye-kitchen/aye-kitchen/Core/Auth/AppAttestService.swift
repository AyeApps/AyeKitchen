import CryptoKit
import DeviceCheck
import Foundation
import Security

nonisolated enum AttestPurpose: String, Sendable {
    case login
    case register
}

nonisolated struct AttestProof: Sendable {
    let keyId: String
    let assertion: String
    let challenge: String
}

nonisolated enum AppAttestError: Error, Sendable {
    case unsupported
    case failed
}

/// Prueba criptográfica con App Attest para entrar o crear cuenta con correo sin Turnstile.
///
/// Flujo en 4 pasos:
/// 1. Pide un reto (`register_key`) a aye-auth.
/// 2. Genera una llave en el Secure Enclave (`generateKey`), la atesta con Apple (`attestKey`)
///    y la registra en aye-auth (`attestRegister`); solo si el servidor responde bien guarda el `keyId`.
/// 3. Para cada login o registro, pide un reto (`login` o `register`) y firma `clientData` con `generateAssertion`.
/// 4. Envía `keyId`, la aserción y el reto junto con la petición de cuenta.
///
/// La llave pertenece a este iPhone físico, no a la sesión de la persona, por eso vive en su propia
/// entrada del llavero y no se borra al cerrar sesión ni al usar "Borrar mis datos".
actor AppAttestService {
    static let shared = AppAttestService()

    private static let keychainService = "com.ayeapps.ayekitchen.appattest"
    private static let keychainAccount = "key-id"

    private static var keychainBaseQuery: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount,
        ]
    }

    func proof(purpose: AttestPurpose, email: String) async throws -> AttestProof? {
        guard DCAppAttestService.shared.isSupported else {
            #if targetEnvironment(simulator)
            // El simulador no soporta App Attest; se envía sin prueba para poder probar contra aye-auth local.
            return nil
            #else
            throw AppAttestError.unsupported
            #endif
        }

        let normalizedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return try await generateProof(purpose: purpose, normalizedEmail: normalizedEmail, allowRetry: true)
    }

    func resetKey() {
        clearKeyId()
    }

    private func generateProof(purpose: AttestPurpose, normalizedEmail: String, allowRetry: Bool) async throws -> AttestProof {
        let keyId = try await ensureRegisteredKey()
        let challenge = try await NetworkService.shared.attestChallenge(purpose: purpose.rawValue)
        let clientData = Data("\(challenge):\(purpose.rawValue):\(normalizedEmail)".utf8)
        let clientDataHash = Data(SHA256.hash(data: clientData))

        do {
            let assertion = try await DCAppAttestService.shared.generateAssertion(keyId, clientDataHash: clientDataHash)
            return AttestProof(
                keyId: keyId,
                assertion: assertion.base64EncodedString(),
                challenge: challenge
            )
        } catch let error as DCError where error.code == .invalidKey && allowRetry {
            // La llave dejó de ser válida (p. ej. al reinstalar la app): se borra y se reintenta una sola vez.
            clearKeyId()
            return try await generateProof(purpose: purpose, normalizedEmail: normalizedEmail, allowRetry: false)
        } catch {
            throw AppAttestError.failed
        }
    }

    private func ensureRegisteredKey() async throws -> String {
        if let existing = loadKeyId() {
            return existing
        }

        let keyId: String
        do {
            keyId = try await DCAppAttestService.shared.generateKey()
        } catch {
            throw AppAttestError.failed
        }

        let challenge = try await NetworkService.shared.attestChallenge(purpose: "register_key")
        let clientDataHash = Data(SHA256.hash(data: Data(challenge.utf8)))

        let attestation: Data
        do {
            attestation = try await DCAppAttestService.shared.attestKey(keyId, clientDataHash: clientDataHash)
        } catch {
            throw AppAttestError.failed
        }

        try await NetworkService.shared.attestRegister(
            keyId: keyId,
            attestation: attestation.base64EncodedString(),
            challenge: challenge
        )
        // Solo se guarda si el servidor aceptó la atestación.
        saveKeyId(keyId)
        return keyId
    }

    // MARK: Llavero (fuera de la sesión)

    private func loadKeyId() -> String? {
        var query = Self.keychainBaseQuery
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data,
              let keyId = String(data: data, encoding: .utf8),
              !keyId.isEmpty else {
            return nil
        }
        return keyId
    }

    private func saveKeyId(_ keyId: String) {
        let data = Data(keyId.utf8)
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]
        let status = SecItemUpdate(Self.keychainBaseQuery as CFDictionary, attributes as CFDictionary)
        if status == errSecItemNotFound {
            SecItemAdd(Self.keychainBaseQuery.merging(attributes) { $1 } as CFDictionary, nil)
        }
    }

    private func clearKeyId() {
        SecItemDelete(Self.keychainBaseQuery as CFDictionary)
    }
}
