import Foundation
import Testing

@Suite("TextDeletion")
struct TextDeletionTests {

  @Test(arguments: [
    ("abc", 3),
    ("e\u{301}", 1),
    ("👨‍👩‍👧‍👦", 1),
    ("🇺🇸", 1),
    ("1️⃣", 1),
    ("привет", 6),
    ("日本語", 3),
    ("한국어", 3),
    ("\u{1100}\u{1161}\u{11A8}", 1),
  ])
  func `one press removes a whole character in most scripts`(text: String, presses: Int) {
    #expect(TextDeletion.pressCount(for: text[...]) == presses)
  }

  @Test(arguments: [
    ("नमस्ते", 6),
    ("क्षि", 4),
    ("สวัสดี", 6),
    ("مَرْحَبًا", 9),
    ("שָׁלוֹם", 7),
    ("សួស្តី", 6),
  ])
  func `one press removes one code point in Hindi, Thai, Arabic, Hebrew and Khmer`(text: String, presses: Int) {
    #expect(TextDeletion.pressCount(for: text[...]) == presses)
  }

  @Test
  func `a zero-width non-joiner and the line feed of a CRLF take a press of their own`() {
    #expect(TextDeletion.pressCount(for: "نمی\u{200C}خواهم"[...]) == 9)
    #expect(TextDeletion.pressCount(for: "a\r\nb"[...]) == 4)
  }

  @Test
  func `the presses of a text are the pieces one press removes each`() {
    #expect(TextDeletion.presses(in: "aनमस्ते"[...]) == ["a", "न", "म", "स", "्", "त", "े"])
    #expect(TextDeletion.presses(in: "👍🏽\r\n"[...]) == ["👍🏽", "\r", "\n"])
  }

  @Test(arguments: [
    ("Hello world", "world"),
    ("Hello ", "Hello "),
    ("Hello world. ", "world. "),
    ("Hello world   ", "world   "),
    ("Привет, мир!", "мир!"),
    ("He said (hello)", "hello)"),
    ("version 2.5", "2.5"),
  ])
  func `a word goes with the spaces and punctuation after it`(text: String, word: String) {
    #expect(TextDeletion.lastWord(in: text[...]) == word)
  }

  @Test
  func `a line break is a word of its own and ends the word before it`() {
    #expect(TextDeletion.lastWord(in: "Hello\n"[...]) == "\n")
    #expect(TextDeletion.lastWord(in: "Hello\n  "[...]) == "  ")
    #expect(TextDeletion.lastWord(in: "Hello\nworld"[...]) == "world")
  }

  @Test(arguments: [
    ("Hello 👋", "👋"),
    ("Hello👋", "👋"),
    ("👋👋", "👋"),
    ("Hi 👨‍👩‍👧‍👦 ", "👨‍👩‍👧‍👦 "),
    ("Hi ❤️!", "❤️!"),
  ])
  func `an emoji is a word of its own`(text: String, word: String) {
    #expect(TextDeletion.lastWord(in: text[...]) == word)
  }

  @Test(arguments: [
    ("日本語のテキスト", "テキスト"),
    ("我喜欢学习中文", "中文"),
    ("สวัสดีครับ", "ครับ"),
  ])
  func `text in Chinese, Japanese and Thai splits into dictionary words`(text: String, word: String) {
    #expect(TextDeletion.lastWord(in: text[...]) == word)
  }

  @Test(arguments: ["   ", "...", "!?"])
  func `text without a word goes whole`(text: String) {
    #expect(TextDeletion.lastWord(in: text[...]) == text)
  }
}
