import Foundation

/// Generic async loading state used by every section view model.
enum LoadState<Value> {
    case idle
    case loading
    case needsSetup
    case failed(String)
    case loaded(Value)

    var value: Value? {
        if case let .loaded(v) = self { return v }
        return nil
    }

    var isLoading: Bool {
        if case .loading = self { return true }
        return false
    }
}
