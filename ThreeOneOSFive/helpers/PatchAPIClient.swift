import Foundation

final class PatchAPIClient {
    struct PatchFile: Codable, Identifiable {
        let id: String
        let name: String
        let description: String?
        let version: String?
        let option: String
        let status: String
        let filename: String?
        let kind: String?
        let downloadURL: String?
        let imageURL: String?

        enum CodingKeys: String, CodingKey {
            case id
            case name
            case description
            case version
            case option
            case status
            case filename
            case kind
            case downloadURL = "downloadUrl"
            case imageURL = "imageUrl"
        }
    }

    struct CatalogResponse: Codable {
        let options: [String: [PatchFile]]
    }

    enum APIError: LocalizedError {
        case invalidURL
        case invalidResponse
        case httpError(Int)
        case decodingError

        var errorDescription: String? {
            switch self {
            case .invalidURL: return "URL da Patch API inválida."
            case .invalidResponse: return "Resposta inválida da Patch API."
            case .httpError(let statusCode): return "Patch API retornou HTTP \(statusCode)."
            case .decodingError: return "Não foi possível interpretar o catálogo da Patch API."
            }
        }
    }

    private let baseURL: String
    private let applicationToken: String

    init(baseURL: String, applicationToken: String) {
        self.baseURL = baseURL.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        self.applicationToken = applicationToken
    }

    func fetchCatalog(completion: @escaping (Result<CatalogResponse, Error>) -> Void) {
        guard let url = URL(string: "\(baseURL)/catalog") else {
            completion(.failure(APIError.invalidURL))
            return
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("Bearer \(applicationToken)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        URLSession.shared.dataTask(with: request) { data, response, error in
            if let error {
                completion(.failure(error))
                return
            }

            guard let httpResponse = response as? HTTPURLResponse else {
                completion(.failure(APIError.invalidResponse))
                return
            }

            guard (200...299).contains(httpResponse.statusCode) else {
                completion(.failure(APIError.httpError(httpResponse.statusCode)))
                return
            }

            guard let data else {
                completion(.failure(APIError.invalidResponse))
                return
            }

            do {
                let catalog = try JSONDecoder().decode(CatalogResponse.self, from: data)
                completion(.success(catalog))
            } catch {
                completion(.failure(APIError.decodingError))
            }
        }.resume()
    }

    func fetchImage(from rawURL: String, completion: @escaping (Data?) -> Void) {
        guard let url = URL(string: rawURL) else {
            completion(nil)
            return
        }
        var request = URLRequest(url: url)
        request.setValue("Bearer \(applicationToken)", forHTTPHeaderField: "Authorization")
        URLSession.shared.dataTask(with: request) { data, response, error in
            guard error == nil,
                  (response as? HTTPURLResponse).map({ (200...299).contains($0.statusCode) }) == true else {
                completion(nil)
                return
            }
            completion(data)
        }.resume()
    }
}
