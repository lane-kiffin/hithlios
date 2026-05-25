import Foundation

// MARK: - Hyperliquid Configuration

struct HyperliquidConfig {
    static let mainnetApiUrl = "https://api.hyperliquid.xyz"
    static let mainnetWsUrl = "wss://api.hyperliquid.xyz/ws"
    static let testnetApiUrl = "https://api.hyperliquid-testnet.xyz"
    static let testnetWsUrl = "wss://api.hyperliquid-testnet.xyz/ws"
    
    // EIP-712 domain for L1 actions
    static let eip712DomainName = "Exchange"
    static let eip712DomainVersion = "1"
    static let eip712ChainId = 1337
    static let eip712VerifyingContract = "0x0000000000000000000000000000000000000000"
    
    /// Mainnet only — L1 signing uses source `"a"`, API `api.hyperliquid.xyz`.
    static let isTestnet = false
    
    static var apiUrl: String {
        isTestnet ? testnetApiUrl : mainnetApiUrl
    }
    
    static var wsUrl: String {
        isTestnet ? testnetWsUrl : mainnetWsUrl
    }
}

// MARK: - EIP-712 Types

/// EIP-712 Domain Separator
struct EIP712Domain: Codable {
    let name: String
    let version: String
    let chainId: Int
    let verifyingContract: String
    
    static var hyperliquid: EIP712Domain {
        EIP712Domain(
            name: HyperliquidConfig.eip712DomainName,
            version: HyperliquidConfig.eip712DomainVersion,
            chainId: HyperliquidConfig.eip712ChainId,
            verifyingContract: HyperliquidConfig.eip712VerifyingContract
        )
    }
}

/// EIP-712 Type Definition
struct EIP712TypeDefinition: Codable {
    let name: String
    let type: String
}

/// Complete EIP-712 Typed Data structure
struct EIP712TypedData: Codable {
    let types: [String: [EIP712TypeDefinition]]
    let primaryType: String
    let domain: EIP712Domain
    let message: [String: AnyCodable]
    
    func toJsonString() throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(self)
        return String(data: data, encoding: .utf8) ?? "{}"
    }
}

/// Wrapper for encoding arbitrary JSON values
struct AnyCodable: Codable {
    let value: Any
    
    init(_ value: Any) {
        self.value = value
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let intVal = try? container.decode(Int.self) {
            value = intVal
        } else if let doubleVal = try? container.decode(Double.self) {
            value = doubleVal
        } else if let boolVal = try? container.decode(Bool.self) {
            value = boolVal
        } else if let stringVal = try? container.decode(String.self) {
            value = stringVal
        } else if let arrayVal = try? container.decode([AnyCodable].self) {
            value = arrayVal.map { $0.value }
        } else if let dictVal = try? container.decode([String: AnyCodable].self) {
            value = dictVal.mapValues { $0.value }
        } else {
            value = NSNull()
        }
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch value {
        case let intVal as Int:
            try container.encode(intVal)
        case let doubleVal as Double:
            try container.encode(doubleVal)
        case let boolVal as Bool:
            try container.encode(boolVal)
        case let stringVal as String:
            try container.encode(stringVal)
        case let arrayVal as [Any]:
            try container.encode(arrayVal.map { AnyCodable($0) })
        case let dictVal as [String: Any]:
            try container.encode(dictVal.mapValues { AnyCodable($0) })
        default:
            try container.encodeNil()
        }
    }
}

// MARK: - Hyperliquid Signature

/// Parsed ECDSA signature for Hyperliquid API
struct HyperliquidSignature: Codable {
    let r: String  // 0x-prefixed hex, 32 bytes
    let s: String  // 0x-prefixed hex, 32 bytes
    let v: Int     // 27 or 28
    
