import AppKit
import SwiftUI

final class UIState: ObservableObject {
    @Published var section = "alarms"
    @Published var newTimerName = ""
    @Published var newTimerMinutes = 10
}
