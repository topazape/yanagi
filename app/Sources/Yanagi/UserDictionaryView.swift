import SwiftUI

struct UserDictionaryView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("ユーザー辞書の編集は一時的に利用できません")
                .font(.headline)
            Text("現行の Mozc Server では、従来の辞書登録用 IPC が廃止されました。Mozc に登録済みのユーザー辞書は、引き続き変換に使われます。")
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
