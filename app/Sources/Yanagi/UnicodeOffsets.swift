// Entry n is the UTF-16 length of the first n Unicode scalars.
func utf16Offsets(in text: String) -> [Int] {
    var offsets = [0]
    var offset = 0
    for scalar in text.unicodeScalars {
        offset += scalar.value > 0xFFFF ? 2 : 1
        offsets.append(offset)
    }
    return offsets
}
