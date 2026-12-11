import Combine
import YanagiConversionProto

final class CandidateListState: ObservableObject {
    struct Candidate: Identifiable {
        let id: Int
        let text: String
        let isPictograph: Bool
        let hasSubCandidates: Bool
    }

    @Published private(set) var candidates: [Candidate] = []
    @Published private(set) var focusedID: Int?

    func update(from panel: Dojou_Ime_V1_CandidatePanel) {
        candidates = panel.items.map {
            Candidate(id: Int($0.id), text: $0.text, isPictograph: $0.isPictograph, hasSubCandidates: $0.hasSubCandidates_p)
        }
        let index = Int(panel.focusedIndex)
        focusedID = panel.hasFocusedIndex && candidates.indices.contains(index) ? candidates[index].id : nil
    }

    func updateShortcodeCandidates(_ emoji: [String], focusedIndex: Int?) {
        candidates = emoji.enumerated().map { index, text in
            Candidate(id: index, text: text, isPictograph: true, hasSubCandidates: false)
        }
        focusedID = focusedIndex
    }
}
