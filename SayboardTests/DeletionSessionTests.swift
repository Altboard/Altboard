import Foundation
import Testing

@Suite("DeletionSession")
struct DeletionSessionTests {

  @Test
  func `a tap deletes the character before the cursor`() {
    var session = DeletionSession(before: "Hello", selected: nil, unit: .character)
    #expect(session.begin() == .deleteBackward(1))
  }

  @Test
  func `a tap set to words deletes the last word with the space after it`() {
    var session = DeletionSession(before: "Hello world ", selected: nil, unit: .word)
    #expect(session.begin() == .deleteBackward(6))
  }

  @Test(arguments: [DeletionUnit.character, .word])
  func `a tap deletes a selection with one press, and a hold goes on before it`(unit: DeletionUnit) {
    var session = DeletionSession(before: "Hello ", selected: "big world", unit: unit)
    #expect(session.begin() == .deleteBackward(1))
    #expect(session.repeatEdit(1, currentContext: Self.noContext) == .deleteBackward(unit == .word ? 6 : 1))
  }

  @Test(arguments: [DeletionUnit.character, .word])
  func `a tap with no text before the cursor still presses delete once`(unit: DeletionUnit) {
    var session = DeletionSession(before: nil, selected: nil, unit: unit)
    #expect(session.begin() == .deleteBackward(1))
  }

  @Test
  func `a held key repeats after half a second, then ten times a second, then every 0.35 seconds`() {
    #expect(DeletionSession.delay(beforeRepeat: 1, unit: .character) == .milliseconds(500))
    #expect(DeletionSession.delay(beforeRepeat: 2, unit: .character) == .milliseconds(100))
    #expect(DeletionSession.delay(beforeRepeat: 20, unit: .character) == .milliseconds(100))
    #expect(DeletionSession.delay(beforeRepeat: 21, unit: .character) == .milliseconds(350))
  }

  @Test
  func `after 20 repeats a held key deletes two words at a time, never past the text it knew`() {
    var session = DeletionSession(
      before: "one two three " + String(repeating: "x", count: 21),
      selected: nil,
      unit: .character,
    )
    #expect(session.begin() == .deleteBackward(1))
    for index in 1 ... 20 {
      #expect(session.repeatEdit(index, currentContext: Self.noContext) == .deleteBackward(1))
    }
    #expect(session.repeatEdit(21, currentContext: Self.noContext) == .deleteBackward(10))
    #expect(session.repeatEdit(22, currentContext: Self.noContext) == .deleteBackward(4))
  }

  @Test
  func `a held key set to words deletes a word every 0.35 seconds`() {
    #expect(DeletionSession.delay(beforeRepeat: 1, unit: .word) == .milliseconds(500))
    #expect(DeletionSession.delay(beforeRepeat: 2, unit: .word) == .milliseconds(350))
    var session = DeletionSession(before: "one two three", selected: nil, unit: .word)
    #expect(session.begin() == .deleteBackward(5))
    #expect(session.repeatEdit(1, currentContext: Self.noContext) == .deleteBackward(4))
    #expect(session.repeatEdit(2, currentContext: Self.noContext) == .deleteBackward(4))
  }

  @Test
  func `past the text it knew, a word repeat deletes a word of what the document holds now`() {
    var session = DeletionSession(before: "two", selected: nil, unit: .word)
    #expect(session.begin() == .deleteBackward(3))
    #expect(session.repeatEdit(1) { "Earlier text. " } == .deleteBackward(6))
  }

  @Test
  func `with no text to read, a repeat presses once for a character and three times for a word`() {
    var characters = DeletionSession(before: nil, selected: nil, unit: .character)
    _ = characters.begin()
    #expect(characters.repeatEdit(1, currentContext: Self.noContext) == .deleteBackward(1))
    var words = DeletionSession(before: nil, selected: nil, unit: .word)
    _ = words.begin()
    #expect(words.repeatEdit(1, currentContext: Self.noContext) == .deleteBackward(3))
  }

  @Test
  func `a drag past the dead zone deletes a character every 8 points`() {
    var session = DeletionSession(before: "Hello", selected: nil, unit: .character)
    _ = session.begin()
    #expect(session.drag(to: -15) == nil)
    #expect(!session.isDragging)
    #expect(session.drag(to: -16) == nil)
    #expect(session.isDragging)
    #expect(session.drag(to: -23) == nil)
    #expect(session.drag(to: -24) == .deleteBackward(1))
    #expect(session.drag(to: -40) == .deleteBackward(2))
  }

  @Test
  func `dragging back restores what the touch deleted, the tap's deletion included`() {
    var session = DeletionSession(before: "Hello", selected: nil, unit: .character)
    _ = session.begin()
    _ = session.drag(to: -16)
    #expect(session.drag(to: -40) == .deleteBackward(3))
    #expect(session.drag(to: -24) == .insert("el"))
    #expect(session.drag(to: 8) == .insert("lo"))
    #expect(session.drag(to: 0) == .deleteBackward(1))
  }

  @Test
  func `past either end of the known text, the way back starts at once`() {
    var session = DeletionSession(before: "ab", selected: nil, unit: .character)
    _ = session.begin()
    _ = session.drag(to: -16)
    #expect(session.drag(to: -200) == .deleteBackward(1))
    #expect(session.drag(to: -193) == nil)
    #expect(session.drag(to: -192) == .insert("a"))
  }

  @Test
  func `a drag brings back a deleted selection`() {
    var session = DeletionSession(before: "Hi ", selected: "there", unit: .character)
    #expect(session.begin() == .deleteBackward(1))
    _ = session.drag(to: 16)
    #expect(session.drag(to: 56) == .insert("there"))
  }

  @Test
  func `a drag moves by characters even when a tap deletes words`() {
    var session = DeletionSession(before: "one two", selected: nil, unit: .word)
    #expect(session.begin() == .deleteBackward(3))
    _ = session.drag(to: -16)
    #expect(session.drag(to: -24) == .deleteBackward(1))
    #expect(session.drag(to: 0) == .insert(" tw"))
  }

  @Test
  func `a drag stops the repeat`() {
    var session = DeletionSession(before: "Hello", selected: nil, unit: .character)
    _ = session.begin()
    _ = session.drag(to: -16)
    #expect(session.repeatEdit(1, currentContext: Self.noContext) == nil)
  }

  @Test
  func `once deleting went past the text it knew, a drag changes nothing`() {
    var session = DeletionSession(before: "ab", selected: nil, unit: .character)
    _ = session.begin()
    #expect(session.repeatEdit(1, currentContext: Self.noContext) == .deleteBackward(1))
    #expect(session.repeatEdit(2) { "xyz" } == .deleteBackward(1))
    _ = session.drag(to: 16)
    #expect(session.isDragging)
    #expect(session.drag(to: 40) == nil)
    #expect(session.drag(to: -40) == nil)
  }

  @Test
  func `after the document changes under the touch, a hold deletes what it holds now and a drag changes nothing`() {
    var session = DeletionSession(before: "one two", selected: nil, unit: .word)
    _ = session.begin()
    session.forgetKnownText()
    #expect(session.repeatEdit(1) { "Other field" } == .deleteBackward(5))
    _ = session.drag(to: 40)
    #expect(session.drag(to: 80) == nil)
  }

  @Test
  func `a Hindi word comes back one code point at a time`() {
    var session = DeletionSession(before: "नमस्ते", selected: nil, unit: .character)
    #expect(session.begin() == .deleteBackward(1))
    _ = session.drag(to: 16)
    #expect(session.drag(to: 24) == .insert("\u{0947}"))
  }

  private static func noContext() -> String? {
    nil
  }
}
