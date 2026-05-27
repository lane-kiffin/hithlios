import Foundation

enum ReferralLinkParser {
    private static let pendingReferralCodeKey = "pendingReferralCode"

    static func savePendingReferralCode(_ code: String) {
        let normalized = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !normalized.isEmpty else { return }
        UserDefaults.standard.set(normalized, forKey: pendingReferralCodeKey)
        print("🔗 Saved pending referral code: \(normalized)")
    }

    static func consumePendingReferralCode() -> String? {
        guard let code = UserDefaults.standard.string(forKey: pendingReferralCodeKey),
              !code.isEmpty else {
            return nil
        }
        UserDefaults.standard.removeObject(forKey: pendingReferralCodeKey)
        return code
    }

    static func peekPendingReferralCode() -> String? {
        guard let code = UserDefaults.standard.string(forKey: pendingReferralCodeKey),
              !code.isEmpty else {
            return nil
        }
        return code
    }

    static func parseReferralCode(from url: URL) -> String? {
        let pathComponents = url.pathComponents.filter { $0 != "/" }
        guard pathComponents.count >= 2 else { return nil }

        if pathComponents[0].lowercased() == "r" {
            return pathComponents[1]
        }

        return nil
    }
}