    /// Parse a 65-byte hex signature (r + s + v) into components
    static func fromHex(_ hexSignature: String) throws -> HyperliquidSignature {
        var sig = hexSignature
        if sig.hasPrefix("0x") {
            sig = String(sig.dropFirst(2))
        }
        
        guard sig.count == 130 else {
            throw HyperliquidError.invalidSignature("Expected 65 bytes (130 hex chars), got \(sig.count / 2) bytes")
        }
        
        let rHex = String(sig.prefix(64))
        let sHex = String(sig.dropFirst(64).prefix(64))
        let vHex = String(sig.suffix(2))
        
        guard let vInt = Int(vHex, radix: 16) else {
            throw HyperliquidError.invalidSignature("Invalid v value")
        }
        
        // Normalize v to 27/28 if needed (some wallets return 0/1)
        let normalizedV = vInt < 27 ? vInt + 27 : vInt
        
        return HyperliquidSignature(
            r: "0x" + rHex,
            s: "0x" + sHex,
            v: normalizedV
        )
    }
}

// MARK: - Hyperliquid Order Types

/// Order time-in-force
enum HLOrderTIF: String, Codable {
    case gtc = "Gtc"  // Good til cancelled
    case ioc = "Ioc"  // Immediate or cancel — may partially fill
    case alo = "Alo"  // Add liquidity only (post-only)
    /// Hyperliquid UI market orders — aggressive limit, IoC semantics, tagged as market
    case frontendMarket = "FrontendMarket"
}

/// Order type specification
struct HLOrderType: Codable {
    let limit: HLLimitOrder?
    let trigger: HLTriggerOrder?
    
    static func limit(tif: HLOrderTIF) -> HLOrderType {
        HLOrderType(limit: HLLimitOrder(tif: tif), trigger: nil)
    }
    
    static func trigger(isMarket: Bool, triggerPx: String, tpsl: String) -> HLOrderType {
        HLOrderType(limit: nil, trigger: HLTriggerOrder(isMarket: isMarket, triggerPx: triggerPx, tpsl: tpsl))
    }
}

struct HLLimitOrder: Codable {
    let tif: HLOrderTIF
}

struct HLTriggerOrder: Codable {
    let isMarket: Bool
    let triggerPx: String
    let tpsl: String  // "tp" or "sl"
}

/// Wire format for a single order
struct HLOrderWire: Codable {
    let a: Int       // Asset index
    let b: Bool      // isBuy (true = long/buy, false = short/sell)
    let p: String    // Price as string
    let s: String    // Size as string
    let r: Bool      // Reduce only
    let t: HLOrderType
    let c: String?   // Client order ID (optional)
}

/// Order action for exchange API (legacy Codable mirror — signing uses HLOrderActionPayload)
struct HLOrderAction: Codable {
    let type: String = "order"
    let orders: [HLOrderWire]
    let grouping: String  // "na", "normalTpsl", "positionTpsl"
}

struct HLCancelWire: Codable {
    let a: Int   // Asset index
    let o: Int   // Order ID
}

// MARK: - Hyperliquid API Request/Response Types

/// Exchange API request body
struct HLExchangeRequest: Codable {
    let action: AnyCodable
    let nonce: Int
    let signature: HyperliquidSignature
    let vaultAddress: String?
}

/// Info API request body
struct HLInfoRequest: Codable {
    let type: String
    let user: String?
}

// MARK: - Asset Metadata

struct HLAssetMeta: Codable {
    let name: String
    let szDecimals: Int
    let maxLeverage: Int
    let onlyIsolated: Bool?
    let isDelisted: Bool?
    
    enum CodingKeys: String, CodingKey {
        case name
        case szDecimals
        case maxLeverage
        case onlyIsolated
        case isDelisted
    }
    
    var isActive: Bool { isDelisted != true }
}

struct HLAssetContext: Codable {
    let funding: String
    let openInterest: String
    let prevDayPx: String
    let dayNtlVlm: String
    let premium: String?
    let oraclePx: String?
    let markPx: String
    let midPx: String?
    let impactPxs: [String]?
}

struct HLCandle: Codable, Identifiable {
    let t: Int64
    let T: Int64
    let s: String
    let i: String
    let o: String
    let c: String
    let h: String
    let l: String
    let v: String
    let n: Int
    
    var id: Int64 { t }
    
    var closePrice: Double { Double(c) ?? 0 }
    var openPrice: Double { Double(o) ?? 0 }
}

/// Combined meta and context response
struct HLMetaAndAssetCtxs: Codable {
    let universe: [HLAssetMeta]
    let assetCtxs: [HLAssetContext]
    
