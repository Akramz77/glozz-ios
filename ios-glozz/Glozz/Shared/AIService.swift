import UIKit

/// Calls Google Gemini (Generative Language API) with the project's own Google AI Studio key,
/// falling back to the Rork AI gateway when the key is absent.
/// Photos are sent to Google Gemini only after the user's explicit consent.
enum AIService {
    enum AIError: LocalizedError {
        case notConfigured, unauthorized, noCredits, rateLimited, network, badResponse

        var errorDescription: String? {
            switch self {
            case .notConfigured: "L'IA n'est pas encore configurée pour cette version."
            case .unauthorized: "Accès à l'IA refusé. Réessayez plus tard."
            case .noCredits: "Le service d'IA est momentanément indisponible (crédits épuisés)."
            case .rateLimited: "Trop de demandes. Réessayez dans une minute."
            case .network: "Connexion impossible. Vérifiez votre réseau."
            case .badResponse: "Réponse de l'IA illisible. Réessayez."
            }
        }
    }

    struct ScanResult: Codable, Equatable {
        var score: Int
        var summary: String
        var issues: [String]
        var serviceIDs: [String]
        var condition: String
    }

    private static let models = ["gemini-3-flash-preview", "gemini-2.5-flash"]

    // MARK: Public API

    static func analyzeCar(images: [UIImage], vehicle: String, services: [ServiceItem]) async throws -> ScanResult {
        let catalogue = services.map { "\($0.id) (\($0.name))" }.joined(separator: ", ")
        let prompt = """
        Tu es l'expert detailing de Glozz. Analyse ces photos d'un véhicule (\(vehicle)) prises sous plusieurs angles.
        Donne un Glow Score de 0 à 100 (100 = sortie de detailing, 70 = propre au quotidien, 40 = sale, 15 = très sale).
        Liste les défauts visibles (saleté, insectes, jantes, vitres, micro-rayures, phares jaunis, intérieur).
        Recommande 1 à 3 prestations parmi ces identifiants uniquement : \(catalogue).
        Estime l'état parmi : propre, normal, sale, tresSale.
        Si les photos ne montrent pas de voiture, mets score 0 et explique-le dans summary.
        Réponds uniquement en JSON, en français, sans texte autour :
        {"score": 0, "summary": "une phrase", "issues": ["..."], "serviceIDs": ["..."], "condition": "normal"}
        """
        let text = try await complete(prompt: prompt, images: images)
        guard let json = extractJSON(text), let data = json.data(using: .utf8),
              var result = try? JSONDecoder().decode(ScanResult.self, from: data) else { throw AIError.badResponse }
        let valid = Set(services.map(\.id))
        result.serviceIDs = result.serviceIDs.filter { valid.contains($0) }
        result.score = max(0, min(100, result.score))
        return result
    }

