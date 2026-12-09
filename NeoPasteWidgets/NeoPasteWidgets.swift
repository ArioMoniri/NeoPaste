//
// NeoPaste — Copyright © 2025-2026 Ariorad Moniri
// Licensed under the PolyForm Noncommercial License 1.0.0. See LICENSE.
//

import SwiftUI
import WidgetKit

@main
struct NeoPasteWidgets: WidgetBundle {
    @WidgetBundleBuilder
    var body: some Widget {
        StatusWidget()
        if #available(macOS 26.0, *) {
            SaveClipboardControl()
            ReviewClipboardControl()
            PauseControl()
            BatchControl()
        }
    }
}