    init(from decoder: Decoder) throws {
        var container = try decoder.unkeyedContainer()
        let meta = try container.decode(HLMetaResponse.self)
        let ctxs = try container.decode([HLAssetContext].self)
        self.universe = meta.universe
        self.assetCtxs = ctxs
    }
}

struct HLMetaResponse: Codable {
    let universe: [HLAssetMeta]
}

// MARK: - Asset Symbol Mapping

/// Maps UI asset tickers to Hyperliquid coin names (e.g. PEPE → kPEPE).
enum HyperliquidAssets {
    private static let hlOverrides: [String: String] = [
        "PEPE": "kPEPE",
        "SHIB": "kSHIB",
        "BONK": "kBONK",
        "LUNC": "kLUNC",
        "FLOKI": "kFLOKI",
        "DOGS": "kDOGS",
        "NEIRO": "kNEIRO"
    ]
    
    static func hyperliquidSymbol(for asset: String) -> String {
        if asset.hasPrefix("k") { return asset }
        return hlOverrides[asset.uppercased()] ?? asset
    }
    
    static func displaySymbol(for hyperliquidCoin: String) -> String {
        if hyperliquidCoin.hasPrefix("k"), hyperliquidCoin.count > 1 {
            return String(hyperliquidCoin.dropFirst())
        }
        return hyperliquidCoin
    }
    
    static func dayChangePercent(markPx: Double, prevDayPx: Double) -> Double? {
        guard prevDayPx > 0 else { return nil }
        return ((markPx - prevDayPx) / prevDayPx) * 100
    }
}

// MARK: - User State / Positions

struct HLUserState: Codable {
    let assetPositions: [HLAssetPosition]
    let crossMarginSummary: HLMarginSummary?
    let marginSummary: HLMarginSummary
    let withdrawable: String
}

struct HLAssetPosition: Codable {
    let position: HLPosition
    let type: String
}

struct HLPosition: Codable {
    let coin: String
    let entryPx: String?
    let leverage: HLLeverageInfo
    let liquidationPx: String?
    let marginUsed: String
    let maxLeverage: Int?
    let positionValue: String
    let returnOnEquity: String
    let szi: String  // Signed size (negative = short)
    let unrealizedPnl: String
}

struct HLLeverageInfo: Codable {
    let type: String  // "cross" or "isolated"
    let value: Int
    let rawUsd: String?
}

struct HLMarginSummary: Codable {
    let accountValue: String
    let totalMarginUsed: String
    let totalNtlPos: String
    let totalRawUsd: String
}

// MARK: - L1 Action Payloads (field order matches Python SDK for msgpack hash)

protocol HLActionMsgPackRepresentable {
    var msgpackValue: HyperliquidMsgPack.Value { get }
}

protocol HLActionJSONRepresentable {
    var hyperliquidJSON: String { get }
}

private func hyperliquidJSONString(_ value: String) -> String {
    let data = (try? JSONEncoder().encode(value)) ?? Data("\"\(value)\"".utf8)
    return String(data: data, encoding: .utf8) ?? "\"\(value)\""
}

struct HLUpdateLeverageAction: Encodable, HLActionMsgPackRepresentable {
    let type: String
    let asset: Int
    let isCross: Bool
    let leverage: Int
    
    private enum CodingKeys: String, CodingKey {
        case type
        case asset
        case isCross
        case leverage
    }
    
    init(asset: Int, isCross: Bool, leverage: Int) {
        self.type = "updateLeverage"
        self.asset = asset
        self.isCross = isCross
        self.leverage = leverage
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(type, forKey: .type)
        try container.encode(asset, forKey: .asset)
        try container.encode(isCross, forKey: .isCross)
        try container.encode(leverage, forKey: .leverage)
    }
    
    var msgpackValue: HyperliquidMsgPack.Value {
        .map([
            ("type", .string(type)),
            ("asset", .int(asset)),
            ("isCross", .bool(isCross)),
            ("leverage", .int(leverage)),
        ])
    }
}

extension HLUpdateLeverageAction: HLActionJSONRepresentable {
    var hyperliquidJSON: String {
        #"{"type":"\#(type)","asset":\#(asset),"isCross":\#(isCross),"leverage":\#(leverage)}"#
    }
}

