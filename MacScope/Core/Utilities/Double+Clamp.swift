extension Double {
    var clampedToUnitInterval: Double { max(0, min(1, self)) }
}

extension UInt64 {
    func saturatingSubtract(_ other: UInt64) -> UInt64 { self > other ? self - other : 0 }
}
