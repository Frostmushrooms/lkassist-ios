import SwiftUI

// ---------------------------------------------------------------------------
// 保养预约「预约时间」选择器 —— 安卓 1.1.17/1.1.21 ServiceBookingPicker.kt
// BookingTimePickerDialog 的 iOS 移植（官方领克售后 H5 select-date 页同款：月历 + 时段网格）。
//
// 数据接口（与安卓 H5ServiceApi 同一官方网关）：
// - H5ServiceApi.appointmentDays：月内可约日（下标=日-1，含 appointmentStatus/scope/discount/appointmentDate）；
// - H5ServiceApi.dealerTimeSections：某天时段（periodStartPoint/periodText/isAppoint/totalCapacity/laveCapacity/discount/periodEndPoint）。
//
// 呈现方式：本视图是独立 View（由调用方用 .sheet 呈现），不自行弹层；
// 左上角「‹」即取消入口（点按调 onClose）。
// ---------------------------------------------------------------------------

// MARK: - 私有数据模型（全部 Booking 前缀，避免与工程其他类型冲突）

/// 月历日格 —— 与安卓 1.1.17 BookingDayCell 同款
private struct BookingDayCell: Identifiable {
    var id: String { date }
    let day: Int          // 日
    let date: String      // yyyy-MM-dd
    let available: Bool   // appointmentStatus 宽松真值
    let discount: Bool    // scope 与 discount 均为真（与官方同款判定）
    let past: Bool        // 早于今天
    let today: Bool       // 是今天
}

/// 时段格 —— 与安卓 1.1.17 BookingSlotCell 同款
private struct BookingSlotCell: Identifiable {
    var id: String { periodText }
    let periodText: String // 时段文本（HH:mm，取 periodStartPoint 末 5 位）
    let available: Bool    // isAppoint 宽松真值（满员/不可约置灰）
    let total: Int         // totalCapacity
    let left: Int          // laveCapacity（注意：官方接口拼写就是 lave）
    let discount: Bool     // discount
    let rawStart: String   // periodStartPoint 原串
    let rawEnd: String     // periodEndPoint 原串（调用方放进 maintainEndAt；缺失为空串）
}

// MARK: - 私有颜色与工具（与安卓 1.1.17 同色/同语义）

/// 私有颜色令牌 —— 与安卓 ServiceBookingPicker.kt / Theme.kt 同色
private enum BookingPalette {
    /// 官方「惠」角标品红色（安卓 BookingPunch = Color(0xFFE4408F)）
    static let punch = Color(hex: 0xE4408F)

    /// 置灰文字色（与安卓 Theme.kt AppColor.Disabled 同色：
    /// snowL 0xC8D5E2 / snowD 0x343D4A / ink 0x343D4A / glacierL 0xC6D4E2 / glacierD 0x343D4A；
    /// iOS 工程 Theme.swift 暂无 disabled 令牌，此处做私有等价实现）
    static var disabled: Color {
        switch AppTheme.style {
        case "ink": return Color(hex: 0x343D4A)
        case "glacier": return Color(hex: AppTheme.isDark ? 0x343D4A : 0xC6D4E2)
        default: return Color(hex: AppTheme.isDark ? 0x343D4A : 0xC8D5E2)
        }
    }
}

/// JSON 宽松真值 —— 与安卓 1.1.17 H5ServiceApi.jsonTruthy 同款：
/// 数字非 0、字符串非空且非 "0"/"false" 视为真；null/NSNull 为假。
private func bookingTruthy(_ o: Any?) -> Bool {
    guard let o = o, !(o is NSNull) else { return false }
    if let s = o as? String { return !s.isEmpty && s != "0" && s != "false" }
    if let n = o as? NSNumber {
        // JSONSerialization 的 Bool 以 NSNumber(objCType "c") 表示，与数字类型区分，避免 0/1 误判
        if String(cString: n.objCType) == "c" { return n.boolValue }
        return n.intValue != 0
    }
    return true
}