struct HLCancelEntry: Encodable {
    let a: Int
    let o: Int
    
    private enum CodingKeys: String, CodingKey {
        case a
        case o
    }
    
    init(asset: Int, orderId: Int) {
        self.a = asset
        self.o = orderId
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(a, forKey: .a)
        try container.encode(o, forKey: .o)
    }
}

extension HLCancelEntry: HLActionJSONRepresentable {
    var hyperliquidJSON: String {
        #"{"a":\#(a),"o":\#(o)}"#
    }
}

struct HLCancelActionPayload: Encodable, HLActionMsgPackRepresentable {
    let type: String
    let cancels: [HLCancelEntry]
    
    private enum CodingKeys: String, CodingKey {
        case type
        case cancels
    }
    
    init(cancels: [HLCancelEntry]) {
        self.type = "cancel"
        self.cancels = cancels
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(type, forKey: .type)
        try container.encode(cancels, forKey: .cancels)
    }
    
    var msgpackValue: HyperliquidMsgPack.Value {
        .map([
            ("type", .string(type)),
            ("cancels", .array(cancels.map { entry in
                .map([
                    ("a", .int(entry.a)),
                    ("o", .int(entry.o)),
                ])
            })),
        ])
    }
}

extension HLCancelActionPayload: HLActionJSONRepresentable {
    var hyperliquidJSON: String {
        let cancelJSON = cancels.map(\.hyperliquidJSON).joined(separator: ",")
        return #"{"type":"\#(type)","cancels":[\#(cancelJSON)]}"#
    }
}

struct HLLimitTifPayload: Encodable {
    let tif: String
    
    private enum CodingKeys: String, CodingKey {
        case tif
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(tif, forKey: .tif)
    }
}

struct HLOrderWireTypePayload: Encodable {
    let limit: HLLimitTifPayload
    
    private enum CodingKeys: String, CodingKey {
        case limit
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(limit, forKey: .limit)
    }
}

struct HLOrderWirePayload: Encodable {
    let a: Int
    let b: Bool
    let p: String
    let s: String
    let r: Bool
    let t: HLOrderWireTypePayload
    
    private enum CodingKeys: String, CodingKey {
        case a
        case b
        case p
        case s
        case r
        case t
    }
    
    init(asset: Int, isBuy: Bool, price: String, size: String, reduceOnly: Bool, tif: HLOrderTIF) {
        self.a = asset
        self.b = isBuy
        self.p = price
        self.s = size
        self.r = reduceOnly
        self.t = HLOrderWireTypePayload(limit: HLLimitTifPayload(tif: tif.rawValue))
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(a, forKey: .a)
        try container.encode(b, forKey: .b)
        try container.encode(p, forKey: .p)
        try container.encode(s, forKey: .s)
        try container.encode(r, forKey: .r)
        try container.encode(t, forKey: .t)
    }
    
    var msgpackValue: HyperliquidMsgPack.Value {
        HyperliquidMsgPack.encodeOrderWire(
            asset: a,
            isBuy: b,
            price: p,
            size: s,
            reduceOnly: r,
            tif: HLOrderTIF(rawValue: t.limit.tif) ?? .frontendMarket
        )
    }
}

extension HLOrderWirePayload: HLActionJSONRepresentable {
    var hyperliquidJSON: String {
        let price = hyperliquidJSONString(p)
        let size = hyperliquidJSONString(s)
        let tif = hyperliquidJSONString(t.limit.tif)
        return #"{"a":\#(a),"b":\#(b),"p":\#(price),"s":\#(size),"r":\#(r),"t":{"limit":{"tif":\#(tif)}}}"#
    }
}

struct HLOrderActionPayload: Encodable, HLActionMsgPackRepresentable {
    let type: String
    let orders: [HLOrderWirePayload]
    let grouping: String
    
    private enum CodingKeys: String, CodingKey {
        case type
        case orders
        case grouping
    }
    
    init(orders: [HLOrderWirePayload], grouping: String) {
        self.type = "order"
        self.orders = orders
        self.grouping = grouping
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(type, forKey: .type)
        try container.encode(orders, forKey: .orders)
        try container.encode(grouping, forKey: .grouping)
    }
    
