import Foundation

extension Bundle {
    /// Decode a bundled JSON resource or trap with a clear message.
    func decode<T: Decodable>(_ type: T.Type, from file: String) -> T {
        guard let url = url(forResource: file, withExtension: nil) else {
            fatalError("Missing bundled resource: \(file)")
        }
        guard let data = try? Data(contentsOf: url) else {
            fatalError("Could not read resource: \(file)")
        }
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            fatalError("Failed to decode \(file): \(error)")
        }
    }
}
