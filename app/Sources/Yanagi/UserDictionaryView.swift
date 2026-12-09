import SwiftUI

struct UserDictionaryView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("User dictionary editing is temporarily unavailable")
                .font(.headline)
            Text("This version of Mozc Server no longer supports the dictionary editing interface. Your existing dictionary entries are still used for conversion.")
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