    var msgpackValue: HyperliquidMsgPack.Value {
        .map([
            ("type", .string(type)),
            ("orders", .array(orders.map(\.msgpackValue))),
            ("grouping", .string(grouping)),
        ])
    }
}

extension HLOrderActionPayload: HLActionJSONRepresentable {
    var hyperliquidJSON: String {
        let orderJSON = orders.map(\.hyperliquidJSON).joined(separator: ",")
        return #"{"type":"\#(type)","orders":[\#(orderJSON)],"grouping":\#(hyperliquidJSONString(grouping))}"#
    }
}

struct HLActionResponse: Codable {
    let status: String
    let response: HLActionResponseBody?
}

struct HLActionResponseBody: Codable {
    let type: String
}

struct HLSignaturePayload: Encodable {
    let r: String
    let s: String
    let v: Int
    
    private enum CodingKeys: String, CodingKey {
        case r
        case s
        case v
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(r, forKey: .r)
        try container.encode(s, forKey: .s)
        try container.encode(v, forKey: .v)
    }
    
    var hyperliquidJSON: String {
        #"{"r":"\#(r)","s":"\#(s)","v":\#(v)}"#
    }
}

/// Exchange POST body — field order preserved for JSON encoding
struct HLExchangeRequestEnvelope<T: Encodable>: Encodable {
    let action: T
    let nonce: Int
    let signature: HLSignaturePayload
    let vaultAddress: String?
    let expiresAfter: Int?
    
    private enum CodingKeys: String, CodingKey {
        case action
        case nonce
        case signature
        case vaultAddress
        case expiresAfter
    }
    
    init(action: T, nonce: Int, signature: HyperliquidSignature) {
        self.action = action
        self.nonce = nonce
        self.signature = HLSignaturePayload(r: signature.r, s: signature.s, v: signature.v)
        self.vaultAddress = nil
        self.expiresAfter = nil
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(action, forKey: .action)
        try container.encode(nonce, forKey: .nonce)
        try container.encode(signature, forKey: .signature)
        try container.encodeNil(forKey: .vaultAddress)
        try container.encodeNil(forKey: .expiresAfter)
    }
}

extension HLExchangeRequestEnvelope where T: HLActionJSONRepresentable {
    var hyperliquidJSON: String {
        #"{"action":\#(action.hyperliquidJSON),"nonce":\#(nonce),"signature":\#(signature.hyperliquidJSON),"vaultAddress":null,"expiresAfter":null}"#
    }
}

// MARK: - Order Response

struct HLOrderResponse: Codable {
    let status: String
    let response: HLOrderResponseData?
}

struct HLOrderResponseData: Codable {
    let type: String
    let data: HLOrderStatusData?
}

struct HLOrderStatusData: Codable {
    let statuses: [HLOrderStatus]
}

enum HLOrderStatus: Codable {
    case filled(HLFilledStatus)
    case resting(HLRestingStatus)
    case error(String)
    
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        
        if let errorString = try? container.decode(String.self) {
            self = .error(errorString)
            return
        }
        
        let dict = try container.decode([String: AnyCodable].self)
        if dict["filled"] != nil {
            let filled = try HLFilledStatus(from: decoder)
            self = .filled(filled)
        } else if dict["resting"] != nil {
            let resting = try HLRestingStatus(from: decoder)
            self = .resting(resting)
        } else if let error = dict["error"]?.value as? String {
            self = .error(error)
        } else {
            self = .error("Unknown status")
        }
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .filled(let status):
            try container.encode(status)
        case .resting(let status):
            try container.encode(status)
        case .error(let message):
            try container.encode(message)
        }
    }
}

struct HLFilledStatus: Codable {
    let filled: HLFilledInfo
}

struct HLFilledInfo: Codable {
    let totalSz: String
    let avgPx: String
    let oid: Int
}

struct HLRestingStatus: Codable {
    let resting: HLRestingInfo
}

struct HLRestingInfo: Codable {
    let oid: Int
}

// MARK: - Errors

enum HyperliquidError: LocalizedError {
    case invalidSignature(String)
    case apiError(String)
    case networkError(String)
    case invalidResponse(String)
    case insufficientBalance
    case orderRejected(String)
    