/// 与安卓 JSONObject.optInt 同款：数字取值、解析失败默认 0
private func bookingInt(_ o: Any?) -> Int {
    if let n = o as? NSNumber { return n.intValue }
    if let s = o as? String { return Int(s) ?? 0 }
    return 0
}

/// 请求被取消（快速切月/页面关闭）不视为失败 —— 与安卓 LaunchedEffect 随组合取消协程等价
private func bookingIsCancelled(_ error: Error) -> Bool {
    if error is CancellationError { return true }
    if let e = error as? URLError { return e.code == .cancelled }
    let ns = error as NSError
    return ns.domain == NSURLErrorDomain && ns.code == NSURLErrorCancelled
}

/// 两位补零（等价安卓 String.format 的 %02d；%04d 场景年份恒为 4 位，直接拼接）
private func bookingPad2(_ n: Int) -> String {
    n < 10 ? "0\(n)" : "\(n)"
}

// MARK: - 加载触发键（.task(id:) 依赖；对应安卓 LaunchedEffect 的 effect key）

/// 月历加载键：年/月/重试计数/门店码（安卓同款 LaunchedEffect(year, month, reloadTick, dealerCode)）
private struct BookingDayLoadKey: Equatable {
    let year: Int
    let month: Int
    let reload: Int
    let dealer: String
}

/// 时段加载键：日期/重试计数/门店码（安卓同款 LaunchedEffect(selDate, reloadTick, dealerCode)）
private struct BookingSlotLoadKey: Equatable {
    let date: String
    let reload: Int
    let dealer: String
}

// MARK: - 主视图

/// 保养预约「预约时间」选择器 —— 入口视图（由调用方用 .sheet 呈现）。
///
/// - Parameters:
///   - dealerCode: 服务门店编码
///   - initial: 当前已选时间 "yyyy-MM-dd HH:mm"，可为空
///   - onClose: 取消（顶栏「‹」触发）
///   - onConfirm: (开始时间, 结束时间)。开始时间为所选时段的 periodStartPoint 原串
///     （缺失时退化为「日期 + 时段」）；结束时间为 periodEndPoint 原串，缺失传空字符串
///     （调用方会放进 maintainEndAt）。
struct BookingTimePickerSheet: View {
    let dealerCode: String
    let initial: String
    let onClose: () -> Void
    let onConfirm: (String, String) -> Void

    // 初始解析结果（与安卓同款：initial 前 10 位为日期，第 11-16 位为时间）
    private let initDate: String
    private let initTime: String
    private let todayYmd: String
    private let todayYear: Int
    private let todayMonth: Int

    @State private var year: Int
    @State private var month: Int
    @State private var reloadTick = 0
    @State private var dayCells: [BookingDayCell]? = nil
    @State private var dayLoading = true
    @State private var dayError: String? = nil
    @State private var selDate: String? = nil
    @State private var slotCells: [BookingSlotCell]? = nil
    @State private var slotLoading = false
    @State private var slotError: String? = nil
    @State private var selSlot: String? = nil
    @State private var confirmHint = "" // iOS 增强：未选时间直接点「确认」时给文字提示（安卓以按钮置灰表现）

    init(dealerCode: String, initial: String, onClose: @escaping () -> Void, onConfirm: @escaping (String, String) -> Void) {
        self.dealerCode = dealerCode
        self.initial = initial
        self.onClose = onClose
        self.onConfirm = onConfirm

        // 今天（上海时区，与安卓 TimeZone.getTimeZone("Asia/Shanghai") 同款）
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        let now = Date()
        let todayComps = cal.dateComponents([.year, .month], from: now)
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.timeZone = cal.timeZone
        self.todayYmd = fmt.string(from: now)
        self.todayYear = todayComps.year ?? 1970
        self.todayMonth = todayComps.month ?? 1

        // initial 解析（与安卓同款：take(10) 取日期；length>=16 时 substring(11,16) 取时间）
        let d = String(initial.prefix(10))
        self.initDate = d
        self.initTime = initial.count >= 16 ? String(initial.dropFirst(11).prefix(5)) : ""

        // 初始月份：取 initial，解析失败回落今天（安卓 runCatching { }.getOrDefault(today) 同款）
        let parts = d.split(separator: "-")
        let initYear = parts.count == 3 ? Int(String(parts[0])) : nil
        let initMonth = parts.count == 3 ? Int(String(parts[1])) : nil
        _year = State(initialValue: initYear ?? todayComps.year ?? 1970)
        _month = State(initialValue: initMonth ?? todayComps.month ?? 1)
        // 初始选中日期 = initial 的日期（安卓 selDate = initDate 同款；空串视为未选）
        _selDate = State(initialValue: d.isEmpty ? nil : d)
    }

