import Foundation

nonisolated enum HTTPMethod: String, Sendable {
    case get = "GET"
    case post = "POST"
    case patch = "PATCH"
    case put = "PUT"
    case delete = "DELETE"
}

/// Único cliente HTTP de la app. Pone el token de la cuenta Aye, renueva la sesión una sola vez
/// ante un 401 y convierte las respuestas de error en `APIError`.
///
/// Uso desde un ViewModel:
///     let me: Me = try await NetworkService.shared.request(.get, "/me/")
///     try await NetworkService.shared.requestNoContent(.delete, "/ingredients/\(id)")
/// Las rutas salen tal cual de docs/api-contract.md (colecciones con `/` final, recursos sin ella).
actor NetworkService {
    static let shared = NetworkService()

    private let session: URLSession = .shared
    private var refreshTask: Task<Void, Error>?
    private var onSessionExpired: (@MainActor @Sendable () -> Void)?

    func setSessionExpiredHandler(_ handler: @escaping @MainActor @Sendable () -> Void) {
        onSessionExpired = handler
    }

    // MARK: API de AyeKitchen

    func request<T: Decodable & Sendable>(
        _ method: HTTPMethod = .get,
        _ path: String,
        query: [URLQueryItem] = [],
        body: (any Encodable & Sendable)? = nil
    ) async throws -> T {
        let data = try await perform(method, AppConfig.apiBaseURL, path, query: query, body: body, authorized: true)
        return try JSONCoding.decode(T.self, from: data)
    }

    /// JSON crudo de ida y vuelta, sin convertir llaves ni fechas: para el respaldo, que ya viene
    /// codificado por `KitchenCoding` y debe llegar al servidor y volver byte por byte.
    func requestRawJSON(
        _ method: HTTPMethod,
        _ path: String,
        query: [URLQueryItem] = [],
        json: Data? = nil
    ) async throws -> Data {
        try await perform(method, AppConfig.apiBaseURL, path, query: query, body: json.map(RawJSONBody.init), authorized: true)
    }

    /// Bytes crudos con Content-Type personalizado para subir o bajar imágenes de referencia (/backup/references).
    func requestRawData(
        _ method: HTTPMethod,
        _ path: String,
        query: [URLQueryItem] = [],
        data: Data? = nil,
        contentType: String? = nil
    ) async throws -> Data {
        let body = data.map { RawDataBody(data: $0, contentType: contentType ?? "application/octet-stream") }
        return try await perform(method, AppConfig.apiBaseURL, path, query: query, body: body, accept: "*/*", authorized: true)
    }

    /// Guarda la cuenta en la caché como si viniera de `GET /me/`, una vez elegida la carpeta de
    /// esa cuenta (así abre sin red la próxima vez).
    func cacheMe(_ me: Me) async {
        guard let data = try? JSONCoding.encode(me) else { return }
        await ResponseCache.shared.save(data, for: ResponseCache.key(path: "/me/", query: []))
    }

    /// La última respuesta guardada en la caché para la misma ruta y query (hoy solo `/me/`), o `nil`.
    /// No toca la red. Si el formato cambió y ya no decodifica, devuelve `nil`.
    func cached<T: Decodable & Sendable>(
        _ path: String,
        query: [URLQueryItem] = []
    ) async -> T? {
        guard let data = await ResponseCache.shared.load(for: ResponseCache.key(path: path, query: query)) else {
            return nil
        }
        return try? JSONCoding.decode(T.self, from: data)
    }

    func requestNoContent(
        _ method: HTTPMethod,
        _ path: String,
        query: [URLQueryItem] = [],
        body: (any Encodable & Sendable)? = nil
    ) async throws {
        _ = try await perform(method, AppConfig.apiBaseURL, path, query: query, body: body, authorized: true)
    }

    // MARK: Cuenta Aye (aye-auth)

    func register(name: String, email: String, password: String) async throws {
        let data = try await performAttestedAuth(purpose: .register, email: email, path: "/register") { proof in
            RegisterBody(
                name: name,
                email: email,
                password: password,
                appClient: AppConfig.appClient,
                attestKeyId: proof?.keyId,
                attestAssertion: proof?.assertion,
                attestChallenge: proof?.challenge
            )
        }
        try store(JSONCoding.decode(TokenResponse.self, from: data))
    }

    func login(email: String, password: String) async throws {
        let data = try await performAttestedAuth(purpose: .login, email: email, path: "/login") { proof in
            LoginBody(
                email: email,
                password: password,
                appClient: AppConfig.appClient,
                attestKeyId: proof?.keyId,
                attestAssertion: proof?.assertion,
                attestChallenge: proof?.challenge
            )
        }
        try store(JSONCoding.decode(TokenResponse.self, from: data))
    }

    func attestChallenge(purpose: String) async throws -> String {
        let body = AttestChallengeBody(purpose: purpose)
        let data = try await perform(.post, AppConfig.authBaseURL, "/attest/challenge", body: body, authorized: false)
        return try JSONCoding.decode(AttestChallengeResponse.self, from: data).challenge
    }

    func attestRegister(keyId: String, attestation: String, challenge: String) async throws {
        let body = AttestRegisterBody(keyId: keyId, attestation: attestation, challenge: challenge)
        _ = try await perform(.post, AppConfig.authBaseURL, "/attest/register", body: body, authorized: false)
    }

    private func performAttestedAuth(
        purpose: AttestPurpose,
        email: String,
        path: String,
        allowRetry: Bool = true,
        makeBody: (AttestProof?) -> any Encodable & Sendable
    ) async throws -> Data {
        let proof = try await AppAttestService.shared.proof(purpose: purpose, email: email)
        do {
            return try await perform(.post, AppConfig.authBaseURL, path, body: makeBody(proof), authorized: false)
        } catch let error as APIError where allowRetry && error.status == 400 && error.code == "ATTEST_KEY_UNKNOWN" {
            // El servidor no reconoce la llave guardada: la borramos y reintentamos una sola vez con llave nueva.
            await AppAttestService.shared.resetKey()
            return try await performAttestedAuth(purpose: purpose, email: email, path: path, allowRetry: false, makeBody: makeBody)
        }
    }

    func signInWithApple(identityToken: String, name: String?, email: String?) async throws {
        let body = AppleBody(identityToken: identityToken, name: name, email: email, appClient: AppConfig.appClient)
        let data = try await perform(.post, AppConfig.authBaseURL, "/oauth/apple", body: body, authorized: false)
        try store(JSONCoding.decode(TokenResponse.self, from: data))
    }

    /// Cierra la sesión en aye-auth si se puede; los tokens locales se borran siempre.
    func logout() async {
        if let tokens = KeychainStore.load() {
            _ = try? await perform(
                .delete, AppConfig.authBaseURL, "/logout",
                body: RefreshBody(refreshToken: tokens.refreshToken), authorized: true, isRetry: true
            )
        }
        KeychainStore.clear()
    }

    /// Borra la cuenta Aye en aye-auth (`DELETE /me`): deja de poder entrar a TODAS las apps Aye.
    /// Antes hay que borrar lo de Kitchen (`DELETE /me/` del backend de Kitchen, B13), porque
    /// después el token ya no sirve. Al terminar limpia los tokens del llavero.
    func deleteAyeAccount() async throws {
        _ = try await perform(.delete, AppConfig.authBaseURL, "/me", authorized: true)
        KeychainStore.clear()
    }

    // MARK: Internos

    private func perform(
        _ method: HTTPMethod,
        _ base: URL,
        _ path: String,
        query: [URLQueryItem] = [],
        body: (any Encodable & Sendable)? = nil,
        accept: String = "application/json",
        authorized: Bool,
        isRetry: Bool = false
    ) async throws -> Data {
        guard var components = URLComponents(string: base.absoluteString + path) else {
            throw APIError.invalidURL(path)
        }
        if !query.isEmpty {
            components.queryItems = query
        }
        guard let url = components.url else {
            throw APIError.invalidURL(path)
        }

        var request = URLRequest(url: url)
        request.httpMethod = method.rawValue
        request.setValue(accept, forHTTPHeaderField: "Accept")
        if let raw = body as? RawDataBody {
            request.httpBody = raw.data
            request.setValue(raw.contentType, forHTTPHeaderField: "Content-Type")
        } else if let raw = body as? RawJSONBody {
            request.httpBody = raw.data
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        } else if let body {
            request.httpBody = try JSONCoding.encode(body)
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        #if DEBUG
        // La cuenta de prueba no tiene tokens: se comporta como sin internet y no cierra la sesión.
        if authorized && DebugAccount.isActive {
            throw APIError.network(URLError(.notConnectedToInternet))
        }
        #endif
        if authorized {
            guard let tokens = KeychainStore.load() else {
                throw await expireSession()
            }
            request.setValue("Bearer \(tokens.accessToken)", forHTTPHeaderField: "Authorization")
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch let error as URLError {
            throw APIError.network(error)
        }
        guard let http = response as? HTTPURLResponse else {
            throw APIError.network(URLError(.badServerResponse))
        }

        switch http.statusCode {
        case 200..<300:
            return data
        case 401 where authorized && !isRetry:
            try await refreshTokens()
            return try await perform(method, base, path, query: query, body: body, accept: accept, authorized: true, isRetry: true)
        case 401 where authorized:
            throw await expireSession()
        default:
            throw APIError.from(status: http.statusCode, data: data)
        }
    }

    /// Varias peticiones pueden recibir 401 a la vez: todas esperan la misma renovación.
    private func refreshTokens() async throws {
        if let refreshTask {
            do {
                return try await refreshTask.value
            } catch {
                throw APIError.unauthorized
            }
        }
        let task = Task { try await self.performRefresh() }
        refreshTask = task
        defer { refreshTask = nil }
        do {
            try await task.value
        } catch {
            throw await expireSession()
        }
    }

    private func performRefresh() async throws {
        guard let tokens = KeychainStore.load() else {
            throw APIError.unauthorized
        }
        let body = RefreshBody(refreshToken: tokens.refreshToken)
        let data = try await perform(.post, AppConfig.authBaseURL, "/refresh", body: body, authorized: false)
        try store(JSONCoding.decode(TokenResponse.self, from: data))
    }

    private func store(_ response: TokenResponse) throws {
        KeychainStore.save(AuthTokens(accessToken: response.accessToken, refreshToken: response.refreshToken))
    }

    private func expireSession() async -> APIError {
        KeychainStore.clear()
        if let onSessionExpired {
            await onSessionExpired()
        }
        return .unauthorized
    }
}

private nonisolated struct RegisterBody: Encodable, Sendable {
    let name: String
    let email: String
    let password: String
    let appClient: String
    let attestKeyId: String?
    let attestAssertion: String?
    let attestChallenge: String?
}

private nonisolated struct LoginBody: Encodable, Sendable {
    let email: String
    let password: String
    let appClient: String
    let attestKeyId: String?
    let attestAssertion: String?
    let attestChallenge: String?
}

private nonisolated struct AttestChallengeBody: Encodable, Sendable {
    let purpose: String
}

private nonisolated struct AttestChallengeResponse: Decodable, Sendable {
    let challenge: String
}

private nonisolated struct AttestRegisterBody: Encodable, Sendable {
    let keyId: String
    let attestation: String
    let challenge: String
}

private nonisolated struct AppleBody: Encodable, Sendable {
    let identityToken: String
    let name: String?
    let email: String?
    let appClient: String
}

private nonisolated struct RefreshBody: Encodable, Sendable {
    let refreshToken: String
}

/// Respuesta de aye-auth; aquí solo importan los tokens (el perfil sale de `/me/`).
private nonisolated struct TokenResponse: Decodable, Sendable {
    let accessToken: String
    let refreshToken: String
}

/// Cuerpo que ya es JSON: `perform` lo manda tal cual.
nonisolated struct RawJSONBody: Encodable, Sendable {
    let data: Data

    func encode(to encoder: Encoder) throws {
        // Nunca se codifica: `perform` reconoce el tipo y usa `data` directo.
        var container = encoder.singleValueContainer()
        try container.encodeNil()
    }
}

/// Cuerpo de bytes crudos con Content-Type propio: `perform` lo manda tal cual.
nonisolated struct RawDataBody: Encodable, Sendable {
    let data: Data
    let contentType: String

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encodeNil()
    }
}