    var errorDescription: String? {
        switch self {
        case .invalidSignature(let msg):
            return "Invalid signature: \(msg)"
        case .apiError(let msg):
            return "Hyperliquid API error: \(msg)"
        case .networkError(let msg):
            return "Network error: \(msg)"
        case .invalidResponse(let msg):
            return "Invalid response: \(msg)"
        case .insufficientBalance:
            return "Insufficient balance"
        case .orderRejected(let msg):
            return "Order rejected: \(msg)"
        }
    }
}

// MARK: - Convenience Extensions

extension HLPosition {
    /// Parse signed size to determine direction and magnitude
    var parsedSize: (size: Double, isLong: Bool) {
        let sizeValue = Double(szi) ?? 0
        return (abs(sizeValue), sizeValue >= 0)
    }
    
    var unrealizedPnlValue: Double {
        Double(unrealizedPnl) ?? 0
    }
    
    var entryPriceValue: Double? {
        guard let px = entryPx else { return nil }
        return Double(px)
    }
}

extension HLAssetMeta {
    /// Format size according to asset's decimal precision
    func formatSize(_ size: Double) -> String {
        String(format: "%.\(szDecimals)f", size)
    }
    
    /// Strip trailing zeros from formatted size
    func formatSizeTrimmed(_ size: Double) -> String {
        let formatted = formatSize(size)
        var trimmed = formatted
        while trimmed.contains(".") && (trimmed.hasSuffix("0") || trimmed.hasSuffix(".")) {
            if trimmed.hasSuffix(".") {
                trimmed.removeLast()
                break
            }
            trimmed.removeLast()
        }
        return trimmed
    }
}

// MARK: - Keccak-256 (Hyperliquid L1 action hashing)

@_silgen_name("keccak_256")
private func keccak_256_c(
    _ out: UnsafeMutablePointer<UInt8>,
    _ outlen: Int,
    _ input: UnsafePointer<UInt8>,
    _ inlen: Int
) -> Int32

enum Keccak256 {
    static func hash(_ data: Data) -> Data {
        var output = [UInt8](repeating: 0, count: 32)
        data.withUnsafeBytes { input in
            guard let base = input.baseAddress?.assumingMemoryBound(to: UInt8.self) else { return }
            let rc = keccak_256_c(&output, 32, base, data.count)
            precondition(rc == 0, "keccak_256 failed")
        }
        return Data(output)
    }
}

// MARK: - MessagePack encoder for Hyperliquid L1 actions
//
// Field order in maps MUST match the Python SDK insertion order — see hyperliquid/utils/signing.py.
// Nonce is appended as 8-byte BIG-ENDIAN uint64.

enum HyperliquidMsgPack {
    enum Value {
        case string(String)
        case int(Int)
        case bool(Bool)
        case array([Value])
        case map([(String, Value)])  // insertion order preserved
    }
    
    static func encode(_ value: Value) -> Data {
        var data = Data()
        write(value, into: &data)
        return data
    }
    
    static func encodeUpdateLeverage(asset: Int, isCross: Bool, leverage: Int) -> Data {
        encode(.map([
            ("type", .string("updateLeverage")),
            ("asset", .int(asset)),
            ("isCross", .bool(isCross)),
            ("leverage", .int(leverage)),
        ]))
    }
    
    static func encodeOrderAction(orders: [Value], grouping: String) -> Data {
        encode(.map([
            ("type", .string("order")),
            ("orders", .array(orders)),
            ("grouping", .string(grouping)),
        ]))
    }
    
    static func encodeOrderWire(
        asset: Int,
        isBuy: Bool,
        price: String,
        size: String,
        reduceOnly: Bool,
        tif: HLOrderTIF
    ) -> Value {
        .map([
            ("a", .int(asset)),
            ("b", .bool(isBuy)),
            ("p", .string(price)),
            ("s", .string(size)),
            ("r", .bool(reduceOnly)),
            ("t", .map([
                ("limit", .map([
                    ("tif", .string(tif.rawValue)),
                ])),
            ])),
        ])
    }
    
