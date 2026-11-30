// AlAmiraTally.swift
// تطبيق عد وحصر يومي للسفن - الأميرة للتوكيلات الملاحية
// المطور: مصطفى شهاب - 01015942681
// iOS 16+  |  SwiftUI  |  ملف واحد: الصقه مكان ملف الـ App في مشروع Xcode جديد

import SwiftUI
import UIKit

let devName = "مصطفى شهاب"
let devPhone = "01015942681"

// MARK: - Model
struct TruckEntry: Codable, Identifiable, Hashable {
    var id = UUID()
    var time = Date()
    var weight: Double = 0   // طن
}

struct Report: Codable, Identifiable, Hashable {
    var id = UUID()
    var company = "الأميرة للتوكيلات الملاحية"
    var vessel = ""
    var date = Date()
    var start = Calendar.current.date(bySettingHour: 8, minute: 0, second: 0, of: Date()) ?? Date()
    var end = Calendar.current.date(bySettingHour: 17, minute: 0, second: 0, of: Date()) ?? Date()
    var winches = 2
    var trucks = 0          // عدد سيارات اليوم
    var bags = 0            // عدد البيج بجز
    var totalQty: Double = 0     // إجمالي كمية السفينة
    var previousQty: Double = 0  // وزن الأيام السابقة
    var todayQty: Double = 0     // وزن اليوم
    var log: [TruckEntry]? = nil // سجل السيارات (وقت + وزن)

    var cumulative: Double { previousQty + todayQty }          // حتى الآن
    var remaining: Double { max(totalQty - cumulative, 0) }    // المتبقي
}

// MARK: - Formatting
func fmt(_ d: Double) -> String {
    d.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(d)) : String(format: "%.2f", d)
}
func timeStr(_ d: Date) -> String {
    let f = DateFormatter(); f.locale = Locale(identifier: "en_US"); f.dateFormat = "h:mm"
    let h = Calendar.current.component(.hour, from: d)
    return f.string(from: d) + (h < 12 ? " ص" : " م")
}
func dateStr(_ d: Date) -> String {
    let f = DateFormatter(); f.locale = Locale(identifier: "en_US"); f.dateFormat = "d/M/yyyy"
    return f.string(from: d)
}

extension Report {
    var whatsappText: String {
        """
        🚢 \(company)
        📅 \(dateStr(date)) | \(vessel)
        🕘 بداية العمل: \(timeStr(start))
        🕓 انتهاء العمل: \(timeStr(end))
        🏗️ عدد الونش: \(winches)
        🚛 إجمالي عدد سيارات اليوم: \(trucks)
        ⚖️ إجمالي وزن السفينة حتى الآن: \(fmt(cumulative)) طن
        📦 إجمالي وزن السفينة على مدار اليوم: \(fmt(todayQty)) طن
        🛍️ إجمالي عدد بيج بجز: \(bags)
        ⏳ متبقي على انتهاء السفينة: \(fmt(remaining)) طن
        """
    }
}

// MARK: - Store (حفظ تلقائي)
final class Store: ObservableObject {
    @Published var current: Report { didSet { persist() } }
    @Published var history: [Report] { didSet { persist() } }

