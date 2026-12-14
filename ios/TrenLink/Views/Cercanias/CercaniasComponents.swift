import SwiftUI
import TrenLinkCore

struct CercaniasBadge: View {
    let route: CercaniasRoute

    var body: some View {
        Text(route.line)
            .font(CercaniasStyle.font(14, bold: true))
            .foregroundStyle(route.usesDarkText ? CercaniasStyle.ink : .white)
            .padding(.horizontal, 7)
            .padding(.vertical, 4)
            .background(Color(hex: route.color), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
    }
}

struct CercaniasTrackPill: View {
    let track: Int

    var body: some View {
        Text("Vía \(track)")
            .font(CercaniasStyle.font(13, bold: true))
            .foregroundStyle(CercaniasStyle.blue)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(CercaniasStyle.blueTint, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
    }
}

struct CercaniasActionButton: View {
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(CercaniasStyle.font(16, bold: true))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 52)
                .padding(.horizontal, 10)
                .background(CercaniasStyle.red, in: Capsule())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }
}

struct CercaniasChip: View {
    let label: String
    var active: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(CercaniasStyle.font(13, bold: true))
                .foregroundStyle(active ? .white : CercaniasStyle.ink)
                .padding(.horizontal, 13)
                .padding(.vertical, 10)
                .background(active ? CercaniasStyle.ink : CercaniasStyle.fog, in: Capsule())
        }
        .buttonStyle(.plain)
    }
}

struct CercaniasLinkMark: View {
    let signal: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: "dot.radiowaves.left.and.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(signal ? CercaniasStyle.green : CercaniasStyle.gray)
                Text(signal ? "TrenLink" : "Sin señal")
                    .font(CercaniasStyle.font(13, bold: true))
                    .foregroundStyle(signal ? CercaniasStyle.green : CercaniasStyle.gray)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(signal ? CercaniasStyle.greenTint : CercaniasStyle.fog, in: Capsule())
        }
        .buttonStyle(.plain)
    }
}

struct CercaniasHeader: View {
    let title: String
    var ride: Bool = false
    let onBack: () -> Void
    var onEnd: (() -> Void)? = nil

    var body: some View {
        ZStack {
            Text(title)
                .font(CercaniasStyle.font(16, bold: true))
                .foregroundStyle(ride ? .white : CercaniasStyle.ink)

            HStack {
                Button(action: onBack) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(CercaniasStyle.ink)
                        .frame(width: 40, height: 40)
                        .background(ride ? Color.white : CercaniasStyle.fog, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Volver")

                Spacer()

                if let onEnd {
                    Button(action: onEnd) {
                        Text("Terminar")
                            .font(CercaniasStyle.font(13, bold: true))
                            .foregroundStyle(.white)
                            .padding(6)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .frame(height: 57)
        .padding(.horizontal, 12)
        .background(ride ? CercaniasStyle.red : .white)
    }
}

struct CercaniasLanguageMenu: View {
    @Binding var selectedLanguage: AppLanguage

    var body: some View {
        Menu {
            ForEach(AppLanguage.picoLanguages) { lang in
                Button {
                    selectedLanguage = lang
                } label: {
                    if selectedLanguage == lang {
                        Label(lang.displayName, systemImage: "checkmark")
                    } else {
                        Text(lang.displayName)
                    }
                }
            }
        } label: {
            Text("\(selectedLanguage.displayName)  ▾")
                .font(CercaniasStyle.font(13, bold: true))
                .foregroundStyle(.white)
                .padding(.horizontal, 13)
                .padding(.vertical, 10)
                .background(CercaniasStyle.ink, in: Capsule())
        }
    }
}

struct CercaniasLogoMark: View {
    var body: some View {
        ZStack {
            Circle()
                .fill(CercaniasStyle.red)
                .frame(width: 34, height: 34)
            Text("C")
                .font(CercaniasStyle.font(19, bold: true))
                .foregroundStyle(.white)
        }
    }
}
