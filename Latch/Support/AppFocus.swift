import SwiftUI

enum AppFocus: Hashable {
    case librarySearch
    case menuBarSearch
    case menuBarResult(UUID)
}