    init() {
        let ud = UserDefaults.standard
        current = ud.data(forKey: "cur").flatMap { try? JSONDecoder().decode(Report.self, from: $0) } ?? Report()
        history = ud.data(forKey: "hist").flatMap { try? JSONDecoder().decode([Report].self, from: $0) } ?? []
    }
    private func persist() {
        let ud = UserDefaults.standard
        ud.set(try? JSONEncoder().encode(current), forKey: "cur")
        ud.set(try? JSONEncoder().encode(history), forKey: "hist")
    }
    func saveToHistory() {
        if let i = history.firstIndex(where: { $0.id == current.id }) { history[i] = current }
        else { history.insert(current, at: 0) }
    }
    /// آخر تقرير لكل سفينة (للتبديل بين السفن الشغالة)
    var activeVessels: [Report] {
        var seen = Set<String>()
        return history.sorted { $0.date > $1.date }
            .filter { !$0.vessel.isEmpty && seen.insert($0.vessel).inserted }
    }
    /// سفينة جديدة: بيحفظ الحالية ويبدأ تقرير فاضي لنفس الشركة
    func newVessel() {
        saveToHistory()
        var r = Report()
        r.company = current.company
        current = r
    }
    func switchTo(_ r: Report) {
        saveToHistory()
        current = r
    }
    /// إضافة سيارة بوزنها: بتزود العدّاد ووزن اليوم أوتوماتيك
    func addTruck(weight: Double) {
        var l = current.log ?? []
        l.append(TruckEntry(weight: weight))
        current.log = l
        current.trucks += 1
        current.todayQty += weight
    }
    func removeTruck(at offsets: IndexSet) {
        var l = current.log ?? []
        for i in offsets {
            current.trucks = max(0, current.trucks - 1)
            current.todayQty = max(0, current.todayQty - l[i].weight)
        }
        l.remove(atOffsets: offsets)
        current.log = l
    }
    /// يوم جديد لنفس السفينة: الإجمالي حتى الآن بيتحول لـ "الوزن السابق"
    func nextDay() {
        saveToHistory()
        var r = Report()
        r.company = current.company
        r.vessel = current.vessel
        r.winches = current.winches
        r.totalQty = current.totalQty
        r.previousQty = current.cumulative
        current = r
    }
}

// MARK: - WhatsApp
func normalizedPhone(_ raw: String) -> String {
    var d = raw.filter(\.isNumber)
    if d.hasPrefix("00") { d.removeFirst(2) }
    else if d.hasPrefix("0") { d = "20" + d.dropFirst() }   // مصر
    return d
}
func openWhatsApp(text: String, phone: String) {
    let p = normalizedPhone(phone)
    var c = URLComponents(string: p.isEmpty ? "whatsapp://send" : "https://wa.me/\(p)")!
    c.queryItems = [URLQueryItem(name: "text", value: text)]
    if let url = c.url { UIApplication.shared.open(url) }
}

// MARK: - PDF
// MARK: - اللوجو (مرسوم بالكود، من غير صور)
struct LogoMark: View {
    let gold = Color(red: 0.85, green: 0.62, blue: 0.10)
    let navy = Color(red: 0.04, green: 0.12, blue: 0.30)

    func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ c: Color) -> some View {
        Rectangle().fill(c).frame(width: w, height: h).position(x: x + w / 2, y: y + h / 2)
    }

    var body: some View {
        ZStack {
            // التاج
            Path { p in
                p.move(to: CGPoint(x: 65, y: 30)); p.addLine(to: CGPoint(x: 72, y: 10))
                p.addLine(to: CGPoint(x: 86, y: 22)); p.addLine(to: CGPoint(x: 100, y: 4))
                p.addLine(to: CGPoint(x: 114, y: 22)); p.addLine(to: CGPoint(x: 128, y: 10))
                p.addLine(to: CGPoint(x: 135, y: 30)); p.closeSubpath()
            }.fill(gold)
            box(65, 30, 70, 6, gold)
            // الحاويات
            box(45, 62, 16, 18, .red)
            box(61, 62, 16, 18, .orange)
            box(77, 62, 16, 18, .teal)
            box(53, 46, 16, 16, .orange)
            box(69, 46, 16, 16, .red)
            // بيت القيادة والمدخنة
            Rectangle().fill(.white).overlay(Rectangle().stroke(navy, lineWidth: 2))
                .frame(width: 28, height: 28).position(x: 134, y: 66)
            Rectangle().fill(.white).overlay(Rectangle().stroke(navy, lineWidth: 2))
                .frame(width: 12, height: 14).position(x: 134, y: 45)
            box(131, 31, 6, 7, .red)
            // الهيكل
            Path { p in
                p.move(to: CGPoint(x: 30, y: 80)); p.addLine(to: CGPoint(x: 170, y: 80))
                p.addLine(to: CGPoint(x: 158, y: 100)); p.addLine(to: CGPoint(x: 42, y: 100))
                p.closeSubpath()
            }.fill(navy)
            // الموج
            Path { p in
                p.move(to: CGPoint(x: 25, y: 108))
                for i in 0..<7 {
                    let x = 25 + CGFloat(i) * 21
                    p.addQuadCurve(to: CGPoint(x: x + 21, y: 108),
                                   control: CGPoint(x: x + 10.5, y: i % 2 == 0 ? 100 : 116))
                }
            }.stroke(gold, style: StrokeStyle(lineWidth: 3, lineCap: .round))
        }
        .frame(width: 200, height: 120)
    }
}

