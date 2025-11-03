#if os(iOS)
import SwiftUI

struct Checkbox: View {
  @Binding var isOn: Bool
  var size: CGFloat =  20
  var body: some View {
    Button(action: { isOn.toggle() }) {
      ZStack {
        RoundedRectangle(cornerRadius: 6, style: .continuous)
          .strokeBorder(isOn ? Color.accentColor : Color.secondary.opacity(0.6), lineWidth: 2)
          .background(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
              .fill(isOn ? Color.accentColor.opacity(0.15) : Color.clear)
          )
          .frame(width: size, height: size)
        if isOn {
          Image(systemName: "checkmark")
            .font(.system(size: size * 0.6, weight: .bold))
            .foregroundStyle(Color.accentColor)
        }
      }
    }
    .buttonStyle(.plain)
    .accessibilityLabel("Checkbox")
    .accessibilityValue(isOn ? "Checked" : "Unchecked")
    .accessibilityAddTraits(.isButton)
  }
}
#endif
