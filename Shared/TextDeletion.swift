
import Foundation

enum TextDeletion {

  static func presses(in text: Substring) -> [Substring] {
    let scalars = text.unicodeScalars
    var starts = [String.Index]()
    for characterStart in text.indices {
      starts.append(characterStart)
      let characterEnd = text.index(after: characterStart)
      var index = scalars.index(after: characterStart)
      while index < characterEnd {
        if self.takesPressOfItsOwn(scalars[index]) { starts.append(index) }
        index = scalars.index(after: index)
      }
    }
    return zip(starts, starts.dropFirst() + [text.endIndex]).map { text[$0 ..< $1] }
  }

  static func pressCount(for text: Substring) -> Int {
    self.presses(in: text).count
  }

  static func lastWord(in text: Substring) -> Substring {
    guard let last = text.last else { return text }
    if last.isNewline { return text[text.index(before: text.endIndex)...] }
    let lineStart = text.lastIndex(where: \.isNewline).map { text.index(after: $0) } ?? text.startIndex
    let line = text[lineStart...]
    var wordStart = line.startIndex
    line.enumerateSubstrings(
      in: line.startIndex ..< line.endIndex,
      options: [.byWords, .reverse, .substringNotRequired],
    ) { _, range, _, stop in
      wordStart = range.lowerBound
      stop = true
    }
    if let emoji = line.lastIndex(where: \.isEmoji), emoji > wordStart {
      wordStart = emoji
    }
    return line[wordStart...]
  }

  private static func takesPressOfItsOwn(_ scalar: Unicode.Scalar) -> Bool {
    switch scalar.value {
    case 0x1100 ... 0x11FF: false
    case 0x000A, 0x0530 ... 0x194F, 0x200C: true
    default: false
    }
  }
}

extension Character {
  fileprivate var isEmoji: Bool {
    guard let first = self.unicodeScalars.first else { return false }
    return first.properties.isEmojiPresentation || self.unicodeScalars.contains("\u{FE0F}")
  }
}