struct ReportPDFView: View {
    let r: Report

    func row(_ k: String, _ v: String, highlight: Bool = false) -> some View {
        HStack {
            Text(k).font(.system(size: 16))
            Spacer()
            Text(v).font(.system(size: 18, weight: .bold))
        }
        .padding(.vertical, 10).padding(.horizontal, 14)
        .background(highlight ? Color.red.opacity(0.12) : Color.gray.opacity(0.08))
        .cornerRadius(8)
    }

    var body: some View {
        VStack(spacing: 10) {
            VStack(spacing: 6) {
                LogoMark().scaleEffect(0.6).frame(width: 120, height: 72)
                Text(r.company).font(.system(size: 28, weight: .bold))
                Text("تقرير يومي - \(r.vessel)").font(.system(size: 20))
                Text(dateStr(r.date)).font(.system(size: 15)).foregroundColor(.gray)
            }
            .frame(maxWidth: .infinity).padding(18)
            .background(Color.blue.opacity(0.12)).cornerRadius(12)

            row("بداية العمل", timeStr(r.start))
            row("انتهاء العمل", timeStr(r.end))
            row("عدد الونش", "\(r.winches)")
            row("إجمالي عدد سيارات اليوم", "\(r.trucks)")
            row("إجمالي عدد بيج بجز", "\(r.bags)")
            row("إجمالي كمية السفينة", "\(fmt(r.totalQty)) طن")
            row("وزن الأيام السابقة", "\(fmt(r.previousQty)) طن")
            row("وزن اليوم", "\(fmt(r.todayQty)) طن")
            row("إجمالي الوزن حتى الآن", "\(fmt(r.cumulative)) طن")
            row("متبقي على انتهاء السفينة", "\(fmt(r.remaining)) طن", highlight: true)

            Spacer()
            Text("تطوير: \(devName) • \(devPhone)")
                .font(.system(size: 12)).foregroundColor(.gray)
        }
        .padding(30)
        .frame(width: 595, height: 842)
        .foregroundColor(.black)
        .background(Color.white)
        .environment(\.colorScheme, .light)
        .environment(\.layoutDirection, .rightToLeft)
    }
}

/// صفحة جدول السيارات في الـ PDF (18 سيارة في الصفحة)
struct TruckLogPDFView: View {
    let r: Report
    let entries: [TruckEntry]
    let offset: Int

    var body: some View {
        VStack(spacing: 6) {
            Text("سجل السيارات - \(r.vessel) - \(dateStr(r.date))")
                .font(.system(size: 20, weight: .bold)).padding(.bottom, 8)
            HStack {
                Text("#").frame(width: 40)
                Text("الوقت")
                Spacer()
                Text("الوزن (طن)")
            }
            .font(.system(size: 14, weight: .bold)).padding(8)
            .background(Color.blue.opacity(0.12)).cornerRadius(6)
            ForEach(Array(entries.enumerated()), id: \.element.id) { i, e in
                HStack {
                    Text("\(offset + i + 1)").frame(width: 40)
                    Text(timeStr(e.time))
                    Spacer()
                    Text(fmt(e.weight))
                }
                .font(.system(size: 14)).padding(.vertical, 5).padding(.horizontal, 8)
                .background(i % 2 == 0 ? Color.gray.opacity(0.08) : Color.clear)
            }
            Spacer()
            Text("تطوير: \(devName) • \(devPhone)")
                .font(.system(size: 12)).foregroundColor(.gray)
        }
        .padding(30)
        .frame(width: 595, height: 842)
        .foregroundColor(.black)
        .background(Color.white)
        .environment(\.colorScheme, .light)
        .environment(\.layoutDirection, .rightToLeft)
    }
}

