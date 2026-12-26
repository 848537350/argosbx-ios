import SwiftUI
import UIKit

enum Theme {
    static var background: LinearGradient {
        LinearGradient(
            colors: [
                Color(red: 0.99, green: 0.85, blue: 0.90),
                Color(red: 0.88, green: 0.82, blue: 0.98),
                Color(red: 0.78, green: 0.88, blue: 1.00),
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static var accent: LinearGradient {
        LinearGradient(
            colors: [Color(red: 0.35, green: 0.45, blue: 1.0),
                     Color(red: 0.62, green: 0.35, blue: 0.98)],
            startPoint: .leading,
            endPoint: .trailing
        )
    }
}

struct Card<Content: View>: View {
    let title: String
    let icon: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .foregroundStyle(.purple)
                Text(title)
                    .font(.headline)
            }
            content
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.55))
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .shadow(color: Color.black.opacity(0.05), radius: 8, y: 3)
    }
}

struct FieldRow: View {
    let label: String
    let variable: String
    @Binding var text: String
    var placeholder: String = "留空默认"
    var keyboard: UIKeyboardType = .default

    var body: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text(label).font(.subheadline)
                Text(variable)
                    .font(.caption2.monospaced())
                    .foregroundStyle(.secondary)
            }
            Spacer()
            TextField(placeholder, text: $text)
                .multilineTextAlignment(.trailing)
                .keyboardType(keyboard)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .frame(maxWidth: 190)
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(Color.white.opacity(0.65))
                .clipShape(RoundedRectangle(cornerRadius: 9))
        }
    }
}
