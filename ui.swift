// What people see: the setup window and the buttons over the picture. Layout only, no logic.
import SwiftUI

enum Phase: Equatable { case permission, connect, ready, lost, failed(String) }

struct HomeView: View {
    let phase: Phase, macName: String
    let allow: () -> Void, reopen: () -> Void, show: () -> Void, tour: () -> Void, setLang: () -> Void

    /// The step to do now: 1 permission, 2 connect, 3 film.
    var step: Int { switch phase { case .permission: 1; case .connect, .lost: 2; case .ready, .failed: 3 } }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                Text(t("See your iPhone camera in landscape", "شوف كاميرا الآيفون بالعرض")).font(.system(size: 18, weight: .bold))
                Spacer()
                Button(t("العربية", "English")) { setLang() }.buttonStyle(.link)
            }
            if phase == .lost {
                notice(t("The mirroring stopped. Check that the iPhone is still recording, then connect it again.",
                         "العرض فصل. اتأكد إن الآيفون لسه بيسجل، وبعدها وصّله تاني."))
            }
            if case .failed(let why) = phase { notice(t("Could not show the picture: ", "ما قدرتش أعرض الصورة: ") + why) }

            row(1, t("Allow screen recording", "اسمح بتسجيل الشاشة"),
                t("Turn on Shooting Monitor in the Mac settings, then reopen the app. Nothing gets recorded.",
                  "فعّل Shooting Monitor من إعدادات الماك، وبعدها افتح البرنامج من جديد. مفيش حاجة بتتسجل."))
            row(2, t("Connect the iPhone", "وصّل الآيفون"),
                t("On the iPhone: Control Center, then Screen Mirroring, then “\(macName)”.",
                  "من الآيفون: Control Center، وبعدها Screen Mirroring، وبعدها «\(macName)»."))
            row(3, t("Open the camera and turn the phone", "افتح الكاميرا ولف الموبايل"),
                t("The picture opens on the Mac by itself.", "الصورة بتفتح على الماك لوحدها."))

            HStack(spacing: 10) {
                switch phase {
                case .permission:
                    Button(t("Open settings", "افتح الإعدادات"), action: allow).buttonStyle(.borderedProminent)
                    Button(t("Reopen the app", "افتح البرنامج من جديد"), action: reopen)
                case .connect, .lost:
                    ProgressView().controlSize(.small)
                    Text(t("Waiting for the iPhone…", "مستني الآيفون…")).foregroundStyle(.secondary)
                case .ready, .failed:
                    Button(t("Show the picture", "اعرض الصورة"), action: show).buttonStyle(.borderedProminent)
                }
                Spacer()
                Button(t("How it works", "إزاي تستعمله"), action: tour).buttonStyle(.link).controlSize(.regular)
            }.controlSize(.large).frame(height: 32)

            Divider()
            HStack(spacing: 18) {
                key("⌃⌥R", t("Show or hide", "إظهار أو إخفاء"))
                key("⌃⌥F", t("Flip", "قلب الصورة"))
                key("⌃⌥Q", t("Quit", "خروج"))
            }
        }
        .padding(24).frame(width: 480)
        .environment(\.layoutDirection, lang == .ar ? .rightToLeft : .leftToRight)
        .environment(\.locale, Locale(identifier: lang.rawValue))
        .background(Color(nsColor: .windowBackgroundColor))
    }

    func row(_ n: Int, _ title: String, _ detail: String) -> some View {
        let done = n < step, now = n == step
        return HStack(alignment: .top, spacing: 12) {
            Image(systemName: done ? "checkmark.circle.fill" : now ? "\(n).circle.fill" : "\(n).circle")
                .font(.system(size: 24)).foregroundStyle(done ? Color.green : now ? .accentColor : .secondary)
                .environment(\.locale, Locale(identifier: "en"))
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 15, weight: now ? .semibold : .regular)).foregroundStyle(now ? .primary : .secondary)
                if now { Text(detail).font(.system(size: 13)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
            }.padding(.top, 3)
        }.accessibilityElement(children: .combine).accessibilityValue(done ? t("Done", "تم") : "")
    }
    func notice(_ s: String) -> some View {
        Label(s, systemImage: "exclamationmark.triangle.fill").font(.system(size: 13, weight: .medium))
            .fixedSize(horizontal: false, vertical: true).padding(12).frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.orange.opacity(0.18), in: RoundedRectangle(cornerRadius: 8))
    }
    func key(_ k: String, _ what: String) -> some View {
        HStack(spacing: 6) {
            Text("\u{2066}\(k)\u{2069}").font(.system(size: 12, weight: .medium)).padding(.horizontal, 6).padding(.vertical, 2)
                .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 5))
            Text(what).font(.system(size: 12)).foregroundStyle(.secondary)
        }
    }
}

/// Buttons over the picture. Each one shows its key.
struct BarView: View {
    let flip: () -> Void, mirror: () -> Void, hide: () -> Void
    var body: some View {
        HStack(spacing: 4) {
            item("arrow.up.arrow.down", t("Flip", "قلب"), "F", flip)
            item("arrow.left.and.right", t("Mirror", "مراية"), "M", mirror)
            item("xmark", t("Hide", "إخفاء"), "Esc", hide)
        }
        .padding(6).background(Color.black.opacity(0.75), in: Capsule())
        .overlay(Capsule().strokeBorder(.white.opacity(0.2)))
        .environment(\.layoutDirection, lang == .ar ? .rightToLeft : .leftToRight)
    }
    func item(_ icon: String, _ name: String, _ key: String, _ act: @escaping () -> Void) -> some View {
        Button(action: act) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                Text(name)
                Text(key).foregroundStyle(.white.opacity(0.6))
            }
            .font(.system(size: 15, weight: .medium)).foregroundStyle(.white)
            .fixedSize().padding(.horizontal, 16).padding(.vertical, 10).contentShape(Capsule())
        }.buttonStyle(.plain).focusable(false)
    }
}