@MainActor
func makePDF(_ r: Report) -> URL? {
    let name = "Report_\(r.vessel.replacingOccurrences(of: " ", with: "_"))_\(dateStr(r.date).replacingOccurrences(of: "/", with: "-")).pdf"
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
    var box = CGRect(x: 0, y: 0, width: 595, height: 842)
    guard let ctx = CGContext(url as CFURL, mediaBox: &box, nil) else { return nil }

    var pages: [AnyView] = [AnyView(ReportPDFView(r: r))]
    let log = r.log ?? []
    var i = 0
    while i < log.count {
        let chunk = Array(log[i..<min(i + 18, log.count)])
        pages.append(AnyView(TruckLogPDFView(r: r, entries: chunk, offset: i)))
        i += 18
    }
    for page in pages {
        ImageRenderer(content: page).render { _, draw in
            ctx.beginPDFPage(nil)
            draw(ctx)
            ctx.endPDFPage()
        }
    }
    ctx.closePDF()
    return url
}

/// تصدير كل التقارير في ملف CSV بيفتح في Excel بالعربي
func makeCSV(_ rs: [Report]) -> URL? {
    var out = "\u{FEFF}التاريخ,السفينة,بداية العمل,انتهاء العمل,الونش,السيارات,بيج بجز,إجمالي الكمية,وزن اليوم,حتى الآن,المتبقي\n"
    for r in rs {
        let cols = [dateStr(r.date), r.vessel.replacingOccurrences(of: ",", with: " "),
                    timeStr(r.start), timeStr(r.end), "\(r.winches)", "\(r.trucks)", "\(r.bags)",
                    fmt(r.totalQty), fmt(r.todayQty), fmt(r.cumulative), fmt(r.remaining)]
        out += cols.joined(separator: ",") + "\n"
    }
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("Reports.csv")
    do { try out.write(to: url, atomically: true, encoding: .utf8); return url } catch { return nil }
}

struct ShareItem: Identifiable { let id = UUID(); let url: URL }
struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}

// MARK: - UI
struct CounterCard: View {
    let title: String
    let icon: String
    @Binding var value: Int
    var bigStep = 5

