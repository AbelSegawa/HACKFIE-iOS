import SwiftUI

struct GlassPanel<Content: View>: View {

    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(16)
            .background(
                .ultraThinMaterial,
                in: RoundedRectangle(
                    cornerRadius: 24,
                    style: .continuous
                )
            )
            .overlay {
                RoundedRectangle(
                    cornerRadius: 24,
                    style: .continuous
                )
                .stroke(.white.opacity(0.14), lineWidth: 1)
            }
            .shadow(
                color: .black.opacity(0.22),
                radius: 18,
                y: 8
            )
    }
}

extension View {
    func hackfieBackground() -> some View {
        background {
            ZStack {
                Color(
                    red: 0.035,
                    green: 0.045,
                    blue: 0.085
                )

                Circle()
                    .fill(.cyan.opacity(0.15))
                    .frame(width: 260)
                    .blur(radius: 90)
                    .offset(x: 150, y: -300)

                Circle()
                    .fill(.purple.opacity(0.16))
                    .frame(width: 260)
                    .blur(radius: 90)
                    .offset(x: -150, y: 250)
            }
            .ignoresSafeArea()
        }
    }
}