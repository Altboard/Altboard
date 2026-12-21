import SwiftUI

struct KeyboardSettingsView: View {

  @Binding var selectedKind: KeyboardKind

  var body: some View {
    Form {
      Section {
        Picker("Keyboard Type", selection: self.$selectedKind) {
          ForEach(KeyboardKind.allCases, id: \.self) { kind in
            Text(LocalizedStringKey(kind.displayNameKey)).tag(kind)
          }
        }
        Toggle("Haptic Feedback", isOn: self.$keyboardHapticsEnabled)
        if !self.needsInputModeSwitchKey {
          Toggle("Show Keyboard Switch Key", isOn: self.$showGlobeKey)
        }
      } footer: {
        if !self.needsInputModeSwitchKey {
          Text("Display an extra globe key on the keyboard. Your device already provides one, so this is optional.")
        }
      }
      Section {
        Toggle("“.” Shortcut", isOn: self.$periodShortcutEnabled)
      } footer: {
        Text("Double tapping the space bar will insert a period followed by a space.")
      }
      Section {
        Toggle("Delete by Word", isOn: self.$deleteByWordEnabled)
      } footer: {
        Text(Self.deleteByWordFooterMessage)
      }
    }
    .navigationTitle("Keyboard")
    .navigationBarTitleDisplayMode(.inline)
  }

  private static let deleteByWordFooterMessage: LocalizedStringKey = """
    Tapping the delete key erases a whole word. \
    Slide left on the key to delete characters one at a time, and back to the right to restore them.
    """

  @AppStorage(SharedKey.showGlobeKey, store: UserDefaults(suiteName: AppGroup.identifier))
  private var showGlobeKey = true
  @AppStorage(SharedKey.keyboardHapticsEnabled, store: UserDefaults(suiteName: AppGroup.identifier))
  private var keyboardHapticsEnabled = true
  @AppStorage(SharedKey.needsInputModeSwitchKey, store: UserDefaults(suiteName: AppGroup.identifier))
  private var needsInputModeSwitchKey = true
  @AppStorage(SharedKey.periodShortcutEnabled, store: UserDefaults(suiteName: AppGroup.identifier))
  private var periodShortcutEnabled = true
  @AppStorage(SharedKey.deleteByWordEnabled, store: UserDefaults(suiteName: AppGroup.identifier))
  private var deleteByWordEnabled = false
}