    static func caption(services: String, before: UIImage?, after: UIImage?) async throws -> String {
        let prompt = """
        Écris une légende courte (max 140 caractères), enthousiaste mais pas exagérée, en français, pour un avant/après
        de detailing automobile (\(services)) publié par un pro sur Glozz. Pas de hashtag, pas d'emoji, pas de nom de client, pas de plaque.
        Réponds uniquement par la légende.
        """
        let text = try await complete(prompt: prompt, images: [before, after].compactMap { $0 })
        return text.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: "\"«»")))
    }

    // MARK: Transport

    private static func complete(prompt: String, images: [UIImage]) async throws -> String {
        if !Config.EXPO_PUBLIC_GOOGLE_AI_API_KEY.isEmpty {
            return try await completeGemini(prompt: prompt, images: images)
        }
        return try await completeGateway(prompt: prompt, images: images)
    }

    /// Google Generative Language API (Google AI Studio key).
    private static func completeGemini(prompt: String, images: [UIImage]) async throws -> String {
        var parts: [[String: Any]] = [["text": prompt]]
        for img in images.prefix(8) {
            if let uri = dataURI(img), uri.hasPrefix("data:image/jpeg;base64,") {
                parts.append(["inline_data": ["mime_type": "image/jpeg",
                                               "data": String(uri.dropFirst("data:image/jpeg;base64,".count))]])
            }
        }

        var lastError: Error = AIError.badResponse
        for model in models {
            var req = URLRequest(url: URL(string: "https://generativelanguage.googleapis.com/v1beta/models/\(model):generateContent")!, timeoutInterval: 60)
            req.httpMethod = "POST"
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.setValue(Config.EXPO_PUBLIC_GOOGLE_AI_API_KEY, forHTTPHeaderField: "x-goog-api-key")
            req.httpBody = try JSONSerialization.data(withJSONObject: [
                "contents": [["parts": parts]],
                "generationConfig": ["temperature": 0.3],
            ])
            do {
                let (data, response) = try await URLSession.shared.data(for: req)
                let code = (response as? HTTPURLResponse)?.statusCode ?? 0
                switch code {
                case 200..<300:
                    if let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                       let candidates = obj["candidates"] as? [[String: Any]],
                       let content = candidates.first?["content"] as? [String: Any],
                       let cparts = content["parts"] as? [[String: Any]] {
                        let text = cparts.compactMap({ $0["text"] as? String }).joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
                        if !text.isEmpty { return text }
                    }
                    lastError = AIError.badResponse
                case 401, 403: throw AIError.unauthorized
                case 429: throw AIError.rateLimited
                default: lastError = AIError.badResponse // try fallback model
                }
            } catch let e as AIError {
                throw e
            } catch {
                lastError = AIError.network
            }
        }
        throw lastError
    }

    /// Rork AI gateway fallback (OpenAI-compatible chat completions).
    private static func completeGateway(prompt: String, images: [UIImage]) async throws -> String {
        let base = Config.EXPO_PUBLIC_TOOLKIT_URL
        let key = Config.EXPO_PUBLIC_RORK_TOOLKIT_SECRET_KEY
        guard !base.isEmpty, !key.isEmpty,
              let url = URL(string: base.trimmingCharacters(in: CharacterSet(charactersIn: "/")) + "/v2/vercel/v1/chat/completions")
        else { throw AIError.notConfigured }

        var content: [[String: Any]] = [["type": "text", "text": prompt]]
        for img in images.prefix(8) {
            if let uri = dataURI(img) {
                content.append(["type": "image_url", "image_url": ["url": uri]])
            }
        }

        var lastError: Error = AIError.badResponse
        for model in models.map({ "google/\($0)" }) {
            let body: [String: Any] = ["model": model, "messages": [["role": "user", "content": content]], "temperature": 0.3]
            var req = URLRequest(url: url, timeoutInterval: 60)
            req.httpMethod = "POST"
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
            req.httpBody = try JSONSerialization.data(withJSONObject: body)
            do {
                let (data, response) = try await URLSession.shared.data(for: req)
                let code = (response as? HTTPURLResponse)?.statusCode ?? 0
                switch code {
                case 200..<300:
                    if let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                       let choices = obj["choices"] as? [[String: Any]],
                       let message = choices.first?["message"] as? [String: Any],
                       let text = message["content"] as? String, !text.isEmpty {
                        return text
                    }
                    lastError = AIError.badResponse
                case 401, 403: throw AIError.unauthorized
                case 402: throw AIError.noCredits
                case 429: throw AIError.rateLimited
                default: lastError = AIError.badResponse // try fallback model
                }
            } catch let e as AIError {
                throw e
            } catch {
                lastError = AIError.network
            }
        }
        throw lastError
    }

    /// JPEG data URI under ~700 KB.
    static func dataURI(_ image: UIImage) -> String? {
        let resized = image.resized(maxSide: 1024)
        var quality: CGFloat = 0.75
        var data = resized.jpegData(compressionQuality: quality)
        while let d = data, d.count > 700_000, quality > 0.2 {
            quality -= 0.15
            data = resized.jpegData(compressionQuality: quality)
        }
        guard let d = data else { return nil }
        return "data:image/jpeg;base64," + d.base64EncodedString()
    }

    private static func extractJSON(_ text: String) -> String? {
        guard let start = text.firstIndex(of: "{"), let end = text.lastIndex(of: "}"), start < end else { return nil }
        return String(text[start...end])
    }
}

extension UIImage {
    func resized(maxSide: CGFloat) -> UIImage {
        let longest = max(size.width, size.height)
        let scale = longest > maxSide ? maxSide / longest : 1
        let target = CGSize(width: (size.width * scale).rounded(), height: (size.height * scale).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: target, format: format).image { _ in
            draw(in: CGRect(origin: .zero, size: target))
        }
    }
}
