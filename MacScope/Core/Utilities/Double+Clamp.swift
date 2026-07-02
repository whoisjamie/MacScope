import Foundation

extension Double {
    var clampedToUnitInterval: Double {
        min(max(self, 0), 1)
    }
}

extension UInt64 {
    func saturatingSubtract(_ other: UInt64) -> UInt64 {
        self >= other ? self - other : 0
    }
}
