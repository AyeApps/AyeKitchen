import Foundation

/// Registro de push remoto: preparado y DESACTIVADO.
///
/// Contrato futuro (docs/app-config-contract.md): al activarse, `register` hará
/// `PUT /v1/apps/kitchen/devices/{installId}` con el token del dispositivo y los consentimientos,
/// y `unregister` hará `DELETE /v1/apps/kitchen/devices/{installId}`. El `installId` es el de
/// `ReminderPreferencesStore` y no se relaciona con la cuenta.
/// En este bloque no hacen nada y ninguna pantalla los llama.
enum PushRegistration {
    static let isAvailable = false

    static func register(installId: String) async {
        guard isAvailable else { return }
    }

    static func unregister(installId: String) async {
        guard isAvailable else { return }
    }
}