    // MARK: body

    var body: some View {
        VStack(spacing: 0) {
            bookingTopBar
            bookingMonthBar
            Spacer().frame(height: 8)
            bookingWeekdayHeader
            Spacer().frame(height: 6)
            // 滚动区：月历 + 时段网格 + 官方说明（安卓同款：weight(1f) + verticalScroll）
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    bookingCalendarSection
                        .padding(.horizontal, 10)
                    Spacer().frame(height: 10)
                    bookingSlotSection
                        .padding(.horizontal, 10)
                    Spacer().frame(height: 6)
                    bookingFootnotes
                        .padding(.horizontal, 10)
                    Spacer().frame(height: 12)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            bookingConfirmBar
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(AppColor.bg.ignoresSafeArea())
        // 月历加载（安卓同款 LaunchedEffect(year, month, reloadTick, dealerCode)）
        .task(id: bookingDayLoadKey) {
            await bookingLoadDays(year: bookingDayLoadKey.year, month: bookingDayLoadKey.month)
        }
        // 时段加载（安卓同款 LaunchedEffect(selDate, reloadTick, dealerCode)）
        .task(id: bookingSlotLoadKey) {
            await bookingLoadSlots(date: bookingSlotLoadKey.date)
        }
    }

    private var bookingDayLoadKey: BookingDayLoadKey {
        BookingDayLoadKey(year: year, month: month, reload: reloadTick, dealer: dealerCode)
    }

    private var bookingSlotLoadKey: BookingSlotLoadKey {
        BookingSlotLoadKey(date: selDate ?? "", reload: reloadTick, dealer: dealerCode)
    }

    // MARK: 顶栏 / 月份切换 / 星期表头（与安卓 1.1.17 官方同款）

    /// 顶栏：「‹」取消按钮 + 「预约时间」标题（安卓 Dialog 顶栏同款；「‹」即本视图的取消入口 → onClose）
    private var bookingTopBar: some View {
        HStack(spacing: 10) {
            Button(action: onClose) {
                Text("‹")
                    .font(.system(size: 20))
                    .foregroundColor(AppColor.ink)
                    .frame(width: 34, height: 34)
                    .background(AppColor.card)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(AppColor.border, lineWidth: 1)
                    )
            }
            .buttonStyle(PlainButtonStyle())
            .accessibilityLabel("取消")
            Text("预约时间")
                .font(.system(size: 16, weight: .heavy))
                .foregroundColor(AppColor.ink)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    /// 月份切换：‹ 上一月 / › 下一月（安卓同款：12↔1 跨年进位，不做月份范围限制）
    private var bookingMonthBar: some View {
        HStack(spacing: 0) {
            Button(action: bookingPrevMonth) {
                Text("‹")
                    .font(.system(size: 16))
                    .foregroundColor(AppColor.text2)
                    .frame(width: 30, height: 30)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PlainButtonStyle())
            Text("\(year) 年 \(month) 月")
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(AppColor.ink)
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.center)
            Button(action: bookingNextMonth) {
                Text("›")
                    .font(.system(size: 16))
                    .foregroundColor(AppColor.text2)
                    .frame(width: 30, height: 30)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PlainButtonStyle())
        }
        .padding(.horizontal, 14)
    }

    private func bookingPrevMonth() {
        // 安卓同款：month==1 时回退到上一年 12 月，否则 month-1
        if month == 1 { month = 12; year -= 1 } else { month -= 1 }
        confirmHint = ""
    }

    private func bookingNextMonth() {
        // 安卓同款：month==12 时进到下一年 1 月，否则 month+1
        if month == 12 { month = 1; year += 1 } else { month += 1 }
        confirmHint = ""
    }

    /// 星期表头：周一开头（安卓同款）
    private var bookingWeekdayHeader: some View {
        HStack(spacing: 0) {
            ForEach(["周一", "周二", "周三", "周四", "周五", "周六", "周日"], id: \.self) { w in
                Text(w)
                    .font(.system(size: 11))
                    .foregroundColor(AppColor.sub)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, 10)
    }

    // MARK: 月历

    @ViewBuilder private var bookingCalendarSection: some View {
        if dayLoading {
            // 加载骨架（安卓同款：品牌色圆形进度，最小高度 180）
            ZStack {
                ProgressView()
                    .progressViewStyle(CircularProgressViewStyle(tint: AppColor.brand))
            }
            .frame(maxWidth: .infinity, minHeight: 180)
        } else if let err = dayError {
            // 失败：显示原因 + 重试（安卓同款：橙色文字 + 「重新读取」按钮）
            VStack(alignment: .leading, spacing: 8) {
                Text(err)
                    .font(.system(size: 11.5))
                    .foregroundColor(AppColor.orange)
                    .lineSpacing(4)
                SoftButton(title: "重新读取", action: { reloadTick += 1 }, bg: AppColor.brandSoft, fg: AppColor.brand, height: 36)
            }
        } else {
            bookingDayGrid()
        }
    }

    /// 月历网格 —— 与安卓 1.1.17 官方同款：周一开头、每行 7 天、格高 44、内格 38；
    /// 保留 1.1.21 越界闪退修复的等价清晰逻辑：越界格（首日偏移与末尾空位）一律按空白占位。
    private func bookingDayGrid() -> some View {
        let cells = dayCells ?? []
        let lead = bookingLead()
        let rows = (lead + cells.count + 6) / 7
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 7), spacing: 6) {
            ForEach(0..<rows * 7, id: \.self) { idx in
                if idx < lead || idx - lead >= cells.count {
                    // 越界格 → 空白占位（iOS 数组天然安全，仍保持 1.1.21 修复的等价清晰逻辑）
                    Color.clear.frame(height: 44)
                } else {
                    bookingDayCellView(cells[idx - lead])
                }
            }
        }
    }