    private static func write(_ value: Value, into data: inout Data) {
        switch value {
        case .string(let s):
            writeString(s, into: &data)
        case .int(let i):
            writeInt(i, into: &data)
        case .bool(let b):
            data.append(b ? 0xC3 : 0xC2)
        case .array(let items):
            writeArray(items, into: &data)
        case .map(let pairs):
            writeMap(pairs, into: &data)
        }
    }
    
    private static func writeInt(_ value: Int, into data: inout Data) {
        if value >= 0 {
            if value <= 127 {
                data.append(UInt8(value))
            } else if value <= 0xFF {
                data.append(contentsOf: [0xCC, UInt8(value)])
            } else if value <= 0xFFFF {
                data.append(0xCD)
                data.append(UInt8((value >> 8) & 0xFF))
                data.append(UInt8(value & 0xFF))
            } else if value <= 0xFFFF_FFFF {
                data.append(0xCE)
                for i in (0..<4).reversed() {
                    data.append(UInt8((value >> (i * 8)) & 0xFF))
                }
            } else {
                writeInt64(Int64(value), into: &data)
            }
        } else {
            writeInt64(Int64(value), into: &data)
        }
    }
    
    private static func writeInt64(_ value: Int64, into data: inout Data) {
        data.append(0xD3)
        for i in (0..<8).reversed() {
            data.append(UInt8((value >> (i * 8)) & 0xFF))
        }
    }
    
    private static func writeString(_ value: String, into data: inout Data) {
        let bytes = Array(value.utf8)
        let count = bytes.count
        if count <= 31 {
            data.append(UInt8(0xA0 | count))
        } else if count <= 0xFF {
            data.append(contentsOf: [0xD9, UInt8(count)])
        } else if count <= 0xFFFF {
            data.append(0xDA)
            data.append(UInt8((count >> 8) & 0xFF))
            data.append(UInt8(count & 0xFF))
        } else {
            data.append(0xDB)
            for i in (0..<4).reversed() {
                data.append(UInt8((count >> (i * 8)) & 0xFF))
            }
        }
        data.append(contentsOf: bytes)
    }
    
    private static func writeArray(_ array: [Value], into data: inout Data) {
        let count = array.count
        if count <= 15 {
            data.append(UInt8(0x90 | count))
        } else if count <= 0xFFFF {
            data.append(0xDC)
            data.append(UInt8((count >> 8) & 0xFF))
            data.append(UInt8(count & 0xFF))
        } else {
            data.append(0xDD)
            for i in (0..<4).reversed() {
                data.append(UInt8((count >> (i * 8)) & 0xFF))
            }
        }
        for item in array {
            write(item, into: &data)
        }
    }
    
    private static func writeMap(_ pairs: [(String, Value)], into data: inout Data) {
        let count = pairs.count
        if count <= 15 {
            data.append(UInt8(0x80 | count))
        } else if count <= 0xFFFF {
            data.append(0xDE)
            data.append(UInt8((count >> 8) & 0xFF))
            data.append(UInt8(count & 0xFF))
        } else {
            data.append(0xDF)
            for i in (0..<4).reversed() {
                data.append(UInt8((count >> (i * 8)) & 0xFF))
            }
        }
        for (key, value) in pairs {
            writeString(key, into: &data)
            write(value, into: &data)
        }
    }
}

// MARK: - Hyperliquid L1 Action Signing

enum HyperliquidL1Signing {
    private static let domainTypeHash = Keccak256.hash(Data("EIP712Domain(string name,string version,uint256 chainId,address verifyingContract)".utf8))
    private static let agentTypeHash = Keccak256.hash(Data("Agent(string source,bytes32 connectionId)".utf8))
    
    static func createActionHash(
        actionBytes: Data,
        nonce: Int,
        vaultAddress: String? = nil,
        expiresAfter: Int? = nil
    ) -> Data {
        var bytes = actionBytes
        bytes.append(contentsOf: uint64BytesBigEndian(nonce))
        
        if let vault = vaultAddress {
            bytes.append(0x01)
            bytes.append(contentsOf: hexToBytes(vault))
        } else {
            bytes.append(0x00)
        }
        
        if let expires = expiresAfter {
            bytes.append(0x00)
            bytes.append(contentsOf: uint64BytesBigEndian(expires))
        }
        
        return Keccak256.hash(bytes)
    }
    
