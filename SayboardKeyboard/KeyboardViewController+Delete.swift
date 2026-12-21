
import UIKit

extension KeyboardViewController {

  func beginDeleting() {
    let proxy = textDocumentProxy
    var session = DeletionSession(
      before: proxy.documentContextBeforeInput,
      selected: proxy.selectedText,
      unit: self.keyboardState.deleteByWordEnabled ? .word : .character,
    )
    self.previousSpaceTap = nil
    self.apply(session.begin())
    self.deletion = session
    self.deletionDocument = proxy.documentIdentifier
  }

  func repeatDeleting(_ index: Int) -> Bool {
    guard var session = self.deletion, textDocumentProxy.hasText else { return false }
    let edit = session.repeatEdit(index) { self.textDocumentProxy.documentContextBeforeInput }
    self.deletion = session
    guard let edit else { return false }
    self.apply(edit)
    return true
  }

  func dragDeleting(_ translation: CGFloat) -> (startedDrag: Bool, edited: Bool) {
    guard var session = self.deletion else { return (false, false) }
    let wasDragging = session.isDragging
    let edit = session.drag(to: translation)
    self.deletion = session
    if let edit { self.apply(edit) }
    return (session.isDragging && !wasDragging, edit != nil)
  }

  func endDeleting() {
    self.deletion = nil
    self.deletionDocument = nil
  }

  func noteDocumentChangeForDeletion() {
    guard let document = self.deletionDocument, document != textDocumentProxy.documentIdentifier else { return }
    self.deletion?.forgetKnownText()
    self.deletionDocument = nil
  }

  private func apply(_ edit: DeletionEdit) {
    switch edit {
    case .deleteBackward(let presses):
      for _ in 0 ..< presses {
        textDocumentProxy.deleteBackward()
      }

    case .insert(let text):
      textDocumentProxy.insertText(text)
    }
  }
}