    /// 日格：选中=品牌色 / 可约=品牌软色+60% 品牌描边 / 不可约或过期=透明+置灰；
    /// 今天标「今」；有优惠且非过期的日期带品红「惠」角标（与安卓 1.1.17 官方同款）
    private func bookingDayCellView(_ cell: BookingDayCell) -> some View {
        let selected = cell.date == selDate
        let selectable = cell.available && !cell.past
        let fillColor: Color = selected ? AppColor.brand : (selectable ? AppColor.brandSoft : Color.clear)
        let borderColor: Color = (selectable || selected) ? AppColor.brand.opacity(0.6) : Color.clear
        let textColor: Color = selected ? .white : (cell.past || !cell.available ? BookingPalette.disabled : AppColor.ink)
        return Button(action: { selDate = cell.date; confirmHint = "" }) {
            ZStack(alignment: .topTrailing) {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(fillColor)
                    .frame(width: 38, height: 38)
                    .overlay(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .stroke(borderColor, lineWidth: 1)
                    )
                Text(cell.today ? "今" : "\(cell.day)")
                    .font(.system(size: 13, weight: selected ? .heavy : .semibold))
                    .foregroundColor(textColor)
                if cell.discount && !cell.past {
                    Text("惠")
                        .font(.system(size: 8))
                        .foregroundColor(.white)
                        .padding(.horizontal, 3)
                        .padding(.vertical, 1)
                        .background(BookingPalette.punch)
                        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                }
            }
            .frame(height: 44)
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(PlainButtonStyle())
        .disabled(!selectable)
    }

    /// 当月 1 日在网格中的前置偏移列数。
    /// 注意：此处刻意逐字复刻安卓 ServiceBookingPicker.kt 的公式 (DAY_OF_WEEK + 6) % 7，
    /// 保证 iOS 与安卓端（用户已确认的界面）逐像素一致。该公式实际是「周日开头」偏移，
    /// 与「周一开头」表头存在一列错位——这是安卓端现状；如需修正对齐，两端必须一起改。
    /// Swift Calendar.component(.weekday) 与 Java Calendar.DAY_OF_WEEK 编号一致：周日=1 … 周六=7。
    private func bookingLead() -> Int {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        guard let first = cal.date(from: DateComponents(year: year, month: month, day: 1)) else { return 0 }
        let weekday = cal.component(.weekday, from: first) // 1=周日 … 7=周六
        return (weekday + 6) % 7 // 与安卓公式逐字一致（周日=0、周一=1、…、周六=6）
    }

    // MARK: 时段网格

    @ViewBuilder private var bookingSlotSection: some View {
        if selDate == nil {
            // 未选日期（安卓同款提示）
            Text("请先选择可预约日期")
                .font(.system(size: 11.5))
                .foregroundColor(AppColor.sub)
        } else if slotLoading {
            // 加载骨架（安卓同款：品牌色圆形进度，最小高度 120）
            ZStack {
                ProgressView()
                    .progressViewStyle(CircularProgressViewStyle(tint: AppColor.brand))
            }
            .frame(maxWidth: .infinity, minHeight: 120)
        } else if let err = slotError {
            // 失败：显示原因 + 重试（安卓同款）
            VStack(alignment: .leading, spacing: 8) {
                Text(err)
                    .font(.system(size: 11.5))
                    .foregroundColor(AppColor.orange)
                    .lineSpacing(4)
                SoftButton(title: "重新读取", action: { reloadTick += 1 }, bg: AppColor.brandSoft, fg: AppColor.brand, height: 36)
            }
        } else if let slots = slotCells {
            if slots.isEmpty {
                Text("该日期暂无可预约时段")
                    .font(.system(size: 11.5))
                    .foregroundColor(AppColor.sub)
            } else {
                // 每行 3 格（安卓同款 chunked(3)；LazyVGrid 弹性列天然对齐末行宽度）
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                    ForEach(slots) { s in
                        bookingSlotCellView(s)
                    }
                }
            }
        } else {
            Text("该日期暂无可预约时段")
                .font(.system(size: 11.5))
                .foregroundColor(AppColor.sub)
        }
    }