    static func createActionHash(
        action: HyperliquidMsgPack.Value,
        nonce: Int,
        vaultAddress: String? = nil,
        expiresAfter: Int? = nil
    ) -> Data {
        createActionHash(
            actionBytes: HyperliquidMsgPack.encode(action),
            nonce: nonce,
            vaultAddress: vaultAddress,
            expiresAfter: expiresAfter
        )
    }
    
    static func buildAgentDigest(actionHash: Data, isTestnet: Bool) -> Data {
        var domainEncoded = Data()
        domainEncoded.append(domainTypeHash)
        domainEncoded.append(Keccak256.hash(Data(HyperliquidConfig.eip712DomainName.utf8)))
        domainEncoded.append(Keccak256.hash(Data(HyperliquidConfig.eip712DomainVersion.utf8)))
        domainEncoded.append(uint256Bytes(HyperliquidConfig.eip712ChainId))
        domainEncoded.append(addressWord(HyperliquidConfig.eip712VerifyingContract))
        let domainSeparator = Keccak256.hash(domainEncoded)
        
        let source = isTestnet ? "b" : "a"
        var agentEncoded = Data()
        agentEncoded.append(agentTypeHash)
        agentEncoded.append(Keccak256.hash(Data(source.utf8)))
        agentEncoded.append(actionHash)
        let agentStructHash = Keccak256.hash(agentEncoded)
        
        var digestInput = Data([0x19, 0x01])
        digestInput.append(domainSeparator)
        digestInput.append(agentStructHash)
        return Keccak256.hash(digestInput)
    }
    
    static func buildAgentTypedData(actionHash: Data, isTestnet: Bool) -> EIP712TypedData {
        let hashHex = "0x" + actionHash.map { String(format: "%02x", $0) }.joined()
        
        let types: [String: [EIP712TypeDefinition]] = [
            "EIP712Domain": [
                EIP712TypeDefinition(name: "name", type: "string"),
                EIP712TypeDefinition(name: "version", type: "string"),
                EIP712TypeDefinition(name: "chainId", type: "uint256"),
                EIP712TypeDefinition(name: "verifyingContract", type: "address")
            ],
            "Agent": [
                EIP712TypeDefinition(name: "source", type: "string"),
                EIP712TypeDefinition(name: "connectionId", type: "bytes32")
            ]
        ]
        
        let message: [String: AnyCodable] = [
            "source": AnyCodable(isTestnet ? "b" : "a"),
            "connectionId": AnyCodable(hashHex)
        ]
        
        return EIP712TypedData(
            types: types,
            primaryType: "Agent",
            domain: .hyperliquid,
            message: message
        )
    }
    
    private static func uint64BytesBigEndian(_ value: Int) -> [UInt8] {
        var bytes = [UInt8](repeating: 0, count: 8)
        var v = UInt64(bitPattern: Int64(value))
        for i in (0..<8).reversed() {
            bytes[i] = UInt8(v & 0xFF)
            v >>= 8
        }
        return bytes
    }
    
    private static func uint256Bytes(_ value: Int) -> Data {
        var bytes = [UInt8](repeating: 0, count: 32)
        var v = UInt64(value)
        for i in (24..<32).reversed() {
            bytes[i] = UInt8(v & 0xFF)
            v >>= 8
        }
        return Data(bytes)
    }
    
    private static func addressWord(_ address: String) -> Data {
        let addressBytes = hexToBytes(address)
        var bytes = [UInt8](repeating: 0, count: 32)
        let start = max(0, 32 - addressBytes.count)
        for (index, byte) in addressBytes.suffix(20).enumerated() {
            bytes[start + index] = byte
        }
        return Data(bytes)
    }
    
    private static func hexToBytes(_ hex: String) -> [UInt8] {
        var h = hex
        if h.hasPrefix("0x") { h = String(h.dropFirst(2)) }
        var bytes = [UInt8]()
        var index = h.startIndex
        while index < h.endIndex {
            let next = h.index(index, offsetBy: 2, limitedBy: h.endIndex) ?? h.endIndex
            if let byte = UInt8(h[index..<next], radix: 16) {
                bytes.append(byte)
            }
            index = next
        }
        return bytes
    }
}
