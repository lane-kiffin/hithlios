import Foundation
import Combine

// MARK: - Geo Restriction Manager
/// Detects user's country via IP geolocation and enforces demo mode
/// for users in restricted regions (e.g. US).
/// Uses free HTTPS geolocation APIs -- no backend changes needed.
@MainActor
class GeoRestrictionManager: ObservableObject {
    static let shared = GeoRestrictionManager()
    
    /// Set to false to disable geo blocking (all regions unrestricted)
    static var geoBlockEnabled: Bool = false
    
    // MARK: - Published State
    
    /// Whether the user is in a restricted region
    @Published var isRestricted: Bool = false
    
    /// The detected ISO country code (e.g. "US", "GB")
    @Published var detectedCountryCode: String? = nil
    
    /// The detected country name (e.g. "United States")
    @Published var detectedCountryName: String? = nil
    
    /// Whether the geo check has completed (success or failure)
    @Published var hasChecked: Bool = false
    
    /// Whether the restriction alert has been shown this session
    @Published var hasShownAlert: Bool = false
    
    // MARK: - Configuration
    
    /// ISO country codes that are restricted to demo mode
    static let restrictedRegions: Set<String> = ["US"]
    
    /// Primary geo API (HTTPS, free tier 1000 req/day)
    private static let primaryAPIURL = "https://ipapi.co/json/"
    
    /// Fallback geo API (HTTPS, free tier)
    private static let fallbackAPIURL = "https://ipinfo.io/json"
    
    /// Request timeout in seconds
    private static let requestTimeout: TimeInterval = 5.0
    
    // MARK: - UserDefaults Keys
    
    private static let cachedCountryCodeKey = "geo_cached_country_code"
    private static let cachedCountryNameKey = "geo_cached_country_name"
    private static let cachedIsRestrictedKey = "geo_cached_is_restricted"
    private static let hasCachedResultKey = "geo_has_cached_result"
    
    // MARK: - Init
    
    private init() {
        clearCachedRestriction()
    }
    
    /// Clear any persisted geo restriction state (geo block is currently disabled).
    func clearCachedRestriction() {
        isRestricted = false
        hasChecked = true
        UserDefaults.standard.removeObject(forKey: Self.cachedCountryCodeKey)
        UserDefaults.standard.removeObject(forKey: Self.cachedCountryNameKey)
        UserDefaults.standard.removeObject(forKey: Self.cachedIsRestrictedKey)
        UserDefaults.standard.removeObject(forKey: Self.hasCachedResultKey)
    }
    
    // MARK: - Public API
    
    /// Check the user's region via IP geolocation.
    /// Loads cached result first, then refreshes from API.
    func checkRegion() async {
        guard Self.geoBlockEnabled else {
            isRestricted = false
            hasChecked = true
            print("🌍 Geo block disabled — all regions unrestricted")
            return
        }
        
        // Try primary API
        if let result = await fetchFromPrimaryAPI() {
            applyResult(countryCode: result.countryCode, countryName: result.countryName)
            return
        }
        
        // Try fallback API
        if let result = await fetchFromFallbackAPI() {
            applyResult(countryCode: result.countryCode, countryName: result.countryName)
            return
        }
        
        // Both APIs failed -- use cached result or fail open (not restricted)
        if !UserDefaults.standard.bool(forKey: Self.hasCachedResultKey) {
            // No cache, fail open
            isRestricted = false
            print("🌍 Geo check: Both APIs failed, no cache -- failing open (not restricted)")
        } else {
            print("🌍 Geo check: Both APIs failed -- using cached result (restricted=\(isRestricted))")
        }
        
        hasChecked = true
    }
    
    // MARK: - Private: API Calls
    
    private struct GeoResult {
        let countryCode: String
        let countryName: String
    }
    
    /// Fetch from ipapi.co (primary)
    /// Response: { "country_code": "US", "country_name": "United States", ... }
    private func fetchFromPrimaryAPI() async -> GeoResult? {
        guard let url = URL(string: Self.primaryAPIURL) else { return nil }
        
        var request = URLRequest(url: url)
        request.timeoutInterval = Self.requestTimeout
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            
            guard let httpResponse = response as? HTTPURLResponse,
                  httpResponse.statusCode == 200 else {
                print("🌍 Primary geo API returned non-200 status")
                return nil
            }
            
            guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let countryCode = json["country_code"] as? String else {
                print("🌍 Primary geo API: failed to parse response")
                return nil
            }
            
            let countryName = json["country_name"] as? String ?? countryCode
            print("🌍 Primary geo API: country=\(countryCode) (\(countryName))")
            return GeoResult(countryCode: countryCode, countryName: countryName)
            
        } catch {
            print("🌍 Primary geo API error: \(error.localizedDescription)")
            return nil
        }
    }
    
    /// Fetch from ipinfo.io (fallback)
    /// Response: { "country": "US", ... }
    private func fetchFromFallbackAPI() async -> GeoResult? {
        guard let url = URL(string: Self.fallbackAPIURL) else { return nil }
        
        var request = URLRequest(url: url)
        request.timeoutInterval = Self.requestTimeout
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            
            guard let httpResponse = response as? HTTPURLResponse,
                  httpResponse.statusCode == 200 else {
                print("🌍 Fallback geo API returned non-200 status")
                return nil
            }
            
            guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let countryCode = json["country"] as? String else {
                print("🌍 Fallback geo API: failed to parse response")
                return nil
            }
            
            // ipinfo.io doesn't return country name, just code
            let countryName = json["country_name"] as? String ?? countryCode
            print("🌍 Fallback geo API: country=\(countryCode)")
            return GeoResult(countryCode: countryCode, countryName: countryName)
            
        } catch {
            print("🌍 Fallback geo API error: \(error.localizedDescription)")
            return nil
        }
    }
    
    // MARK: - Private: Result Handling
    
    private func applyResult(countryCode: String, countryName: String) {
        let code = countryCode.uppercased()
        let restricted = Self.restrictedRegions.contains(code)
        
        self.detectedCountryCode = code
        self.detectedCountryName = countryName
        self.isRestricted = restricted
        self.hasChecked = true
        
        // Cache for offline / instant access
        UserDefaults.standard.set(code, forKey: Self.cachedCountryCodeKey)
        UserDefaults.standard.set(countryName, forKey: Self.cachedCountryNameKey)
        UserDefaults.standard.set(restricted, forKey: Self.cachedIsRestrictedKey)
        UserDefaults.standard.set(true, forKey: Self.hasCachedResultKey)
        
        print("🌍 Geo result: \(countryName) (\(code)) — restricted=\(restricted)")
    }
    
    private func loadCachedResult() {
        guard Self.geoBlockEnabled else {
            isRestricted = false
            return
        }
        guard UserDefaults.standard.bool(forKey: Self.hasCachedResultKey) else { return }
        
        detectedCountryCode = UserDefaults.standard.string(forKey: Self.cachedCountryCodeKey)
        detectedCountryName = UserDefaults.standard.string(forKey: Self.cachedCountryNameKey)
        isRestricted = UserDefaults.standard.bool(forKey: Self.cachedIsRestrictedKey)
        
        print("🌍 Loaded cached geo: \(detectedCountryCode ?? "?") — restricted=\(isRestricted)")
    }
}