    /// 时段格：选中=品牌色 / 可约=白卡+描边 / 满员置灰（安卓 1.1.17 官方同款）；
    /// 每格显示官方同款「余X/总X」容量（laveCapacity/totalCapacity）；优惠时段带「惠」角标
    private func bookingSlotCellView(_ s: BookingSlotCell) -> some View {
        let selected = s.periodText == selSlot
        let textColor: Color = selected ? .white : (s.available ? AppColor.ink : BookingPalette.disabled)
        let capacityColor: Color = selected ? Color.white.opacity(0.85) : AppColor.sub
        let bgColor: Color = selected ? AppColor.brand : (s.available ? AppColor.card : AppColor.slateBg)
        let borderColor: Color = selected ? AppColor.brand : (s.available ? AppColor.border : Color.clear)
        return Button(action: { selSlot = s.periodText; confirmHint = "" }) {
            ZStack(alignment: .topTrailing) {
                VStack(spacing: 3) {
                    Text(s.periodText)
                        .font(.system(size: 14, weight: .heavy))
                        .foregroundColor(textColor)
                    if s.total > 0 {
                        Text("余\(s.left)/总\(s.total)")
                            .font(.system(size: 10))
                            .foregroundColor(capacityColor)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .padding(.horizontal, 6)
                .background(bgColor)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(borderColor, lineWidth: 1)
                )
                if s.discount {
                    Text("惠")
                        .font(.system(size: 8))
                        .foregroundColor(.white)
                        .padding(.horizontal, 3)
                        .padding(.vertical, 1)
                        .background(BookingPalette.punch)
                        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                }
            }
        }
        .buttonStyle(PlainButtonStyle())
        .disabled(!s.available)
    }

    // MARK: 官方说明与确认

    /// 底部官方两条说明（文字与安卓 ServiceBookingPicker.kt 原文一致）
    private var bookingFootnotes: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("*预约准时到店可享工时优惠，详情请咨询经销商")
                .font(.system(size: 10))
                .foregroundColor(AppColor.sub)
                .lineSpacing(5)
            Text("*预约当天09:00-10:30到店为准时到店")
                .font(.system(size: 10))
                .foregroundColor(AppColor.sub)
                .lineSpacing(5)
        }
    }

    /// 确认就绪：已选日期且已选时段（安卓同款 selSlot != null && selDate != null）
    private var bookingConfirmReady: Bool { selSlot != nil && selDate != nil }

    /// 确认按钮（安卓同款：就绪=品牌色/白字，未就绪=灰底/灰字；iOS 增加未就绪点按文字提示）
    private var bookingConfirmBar: some View {
        VStack(spacing: 6) {
            if !confirmHint.isEmpty {
                Text(confirmHint)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(AppColor.orange)
            }
            Button(action: bookingConfirmTap) {
                Text("确认")
                    .font(.system(size: 14, weight: .heavy))
                    .foregroundColor(bookingConfirmReady ? .white : AppColor.sub)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(bookingConfirmReady ? AppColor.brand : AppColor.slateBg)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(PlainButtonStyle())
        }
        .padding(.horizontal, 14)
        .padding(.top, 4)
        .padding(.bottom, 12)
    }

    private func bookingConfirmTap() {
        guard bookingConfirmReady else {
            // iOS 增强提示（安卓以按钮禁用/置灰表现，这里保持同样置灰外观并给文字提示）
            confirmHint = selDate == nil ? "请先选择可预约日期" : "请先选择可预约时段"
            return
        }
        confirmHint = ""
        let slotText = selSlot
        let dateText = selDate
        guard let slot = slotText, let date = dateText else { return }
        let cell = (slotCells ?? []).first { $0.periodText == slot }
        // 安卓同款：优先用 periodStartPoint 原串作开始时间；原串缺失时退化为「日期 + 时段」；
        // 结束时间传 periodEndPoint 原串（缺失为空字符串，调用方据此决定是否放进 maintainEndAt）
        if let c = cell, !c.rawStart.trimmingCharacters(in: .whitespaces).isEmpty {
            onConfirm(c.rawStart, c.rawEnd)
        } else if cell != nil {
            onConfirm("\(date) \(slot)", "")
        }
    }

    // MARK: 数据加载

    /// 月内可约日 —— 安卓 1.1.17 LaunchedEffect(year, month, reloadTick, dealerCode) 块逐段移植。
    /// 网络在后台执行，状态变更一律经 MainActor.run（工程既有约定，参照 NativeBookingView.submit）。
    private func bookingLoadDays(year: Int, month: Int) async {
        await MainActor.run { dayLoading = true; dayError = nil }
        // 本月天数（上海时区，安卓 getActualMaximum(DAY_OF_MONTH) 同款）
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        let first = cal.date(from: DateComponents(year: year, month: month, day: 1)) ?? Date()
        let daysInMonth = cal.range(of: .day, in: .month, for: first)?.count ?? 31
        do {
            // 月、日不补零（与安卓官方同款："\(year)-\(month)-1" / "\(year)-\(month)-\(dim)"）
            let arr = try await H5ServiceApi.appointmentDays(
                dealerCode: dealerCode, type: 1,
                beginDate: "\(year)-\(month)-1",
                endDate: "\(year)-\(month)-\(daysInMonth)")
            var cells: [BookingDayCell] = []
            cells.reserveCapacity(daysInMonth)
            for i in 0..<daysInMonth {
                // 下标=日-1；数组缺位按 null 处理（安卓 optJSONObject(i) 同款，1.1.21 越界修复的等价清晰逻辑）
                let o: [String: Any]? = i < arr.count ? arr[i] : nil
                let day = i + 1
                let raw = (o?["appointmentDate"] as? String) ?? ""
                let date = raw.trimmingCharacters(in: .whitespaces).isEmpty
                    ? "\(year)-\(bookingPad2(month))-\(bookingPad2(day))"
                    : raw
                cells.append(BookingDayCell(
                    day: day,
                    date: date,
                    available: o != nil && bookingTruthy(o?["appointmentStatus"]),
                    discount: o != nil && bookingTruthy(o?["scope"]) && bookingTruthy(o?["discount"]),
                    past: date < todayYmd,
                    today: date == todayYmd))
            }
            await MainActor.run {
                dayCells = cells
                // 当前选中日不在本月可约集合 → 清空选择（安卓同款 cells.none { … } selDate = null）
                if !(cells.contains { $0.date == selDate && $0.available }) { selDate = nil }
            }
        } catch {
            guard !bookingIsCancelled(error) else { return } // 快速切月取消，不计为失败（新一轮加载自会接管状态）
            let msg = error.localizedDescription
            await MainActor.run {
                dayCells = nil
                dayError = msg.isEmpty ? "读取可预约日期失败" : msg
            }
        }
        await MainActor.run { dayLoading = false }
    }

    /// 某天的时段 —— 安卓 1.1.17 LaunchedEffect(selDate, reloadTick, dealerCode) 块逐段移植。
    private func bookingLoadSlots(date: String) async {
        guard !date.isEmpty else {
            // 未选日期：清空时段区（安卓同款 selDate == null 分支；iOS 额外避免用空日期发请求）
            await MainActor.run { slotCells = nil; selSlot = nil }
            return
        }
        await MainActor.run { slotLoading = true; slotError = nil; slotCells = nil; selSlot = nil }
        do {
            let arr = try await H5ServiceApi.dealerTimeSections(dealerCode: dealerCode, type: 1, date: date)
            var cells: [BookingSlotCell] = []
            for o in arr {
                // 安卓同款：periodStartPoint 末 5 位为 "HH:mm"；不足 5 位时用 periodText 字段；仍为空则跳过该格
                let start = (o["periodStartPoint"] as? String) ?? ""
                let period = start.count >= 5 ? String(start.suffix(5)) : ((o["periodText"] as? String) ?? "")
                if period.trimmingCharacters(in: .whitespaces).isEmpty { continue }
                cells.append(BookingSlotCell(
                    periodText: period,
                    available: bookingTruthy(o["isAppoint"]),
                    total: bookingInt(o["totalCapacity"]),
                    left: bookingInt(o["laveCapacity"]), // 注意：官方接口字段拼写就是 laveCapacity
                    discount: bookingTruthy(o["discount"]),
                    rawStart: start,
                    rawEnd: (o["periodEndPoint"] as? String) ?? ""))
            }
            await MainActor.run {
                slotCells = cells
                // 初始时间预选（安卓同款：仅当所选日期 == initial 的日期且该时段可约时，按 initial 的时间预选）
                if date == initDate, !initTime.isEmpty,
                   let pre = cells.first(where: { $0.periodText == initTime && $0.available }) {
                    selSlot = pre.periodText
                }
            }
        } catch {
            guard !bookingIsCancelled(error) else { return } // 取消不计为失败（新一轮加载自会接管状态）
            let msg = error.localizedDescription
            await MainActor.run { slotError = msg.isEmpty ? "读取可预约时段失败" : msg }
        }
        await MainActor.run { slotLoading = false }
    }
}