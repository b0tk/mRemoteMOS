import Foundation

/// Equivalente a `ConnectionInfoInheritance` de mRemoteNG: un flag `Inherit*` por cada propiedad heredable.
public struct InheritanceConfig: Equatable, Sendable {
    public private(set) var inherited: Set<String> = []

    public init() {}

    public func isInherited(_ key: String) -> Bool { inherited.contains(key) }

    public mutating func set(_ key: String, _ on: Bool) {
        guard PropertySchema.byKey[key]?.inheritable == true else { return }
        if on { inherited.insert(key) } else { inherited.remove(key) }
    }

    /// "Inherit Everything".
    public mutating func setAll(_ on: Bool) {
        inherited = on ? Set(PropertySchema.inheritable.map(\.key)) : []
    }

    public var everything: Bool { inherited.count == PropertySchema.inheritable.count }
}
