import Foundation

/// Represents the current state of the slot machine animation
enum SpinProgress: Equatable {
    case idle
    case spinning
    case assetLocked
    case leverageLocked
    case directionLocked
    case complete
    case revealing
    case assetRevealed
    case leverageRevealed
    case directionRevealed
    case fullyRevealed
}
