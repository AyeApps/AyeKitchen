import Foundation
import KitchenDomain

/// Banderas de emergencia: funciones que el servicio de configuración puede apagar
/// (por ejemplo "location", "backup_upload", "remote_messages"). Lee la configuración guardada,
/// así que funciona sin red. Dentro de una vista, la lectura se observa y la vista se redibuja.
enum RemoteFlags {
    static func isDisabled(_ flag: String) -> Bool {
        AppConfigService.shared.config?.isFeatureDisabled(flag) ?? false
    }
}
