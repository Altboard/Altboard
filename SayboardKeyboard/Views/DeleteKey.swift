
import SwiftUI

struct DeleteKey: View {

  let fixedWidth: CGFloat
  let deletesWords: Bool
  let proxy: KeyboardProxy

  var body: some View {
    Image(systemName: "delete.left")
      .font(.system(size: 18.kbScaled))
      .symbolVariant(self.isTouching ? .fill : .none)
      .contentTransition(.identity)
      .transaction(value: self.isTouching) { $0.animation = nil }
      .foregroundStyle(.primary)
      .frame(width: self.fixedWidth, height: KeyboardChromeMetrics.keyHeight)
      .keyBackground(
        shape: .rounded,
        fill: Color(self.isTouching ? .keyPressedBackground : .keyBackground),
        isPressed: self.isTouching,
      )
      .contentShape(.rect)
      .gesture(self.touch)
      .onChange(of: self.isTouching) { _, isTouching in
        if !isTouching { self.endTouch() }
      }
      .task(id: self.touchStart) {
        guard self.touchStart != nil else { return }
        await self.repeatWhileHeld()
      }
      .gatedSensoryFeedback(.selection, trigger: self.editCount)
      .sensoryFeedback(.impact(weight: .light), trigger: self.dragCount)
      .accessibilityElement(children: .combine)
      .accessibilityAddTraits(.isButton)
      .accessibilityAction {
        self.proxy.beginDeleting()
        self.proxy.endDeleting()
      }
  }

  @GestureState private var isTouching = false
  @State private var touchStart: CGPoint?
  @State private var editCount = 0
  @State private var dragCount = 0

  private var touch: some Gesture {
    DragGesture(minimumDistance: 0)
      .updating(self.$isTouching) { _, isTouching, _ in
        isTouching = true
      }
      .onChanged { value in
        if value.startLocation != self.touchStart {
          self.touchStart = value.startLocation
          self.proxy.beginDeleting()
          self.editCount &+= 1
        }
        let drag = self.proxy.dragDeleting(value.translation.width)
        if drag.startedDrag { self.dragCount &+= 1 }
        if drag.edited { self.editCount &+= 1 }
      }
      .onEnded { _ in
        self.endTouch()
      }
  }

  private func repeatWhileHeld() async {
    let unit: DeletionUnit = self.deletesWords ? .word : .character
    var index = 1
    while true {
      try? await Task.sleep(for: DeletionSession.delay(beforeRepeat: index, unit: unit))
      guard !Task.isCancelled, self.isTouching, self.proxy.repeatDeleting(index) else { return }
      self.editCount &+= 1
      index += 1
    }
  }

  private func endTouch() {
    self.touchStart = nil
    self.proxy.endDeleting()
  }
}