    var body: some View {
        VStack(spacing: 10) {
            Label(title, systemImage: icon).font(.headline)
            Text("\(value)")
                .font(.system(size: 60, weight: .bold, design: .rounded))
                .monospacedDigit()
            HStack(spacing: 10) {
                Button { value = max(0, value - 1); tick() } label: { Text("−1").frame(maxWidth: .infinity) }
                    .buttonStyle(.bordered).tint(.red)
                Button { value += 1; tick() } label: { Text("+1").font(.title2.bold()).frame(maxWidth: .infinity) }
                    .buttonStyle(.borderedProminent)
                Button { value += bigStep; tick() } label: { Text("+\(bigStep)").frame(maxWidth: .infinity) }
                    .buttonStyle(.bordered)
            }
            .controlSize(.large)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
    }
    func tick() { UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
}

struct EntryView: View {
    @EnvironmentObject var s: Store
    @AppStorage("waPhone") private var waPhone = ""
    @State private var share: ShareItem?
    @State private var truckWeight: Double = 0

    func numField(_ title: String, _ v: Binding<Double>) -> some View {
        HStack {
            Text(title)
            Spacer()
            TextField("0", value: v, format: .number)
                .keyboardType(.decimalPad)
                .frame(width: 110)
            Text("طن").foregroundStyle(.secondary)
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("بيانات السفينة") {
                    TextField("اسم الشركة", text: $s.current.company)
                    TextField("اسم السفينة", text: $s.current.vessel)
                    DatePicker("التاريخ", selection: $s.current.date, displayedComponents: .date)
                    DatePicker("بداية العمل", selection: $s.current.start, displayedComponents: .hourAndMinute)
                    DatePicker("انتهاء العمل", selection: $s.current.end, displayedComponents: .hourAndMinute)
                    Stepper("عدد الونش: \(s.current.winches)", value: $s.current.winches, in: 0...10)
                }

                Section("العد والحصر") {
                    CounterCard(title: "سيارات اليوم", icon: "car.fill", value: $s.current.trucks, bigStep: 5)
                    CounterCard(title: "بيج بجز", icon: "bag.fill", value: $s.current.bags, bigStep: 10)
                }

                Section("سجل السيارات (وقت ووزن كل سيارة)") {
                    numField("وزن السيارة", $truckWeight)
                    Button {
                        s.addTruck(weight: truckWeight)
                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    } label: { Label("إضافة سيارة", systemImage: "plus.circle.fill") }
                    ForEach(Array((s.current.log ?? []).enumerated()), id: \.element.id) { i, e in
                        HStack {
                            Text("\(i + 1)").foregroundStyle(.secondary)
                            Text(timeStr(e.time))
                            Spacer()
                            Text("\(fmt(e.weight)) طن").bold()
                        }
                    }
                    .onDelete { s.removeTruck(at: $0) }
                }

                Section("الأوزان") {
                    numField("إجمالي كمية السفينة", $s.current.totalQty)
                    numField("وزن الأيام السابقة", $s.current.previousQty)
                    numField("وزن اليوم", $s.current.todayQty)
                    LabeledContent("إجمالي حتى الآن", value: "\(fmt(s.current.cumulative)) طن")
                    LabeledContent("متبقي على انتهاء السفينة", value: "\(fmt(s.current.remaining)) طن")
                        .foregroundStyle(.red)
                }

                Section("الإرسال والتقارير") {
                    TextField("رقم واتساب المستلم (اختياري)", text: $waPhone)
                        .keyboardType(.phonePad)
                    Button {
                        s.saveToHistory()
                        openWhatsApp(text: s.current.whatsappText, phone: waPhone)
                    } label: { Label("إرسال التقرير نص على واتساب", systemImage: "paperplane.fill") }

                    Button {
                        s.saveToHistory()
                        if let u = makePDF(s.current) { share = ShareItem(url: u) }
                    } label: { Label("عمل PDF ومشاركته (اختار واتساب)", systemImage: "doc.richtext") }

                    Button { s.saveToHistory() } label: { Label("حفظ في السجل", systemImage: "tray.and.arrow.down") }

                    Button(role: .destructive) { s.nextDay() } label: {
                        Label("بدء يوم جديد لنفس السفينة", systemImage: "arrow.triangle.2.circlepath")
                    }
                    Button { s.newVessel() } label: {
                        Label("سفينة جديدة", systemImage: "plus.rectangle.on.rectangle")
                    }
                }

                Section {
                    Text("تطوير: \(devName)").font(.footnote)
                    Link("اتصال: \(devPhone)", destination: URL(string: "tel:\(devPhone)")!).font(.footnote)
                }
            }
            .navigationTitle(s.current.company)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                Menu {
                    ForEach(s.activeVessels) { r in
                        Button(r.vessel) { s.switchTo(r) }
                    }
                } label: { Label("السفن", systemImage: "ferry") }
                .disabled(s.activeVessels.isEmpty)
            }
            .sheet(item: $share) { ShareSheet(items: [$0.url]) }
        }
    }
}

struct HistoryView: View {
    @EnvironmentObject var s: Store
    @Binding var tab: Int
    @State private var share: ShareItem?

    var body: some View {
        NavigationStack {
            List {
                ForEach(s.history) { r in
                    Button { s.current = r; tab = 0 } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(r.vessel.isEmpty ? "بدون اسم" : r.vessel).bold()
                            Text("\(dateStr(r.date)) • \(r.trucks) سيارة • \(fmt(r.todayQty)) طن")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .foregroundStyle(.primary)
                }
                .onDelete { s.history.remove(atOffsets: $0) }
            }
            .navigationTitle("السجل")
            .toolbar {
                Button {
                    if let u = makeCSV(s.history) { share = ShareItem(url: u) }
                } label: { Label("تصدير Excel", systemImage: "square.and.arrow.up") }
                .disabled(s.history.isEmpty)
            }
            .sheet(item: $share) { ShareSheet(items: [$0.url]) }
        }
    }
}

struct RootView: View {
    @StateObject private var s = Store()
    @State private var tab = 0

    var body: some View {
        TabView(selection: $tab) {
            EntryView().tabItem { Label("اليوم", systemImage: "square.and.pencil") }.tag(0)
            HistoryView(tab: $tab).tabItem { Label("السجل", systemImage: "clock") }.tag(1)
        }
        .environmentObject(s)
        .environment(\.layoutDirection, .rightToLeft)
    }
}

@main
struct AlAmiraTallyApp: App {
    var body: some Scene { WindowGroup { RootView() } }
}
