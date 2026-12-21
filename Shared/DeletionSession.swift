
import Foundation

enum DeletionUnit {
  case character
  case word
}

enum DeletionEdit: Equatable {
  case deleteBackward(Int)
  case insert(String)
}

struct DeletionSession {

  init(before: String?, selected: String?, unit: DeletionUnit) {
    let beforePresses = TextDeletion.presses(in: (before ?? "")[...])
    let selection = selected ?? ""
    self.presses = beforePresses + TextDeletion.presses(in: selection[...])
    self.position = self.presses.count
    self.selectionStart = selection.isEmpty ? nil : beforePresses.count
    self.unit = unit
  }

  private(set) var isDragging = false

  static func delay(beforeRepeat index: Int, unit: DeletionUnit) -> Duration {
    if index == 1 { return self.firstRepeatDelay }
    return unit == .character && index <= self.characterRepeats ? self.characterRepeatInterval : self.wordRepeatInterval
  }

  mutating func begin() -> DeletionEdit {
    if let selectionStart = self.selectionStart {
      self.selectionStart = nil
      self.position = selectionStart
      return .deleteBackward(1)
    }
    guard self.position > 0 else {
      self.hasLeftKnownText = true
      return .deleteBackward(1)
    }
    return .deleteBackward(self.deleteKnown(self.unit, count: 1))
  }

  mutating func repeatEdit(_ index: Int, currentContext: () -> String?) -> DeletionEdit? {
    guard !self.isDragging else { return nil }
    let step = self.repeatStep(index)
    if self.position > 0 {
      return .deleteBackward(self.deleteKnown(step.unit, count: step.count))
    }
    self.hasLeftKnownText = true
    guard step.unit == .word else { return .deleteBackward(step.count) }
    guard let context = currentContext(), !context.isEmpty else { return .deleteBackward(Self.wordPressesUnread) }
    return .deleteBackward(Self.pressCount(ofWords: step.count, endingAt: context[...]))
  }

  mutating func drag(to translation: CGFloat) -> DeletionEdit? {
    if !self.isDragging {
      guard abs(translation) >= Self.dragDeadZone else { return nil }
      self.isDragging = true
      self.anchorTranslation = translation < 0 ? -Self.dragDeadZone : Self.dragDeadZone
      self.anchorPosition = self.position
    }
    guard !self.hasLeftKnownText else { return nil }
    let steps = Int((self.anchorTranslation - translation) / Self.pointsPerPress)
    var target = self.anchorPosition - steps
    if !(0 ... self.presses.count).contains(target) {
      target = min(max(target, 0), self.presses.count)
      self.anchorTranslation = translation
      self.anchorPosition = target
    }
    return self.move(to: target)
  }

  mutating func forgetKnownText() {
    self.position = 0
    self.selectionStart = nil
    self.hasLeftKnownText = true
  }

  private static let firstRepeatDelay = Duration.milliseconds(500)
  private static let characterRepeatInterval = Duration.milliseconds(100)
  private static let characterRepeats = 20
  private static let wordRepeatInterval = Duration.milliseconds(350)
  private static let wordsPerLateRepeat = 2
  private static let wordPressesUnread = 3

  private static let dragDeadZone: CGFloat = 16
  private static let pointsPerPress: CGFloat = 8

  private let presses: [Substring]
  private let unit: DeletionUnit
  private var position: Int
  private var selectionStart: Int?
  private var hasLeftKnownText = false
  private var anchorTranslation: CGFloat = 0
  private var anchorPosition = 0

  private static func pressCount(ofWords count: Int, endingAt text: Substring) -> Int {
    var rest = text
    var presses = 0
    for _ in 0 ..< count where !rest.isEmpty {
      let word = TextDeletion.lastWord(in: rest)
      presses += TextDeletion.pressCount(for: word)
      rest = rest[..<word.startIndex]
    }
    return presses
  }

  private func repeatStep(_ index: Int) -> (unit: DeletionUnit, count: Int) {
    switch self.unit {
    case .word: (.word, 1)
    case .character: index <= Self.characterRepeats ? (.character, 1) : (.word, Self.wordsPerLateRepeat)
    }
  }

  private mutating func deleteKnown(_ unit: DeletionUnit, count: Int) -> Int {
    let wanted =
      switch unit {
      case .character: count
      case .word: Self.pressCount(ofWords: count, endingAt: self.presses[..<self.position].joined()[...])
      }
    let deleted = min(wanted, self.position)
    self.position -= deleted
    return deleted
  }

  private mutating func move(to target: Int) -> DeletionEdit? {
    let edit: DeletionEdit? =
      if target < self.position {
        .deleteBackward(self.position - target)
      } else if target > self.position {
        .insert(self.presses[self.position ..< target].joined())
      } else {
        nil
      }
    self.position = target
    return edit
  }
}
