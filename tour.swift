// The optional first-run tour. It only explains; it changes nothing.
import SwiftUI

struct TourView: View {
    static let count = 5
    let page: Int, macName: String
    let go: (Int) -> Void, done: () -> Void, setLang: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            HStack {
                if page > 0 { Text(verbatim: "\(page) / \(Self.count - 1)").font(.system(size: 12)).foregroundStyle(.secondary) }
                Spacer()
                Button(t("العربية", "English"), action: setLang).buttonStyle(.link)
            }
            art.frame(height: 170).frame(maxWidth: .infinity)
                .environment(\.layoutDirection, .leftToRight)   // the drawings never flip
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12))
                .accessibilityHidden(true)
            VStack(spacing: 8) {
                Text(title).font(.system(size: 20, weight: .bold))
                Text(text).font(.system(size: 14)).foregroundStyle(.secondary).lineSpacing(3)
            }.multilineTextAlignment(.center).frame(height: 116, alignment: .top)
            HStack {
                if page == 0 {
                    Button(t("Skip", "تخطي"), action: done)
                    Spacer()
                    Button(t("Show me how", "وريني إزاي")) { go(1) }.buttonStyle(.borderedProminent)
                } else {
                    Button(t("Back", "رجوع")) { go(page - 1) }
                    Spacer()
                    if page < Self.count - 1 {
                        Button(t("Skip", "تخطي"), action: done).buttonStyle(.link)
                        Button(t("Next", "التالي")) { go(page + 1) }.buttonStyle(.borderedProminent)
                    } else { Button(t("Start", "ابدأ"), action: done).buttonStyle(.borderedProminent) }
                }
            }.controlSize(.large)
        }
        .padding(24).frame(width: 480)
        .environment(\.layoutDirection, lang == .ar ? .rightToLeft : .leftToRight)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    var title: String {
        switch page {
        case 0: t("See yourself while you film", "شوف نفسك وإنت بتصور")
        case 1: t("Prepare the Mac once", "جهّز الماك مرة واحدة")
        case 2: t("Connect the iPhone", "وصّل الآيفون")
        case 3: t("Turn the phone and film", "لف الموبايل وصوّر")
        default: t("Control the picture", "اتحكم في الصورة")
        }
    }
    var text: String {
        switch page {
        case 0: t("Your iPhone camera on the Mac, in landscape and without a cable. Want a quick tour?",
                  "كاميرا الآيفون على الماك، بالعرض ومن غير كابل. تحب جولة سريعة؟")
        case 1: t("Allow screen recording, then reopen the app.\nIn System Settings, search for AirPlay Receiver and turn it on.",
                  "اسمح بتسجيل الشاشة، وبعدها افتح البرنامج من جديد.\nوفي إعدادات الماك، دوّر على AirPlay Receiver وشغّله.")
        case 2: t("Swipe down from the top right corner of the iPhone.\n(With a Home button: swipe up from the bottom.)\nTap Screen Mirroring, then choose “\(macName)”.",
                  "اسحب لتحت من أعلى يمين شاشة الآيفون.\n(لو فيه زرار Home: اسحب لفوق من تحت.)\nدوس Screen Mirroring، واختار «\(macName)».")
        case 3: t("Open the Camera app and turn the phone sideways. The picture opens on the Mac by itself.\nMake a short test recording first.",
                  "افتح الكاميرا ولف الموبايل بالعرض. الصورة هتفتح على الماك لوحدها.\nاعمل تسجيل تجربة قصير الأول.")
        default: t("Move the mouse to see the buttons.\nUpside down? Press F. To leave, press Esc.\nTo show it again from any app, press ⌃⌥R.",
                   "حرّك الماوس عشان الأزرار تظهر.\nالصورة مقلوبة؟ دوس F. عايز تخرج؟ دوس Esc.\nعشان ترجّعها من أي برنامج، دوس \u{2066}⌃⌥R\u{2069}.")
        }
    }

    @ViewBuilder var art: some View {
        switch page {
        case 1:
            VStack(spacing: 12) {
                toggle("record.circle", "Shooting Monitor")
                toggle("airplayvideo", "AirPlay Receiver")
            }
        case 2:
            HStack(spacing: 26) {
                phone { Image(systemName: "rectangle.on.rectangle").font(.system(size: 22)).foregroundStyle(.white) }
                Image(systemName: "wifi").font(.system(size: 30)).foregroundStyle(Color.accentColor)
                mac { Image(systemName: "airplayvideo").font(.system(size: 34)).foregroundStyle(.white) }
            }
        case 4:
            VStack(spacing: 14) {
                mac { Scene() }.scaleEffect(0.8).frame(height: 92)
                BarView(flip: {}, mirror: {}, hide: {}).allowsHitTesting(false).scaleEffect(0.8).frame(height: 40)
            }
        default:
            HStack(spacing: 22) {
                phone { Scene().frame(width: 124, height: 58).rotationEffect(.degrees(90)) }.rotationEffect(.degrees(page == 3 ? -90 : 0)).frame(width: page == 3 ? 134 : 68)
                Image(systemName: "arrow.right").font(.system(size: 28, weight: .semibold)).foregroundStyle(.secondary)
                mac { Scene() }
            }.scaleEffect(page == 3 ? 0.88 : 1)
        }
    }
    func toggle(_ icon: String, _ name: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon).foregroundStyle(Color.accentColor).frame(width: 24)
            Text(name).font(.system(size: 14, weight: .medium))
            Spacer()
            Capsule().fill(Color.accentColor).frame(width: 40, height: 22).overlay(alignment: .trailing) { Circle().fill(.white).padding(2) }
        }.padding(12).frame(width: 290).background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10))
    }
    func phone<V: View>(@ViewBuilder _ v: () -> V) -> some View {
        RoundedRectangle(cornerRadius: 12).fill(.black).frame(width: 68, height: 134)
            .overlay { v().frame(width: 58, height: 124).background(Color(white: 0.25)).clipShape(RoundedRectangle(cornerRadius: 8)) }
    }
    func mac<V: View>(@ViewBuilder _ v: () -> V) -> some View {
        VStack(spacing: 0) {
            RoundedRectangle(cornerRadius: 8).fill(.black).frame(width: 184, height: 108)
                .overlay { v().frame(width: 172, height: 80).background(Color(white: 0.25)) }
            Capsule().fill(Color(white: 0.6)).frame(width: 216, height: 8)
        }
    }
}

/// A simple person in front of a warm background.
struct Scene: View {
    var body: some View {
        GeometryReader { g in
            let h = g.size.height, dark = Color(red: 0.07, green: 0.08, blue: 0.12)
            ZStack {
                LinearGradient(colors: [Color(red: 0.12, green: 0.16, blue: 0.26), Color(red: 0.88, green: 0.56, blue: 0.36)], startPoint: .leading, endPoint: .trailing)
                Ellipse().fill(dark).frame(width: h * 0.28, height: h * 0.34).position(x: g.size.width / 2, y: h * 0.4)
                RoundedRectangle(cornerRadius: h * 0.18).fill(dark).frame(width: h * 0.66, height: h * 0.6).position(x: g.size.width / 2, y: h * 0.92)
            }.clipped()
        }
    }
}
