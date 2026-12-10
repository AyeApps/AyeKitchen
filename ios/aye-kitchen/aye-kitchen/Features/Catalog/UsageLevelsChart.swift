import SwiftUI
import Charts
import KitchenDomain

// MARK: - Datos de la gráfica

/// Una serie de la gráfica: una marca, "Otras marcas" o la fuente a granel.
struct ChartSeries: Identifiable {
    let id: String
    let name: String
    let color: Color
    let isDashed: Bool
}

struct ChartLevel {
    var amount: Decimal
    var isApproximate: Bool
}

/// Un periodo (día, semana o mes) con su uso y su nivel al cierre por serie.
struct ChartPeriod: Identifiable {
    let start: Date
    let axisLabel: String
    let rangeLabel: String
    var uses: [String: Decimal]
    var levels: [String: ChartLevel]

    var id: Date { start }
    var totalUse: Decimal { uses.values.reduce(Decimal(0), +) }
}

// MARK: - Modelo

/// Guarda la granularidad y la selección, pide la serie a las reglas y prepara series y etiquetas.
@Observable
final class UsageLevelsModel {
    static let bulkSeriesId = "bulk"
    static let othersSeriesId = "others"
    static let othersName = String(localized: "Otras marcas")

    let ingredientId: String
    private let store: LocalStore
    private let now: Date

    private(set) var granularity: StockTimelineGranularity = .week
    /// Fecha tocada o arrastrada sobre cualquiera de los dos paneles (estado compartido).
    var selectedDate: Date?
    private(set) var series: [ChartSeries] = []
    private(set) var periods: [ChartPeriod] = []
    private(set) var hasNegativeLevel = false
    private(set) var hasData = false

    init(ingredientId: String, store: LocalStore, now: Date = Date()) {
        self.ingredientId = ingredientId
        self.store = store
        self.now = now
        rebuild()
    }

    var baseUnit: BaseUnit {
        store.data.ingredients.first(where: { $0.id == ingredientId })?.baseUnit ?? .g
    }

    private var ingredientName: String {
        store.data.ingredients.first(where: { $0.id == ingredientId })?.name ?? String(localized: "ingrediente")
    }

    func select(_ newValue: StockTimelineGranularity) {
        guard newValue != granularity else { return }
        granularity = newValue
        selectedDate = nil
        rebuild()
    }

    static func title(for granularity: StockTimelineGranularity) -> String {
        switch granularity {
        case .day: String(localized: "Día")
        case .week: String(localized: "Semana")
        case .month: String(localized: "Mes")
        }
    }

    private var periodCount: Int {
        switch granularity {
        case .day: 14
        case .week: 12
        case .month: 12
        }
    }

    private var rangeDescription: String {
        switch granularity {
        case .day: String(localized: "últimos 14 días")
        case .week: String(localized: "últimas 12 semanas")
        case .month: String(localized: "últimos 12 meses")
        }
    }

    // MARK: Selección

    /// El periodo marcado por el dedo, o nulo si no hay selección.
    var highlighted: ChartPeriod? {
        guard let selectedDate else { return nil }
        return periods.min { abs($0.start.timeIntervalSince(selectedDate)) < abs($1.start.timeIntervalSince(selectedDate)) }
    }

    /// El periodo que muestra la tarjeta: el marcado o, sin selección, el último.
    var shown: ChartPeriod? { highlighted ?? periods.last }

    // MARK: Valores para dibujar

    func levelValue(_ period: ChartPeriod, _ seriesId: String) -> Double {
        let amount = period.levels[seriesId]?.amount ?? 0
        return max(0, NSDecimalNumber(decimal: amount).doubleValue)
    }

    func useValue(_ period: ChartPeriod, _ seriesId: String) -> Double {
        NSDecimalNumber(decimal: period.uses[seriesId] ?? 0).doubleValue
    }

    var levelMax: Double {
        let peak = periods.flatMap { p in series.map { levelValue(p, $0.id) } }.max() ?? 0
        return peak > 0 ? peak * 1.1 : 1
    }

    var useMax: Double {
        let peak = periods.map { p in series.reduce(0.0) { $0 + useValue(p, $1.id) } }.max() ?? 0
        return peak > 0 ? peak * 1.1 : 1
    }

    var xDomain: ClosedRange<Date> {
        guard let first = periods.first?.start, let last = periods.last?.start else {
            return now...now.addingTimeInterval(1)
        }
        return first...max(last, first.addingTimeInterval(1))
    }

    /// Marcas del eje de tiempo, contando desde el periodo más reciente.
    func axisDates(sparse: Bool) -> [Date] {
        let step: Int
        switch granularity {
        case .day: step = sparse ? 4 : 2
        case .week: step = sparse ? 4 : 2
        case .month: step = sparse ? 3 : 2
        }
        return periods.enumerated()
            .filter { (periods.count - 1 - $0.offset) % step == 0 }
            .map(\.element.start)
    }

    func axisLabel(_ date: Date) -> String {
        periods.first(where: { $0.start == date })?.axisLabel ?? ""
    }

    var markerLimitReached: Bool { periods.count > 14 }

    var accessibilityPrefix: String { "\(ingredientName), \(rangeDescription)" }

    func levelSummary() -> String {
        guard let last = periods.last else { return "" }
        let parts = series.map { s -> String in
            "\(s.name) \(UsageText.spokenAmount(last.levels[s.id]?.amount ?? 0, baseUnit: baseUnit))"
        }
        return String(localized: "Nivel de \(accessibilityPrefix). Al cierre del último periodo: \(parts.joined(separator: ", ")).")
    }

    func useSummary() -> String {
        let total = periods.reduce(Decimal(0)) { $0 + $1.totalUse }
        return String(localized: "Uso en pedidos de \(accessibilityPrefix). En total \(UsageText.spokenAmount(total, baseUnit: baseUnit)).")
    }

    // MARK: Construcción

    private func rebuild() {
        let data = store.data
        let timeline = data.stockTimeline(ingredientId: ingredientId, granularity: granularity,
                                          periods: periodCount, now: now)
        hasData = !timeline.sources.isEmpty

        // Series: las primeras cinco marcas con color fijo, el resto en "Otras marcas", la fuente nula al final.
        let brandIds = timeline.sources.compactMap { $0 }
        var built: [ChartSeries] = []
        var seriesIdByBrand: [String: String] = [:]
        for (index, id) in brandIds.enumerated() {
            if index < ChartPalette.slotCount {
                built.append(ChartSeries(id: id, name: UsageText.brandName(id, data: data),
                                         color: ChartPalette.categorical[index], isDashed: false))
                seriesIdByBrand[id] = id
            } else {
                seriesIdByBrand[id] = Self.othersSeriesId
            }
        }
        if brandIds.count > ChartPalette.slotCount {
            built.append(ChartSeries(id: Self.othersSeriesId, name: Self.othersName,
                                     color: Color(.inkMuted), isDashed: true))
        }
        if timeline.sources.contains(where: { $0 == nil }) {
            built.append(ChartSeries(id: Self.bulkSeriesId, name: UsageText.bulkName,
                                     color: Color(.inkSecondary), isDashed: false))
        }
        series = built

        func seriesId(_ presentationId: String?) -> String {
            guard let presentationId else { return Self.bulkSeriesId }
            return seriesIdByBrand[presentationId] ?? Self.othersSeriesId
        }

        let calendar = Self.calendar(for: data.settings.timezone)
        var negative = false
        var result: [ChartPeriod] = []
        for point in timeline.points {
            var uses: [String: Decimal] = [:]
            for use in point.uses { uses[seriesId(use.presentationId), default: 0] += use.quantity }
            var levels: [String: ChartLevel] = [:]
            for level in point.levels {
                let key = seriesId(level.presentationId)
                var current = levels[key] ?? ChartLevel(amount: 0, isApproximate: false)
                current.amount += level.level
                current.isApproximate = current.isApproximate || level.isApproximate
                levels[key] = current
            }
            if levels.values.contains(where: { $0.amount < 0 }) { negative = true }
            result.append(ChartPeriod(
                start: point.start,
                axisLabel: Self.axisText(point.start, granularity: granularity, calendar: calendar),
                rangeLabel: Self.rangeText(point.start, granularity: granularity, calendar: calendar),
                uses: uses,
                levels: levels
            ))
        }
        periods = result
        hasNegativeLevel = negative
    }

    // MARK: Etiquetas de fecha (locale central, zona del negocio)

    private static func calendar(for timezone: String) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: timezone) ?? TimeZone(identifier: "America/Mexico_City") ?? .current
        calendar.locale = KitchenLocale.locale
        return calendar
    }

    private static func format(_ date: Date, template: String, calendar: Calendar) -> String {
        let formatter = DateFormatter()
        formatter.locale = KitchenLocale.locale
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.setLocalizedDateFormatFromTemplate(template)
        return formatter.string(from: date).replacingOccurrences(of: ".", with: "")
    }

    private static func axisText(_ start: Date, granularity: StockTimelineGranularity, calendar: Calendar) -> String {
        switch granularity {
        case .day, .week: format(start, template: "d MMM", calendar: calendar)
        case .month: format(start, template: "MMM", calendar: calendar)
        }
    }

    private static func rangeText(_ start: Date, granularity: StockTimelineGranularity, calendar: Calendar) -> String {
        switch granularity {
        case .day:
            return format(start, template: "d MMM", calendar: calendar)
        case .month:
            return format(start, template: "MMMM", calendar: calendar)
        case .week:
            guard let end = calendar.date(byAdding: .day, value: 6, to: start) else {
                return format(start, template: "d MMM", calendar: calendar)
            }
            let sameMonth = calendar.component(.month, from: start) == calendar.component(.month, from: end)
            let first = sameMonth ? format(start, template: "d", calendar: calendar)
                                  : format(start, template: "d MMM", calendar: calendar)
            return String(localized: "\(first) al \(format(end, template: "d MMM", calendar: calendar))")
        }
    }
}

// MARK: - Vista de la gráfica

/// Gráfica de dos paneles alineados en el tiempo: arriba el nivel por fuente (líneas), abajo el uso en pedidos (columnas).
struct UsageLevelsChart: View {
    @State private var model: UsageLevelsModel
    @State private var showTable = false

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .body) private var panelHeight: CGFloat = 130
    @ScaledMetric(relativeTo: .caption2) private var yLabelWidth: CGFloat = 40

    init(ingredientId: String, store: LocalStore = .shared, now: Date = Date()) {
        _model = State(initialValue: UsageLevelsModel(ingredientId: ingredientId, store: store, now: now))
    }

    private var unit: String { model.baseUnit.symbol }
    private var isLarge: Bool { dynamicTypeSize.isAccessibilitySize }

    var body: some View {
        Group {
            if model.hasData {
                content
            } else {
                ContentUnavailableView(
                    "Todavía no hay datos para la gráfica",
                    systemImage: "chart.xyaxis.line",
                    description: Text("Cuando compres y uses este ingrediente, aquí verás su nivel y su uso.")
                )
                .padding(.vertical, Spacing.lg)
            }
        }
        .frame(maxWidth: .infinity)
        .background(.surfaceCard, in: .rect(cornerRadius: Radius.card))
        .overlay {
            RoundedRectangle(cornerRadius: Radius.card)
                .strokeBorder(.borderLine, lineWidth: 1)
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            Picker("Periodo", selection: Binding(get: { model.granularity }, set: { model.select($0) })) {
                ForEach(StockTimelineGranularity.allCases, id: \.self) { value in
                    Text(UsageLevelsModel.title(for: value)).tag(value)
                }
            }
            .pickerStyle(.segmented)

            if model.series.count >= 2 {
                legend
            }

            if let period = model.shown {
                SelectionCard(model: model, period: period, isLarge: isLarge)
            }

            panelTitle(String(localized: "Nivel (\(unit))"))
            levelChart
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(model.levelSummary())
            if model.hasNegativeLevel {
                Text("Hay periodos con más descuentos que compras; cuenta lo que tienes para cuadrarlo.")
                    .font(.footnote)
                    .foregroundStyle(.inkMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }

            panelTitle(String(localized: "Uso en pedidos (\(unit))"))
            useChart
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(model.useSummary())

            Button {
                showTable.toggle()
            } label: {
                Label(showTable ? String(localized: "Ocultar tabla") : String(localized: "Ver como tabla"),
                      systemImage: showTable ? "chevron.up" : "tablecells")
                    .font(.subheadline.weight(.semibold))
            }
            .buttonStyle(.plain)
            .foregroundStyle(.tint)
            .accessibilityHint(showTable ? String(localized: "Oculta la tabla de datos") : String(localized: "Muestra los mismos datos en una tabla"))

            if showTable {
                UsageLevelsTable(model: model)
            }
        }
        .padding(Spacing.lg)
    }

    private func panelTitle(_ text: String) -> some View {
        Text(text)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.inkPrimary)
            .accessibilityAddTraits(.isHeader)
    }

    // MARK: Leyenda

    private var legend: some View {
        FlowLayout(spacing: Spacing.md, lineSpacing: Spacing.xs) {
            ForEach(model.series) { series in
                HStack(spacing: Spacing.xs) {
                    SeriesSwatch(series: series)
                    Text(series.name)
                        .font(.footnote)
                        .foregroundStyle(.inkSecondary)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Paneles

    private var levelChart: some View {
        Chart {
            ForEach(model.series) { series in
                ForEach(model.periods) { period in
                    LineMark(
                        x: .value("Periodo", period.start),
                        y: .value("Nivel", model.levelValue(period, series.id)),
                        series: .value("Fuente", series.id)
                    )
                    .foregroundStyle(series.color)
                    .lineStyle(StrokeStyle(lineWidth: 2, lineJoin: .round, dash: series.isDashed ? [4, 3] : []))

                    if !model.markerLimitReached {
                        PointMark(
                            x: .value("Periodo", period.start),
                            y: .value("Nivel", model.levelValue(period, series.id))
                        )
                        .symbol(.circle)
                        .symbolSize(121)
                        .foregroundStyle(Color(.surfaceCard))

                        PointMark(
                            x: .value("Periodo", period.start),
                            y: .value("Nivel", model.levelValue(period, series.id))
                        )
                        .symbol(.circle)
                        .symbolSize(64)
                        .foregroundStyle(series.color)
                    }
                }
            }
            if let selected = model.highlighted {
                RuleMark(x: .value("Periodo", selected.start))
                    .foregroundStyle(Color(.inkMuted).opacity(0.6))
                    .lineStyle(StrokeStyle(lineWidth: 1))
            }
        }
        .chartXScale(domain: model.xDomain, range: .plotDimension(padding: Spacing.md))
        .chartYScale(domain: 0...model.levelMax)
        .chartXSelection(value: $model.selectedDate)
        .chartXAxis { timeAxis(showLabels: false) }
        .chartYAxis { valueAxis }
        .chartLegend(.hidden)
        .transaction { $0.animation = nil }
        .frame(height: panelHeight)
    }

    private var useChart: some View {
        Chart {
            ForEach(model.series) { series in
                ForEach(model.periods) { period in
                    BarMark(
                        x: .value("Periodo", period.start),
                        y: .value("Uso", model.useValue(period, series.id)),
                        width: .fixed(barWidth)
                    )
                    .foregroundStyle(series.color)
                    .clipShape(UnevenRoundedRectangle(topLeadingRadius: 4, topTrailingRadius: 4))
                }
            }
            if let selected = model.highlighted {
                RuleMark(x: .value("Periodo", selected.start))
                    .foregroundStyle(Color(.inkMuted).opacity(0.6))
                    .lineStyle(StrokeStyle(lineWidth: 1))
            }
        }
        .chartXScale(domain: model.xDomain, range: .plotDimension(padding: Spacing.md))
        .chartYScale(domain: 0...model.useMax)
        .chartXSelection(value: $model.selectedDate)
        .chartXAxis { timeAxis(showLabels: true) }
        .chartYAxis { valueAxis }
        .chartLegend(.hidden)
        .transaction { $0.animation = nil }
        .frame(height: panelHeight)
    }

    private var barWidth: CGFloat {
        model.granularity == .day ? 12 : 14
    }

    @AxisContentBuilder
    private func timeAxis(showLabels: Bool) -> some AxisContent {
        AxisMarks(values: model.axisDates(sparse: isLarge)) { value in
            AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                .foregroundStyle(Color(.borderLine).opacity(0.5))
            if showLabels, let date = value.as(Date.self) {
                AxisValueLabel(anchor: .top) {
                    Text(model.axisLabel(date))
                        .font(.caption2)
                        .foregroundStyle(.inkMuted)
                }
            }
        }
    }

    private var valueAxis: some AxisContent {
        AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { value in
            AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                .foregroundStyle(Color(.borderLine).opacity(0.5))
            AxisValueLabel {
                if let number = value.as(Double.self) {
                    Text(Self.axisNumber(number))
                        .font(.caption2)
                        .monospacedDigit()
                        .foregroundStyle(.inkMuted)
                        .frame(width: yLabelWidth, alignment: .trailing)
                }
            }
        }
    }

    /// Número corto para el eje Y ("850", "1.5 k").
    private static func axisNumber(_ value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.locale = KitchenLocale.locale
        formatter.maximumFractionDigits = 1
        if abs(value) >= 1000 {
            return (formatter.string(from: NSNumber(value: value / 1000)) ?? "") + " k"
        }
        return formatter.string(from: NSNumber(value: value)) ?? ""
    }
}

// MARK: - Piezas

/// Muestra del color de una serie (punto; con línea punteada si la serie lo es).
private struct SeriesSwatch: View {
    let series: ChartSeries

    var body: some View {
        if series.isDashed {
            Capsule()
                .fill(series.color)
                .frame(width: 14, height: 4)
                .mask {
                    HStack(spacing: 2) {
                        Rectangle().frame(width: 4)
                        Rectangle().frame(width: 4)
                        Rectangle().frame(width: 4)
                    }
                }
                .frame(width: 16, height: 10)
                .accessibilityHidden(true)
        } else {
            Circle()
                .fill(series.color)
                .frame(width: 10, height: 10)
                .accessibilityHidden(true)
        }
    }
}

/// Tarjeta con las cifras del periodo marcado (o del último).
private struct SelectionCard: View {
    let model: UsageLevelsModel
    let period: ChartPeriod
    let isLarge: Bool

    var body: some View {
        let unit = model.baseUnit
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text(period.rangeLabel)
                .font(.headline)
                .foregroundStyle(.inkPrimary)
            Text("Uso total: \(UsageText.amount(period.totalUse, baseUnit: unit))")
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(.inkPrimary)

            ForEach(model.series) { series in
                row(series, unit: unit)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Spacing.md)
        .background(.canvasBackground, in: .rect(cornerRadius: Radius.control))
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func row(_ series: ChartSeries, unit: BaseUnit) -> some View {
        let level = period.levels[series.id]
        let levelAmount = UsageText.amount(level?.amount ?? 0, baseUnit: unit)
        let levelText = (level?.isApproximate ?? false) ? String(localized: "\(levelAmount) aprox.") : levelAmount
        let useText = UsageText.amount(period.uses[series.id] ?? 0, baseUnit: unit)

        HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
            SeriesSwatch(series: series)
            if isLarge {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(series.name).font(.footnote.weight(.semibold)).foregroundStyle(.inkPrimary)
                    Text("Nivel: \(levelText)").font(.footnote).monospacedDigit().foregroundStyle(.inkSecondary)
                    Text("Uso: \(useText)").font(.footnote).monospacedDigit().foregroundStyle(.inkSecondary)
                }
            } else {
                Text(series.name)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.inkPrimary)
                Spacer(minLength: Spacing.sm)
                VStack(alignment: .trailing, spacing: Spacing.xs) {
                    Text("Nivel \(levelText)").font(.footnote).monospacedDigit().foregroundStyle(.inkSecondary)
                    Text("Uso \(useText)").font(.footnote).monospacedDigit().foregroundStyle(.inkSecondary)
                }
            }
        }
    }
}

/// La misma información de la gráfica, por periodo, en forma de tabla.
private struct UsageLevelsTable: View {
    let model: UsageLevelsModel

    var body: some View {
        let unit = model.baseUnit
        ScrollView(.horizontal, showsIndicators: true) {
            Grid(alignment: .leading, horizontalSpacing: Spacing.lg, verticalSpacing: Spacing.sm) {
                GridRow {
                    header(String(localized: "Periodo"))
                    header(String(localized: "Uso total"))
                    ForEach(model.series) { series in
                        header(String(localized: "\(series.name): nivel"))
                        header(String(localized: "\(series.name): uso"))
                    }
                }
                Divider()
                ForEach(model.periods.reversed()) { period in
                    GridRow {
                        cell(period.rangeLabel, strong: true)
                        cell(UsageText.amount(period.totalUse, baseUnit: unit))
                        ForEach(model.series) { series in
                            let level = period.levels[series.id]
                            let levelAmount = UsageText.amount(level?.amount ?? 0, baseUnit: unit)
                            cell((level?.isApproximate ?? false) ? String(localized: "\(levelAmount) aprox.") : levelAmount)
                            cell(UsageText.amount(period.uses[series.id] ?? 0, baseUnit: unit))
                        }
                    }
                }
            }
            .padding(.vertical, Spacing.xs)
        }
    }

    private func header(_ text: String) -> some View {
        Text(text)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(.inkPrimary)
            .fixedSize(horizontal: true, vertical: false)
    }

    private func cell(_ text: String, strong: Bool = false) -> some View {
        Text(text)
            .font(.footnote.weight(strong ? .semibold : .regular))
            .monospacedDigit()
            .foregroundStyle(strong ? .inkPrimary : .inkSecondary)
            .fixedSize(horizontal: true, vertical: false)
    }
}

/// Acomoda a sus hijos en filas que saltan de línea.
private struct FlowLayout: Layout {
    var spacing: CGFloat
    var lineSpacing: CGFloat

    private func arrange(width: CGFloat, subviews: Subviews) -> (frames: [CGRect], size: CGSize) {
        var frames: [CGRect] = []
        var x: CGFloat = 0
        var y: CGFloat = 0
        var lineHeight: CGFloat = 0
        var maxX: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width {
                x = 0
                y += lineHeight + lineSpacing
                lineHeight = 0
            }
            frames.append(CGRect(origin: CGPoint(x: x, y: y), size: size))
            x += size.width + spacing
            lineHeight = max(lineHeight, size.height)
            maxX = max(maxX, x - spacing)
        }
        return (frames, CGSize(width: maxX, height: y + lineHeight))
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(width: proposal.width ?? .infinity, subviews: subviews).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = arrange(width: bounds.width, subviews: subviews)
        for (subview, frame) in zip(subviews, result.frames) {
            subview.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                          proposal: ProposedViewSize(frame.size))
        }
    }
}

// MARK: - Previews

#if DEBUG
private func makeChartPreviewStore(withMovements: Bool = true) -> LocalStore {
    var data = KitchenData.previewSample
    guard withMovements else { return LocalStore.preview(data) }

    let now = Date()
    func ago(days: Int) -> Date { now.addingTimeInterval(-Double(days) * 86_400) }

    // Una tercera marca para la harina, copiada de una existente.
    if var third = data.presentations.first(where: { $0.id == "pres-tres" }) {
        third.id = "pres-gamesa"
        third.brand = "Gamesa"
        data.presentations.append(third)
    }

    _ = try? data.recordCount(ingredientId: "ing-harina", counted: "3000", occurredAt: ago(days: 84))
    _ = try? data.recordPurchase(ingredientId: "ing-harina", presentationId: "pres-selecta", packages: 3, occurredAt: ago(days: 70))
    _ = try? data.recordPurchase(ingredientId: "ing-harina", presentationId: "pres-tres", packages: 2, occurredAt: ago(days: 49))
    _ = try? data.recordPurchase(ingredientId: "ing-harina", presentationId: "pres-gamesa", packages: 2, occurredAt: ago(days: 28))
    _ = try? data.recordPurchase(ingredientId: "ing-harina", presentationId: "pres-selecta", packages: 1, occurredAt: ago(days: 10))

    let uses: [(order: String, recipe: String, brand: String?, daysAgo: Int)] = [
        ("ord-1", "rec-pastel", "pres-selecta", 42),
        ("ord-2", "rec-galletas", "pres-tres", 21),
        ("ord-3", "rec-galletas", "pres-gamesa", 6)
    ]
    for use in uses {
        let allocation = StockAllocation(ingredientId: "ing-harina", recipeId: use.recipe, presentationId: use.brand)
        if let moves = try? data.consumeOrderStock(orderId: use.order, allocations: [allocation]) {
            for move in moves {
                if let index = data.stockMovements.firstIndex(where: { $0.id == move.id }) {
                    data.stockMovements[index].occurredAt = ago(days: use.daysAgo)
                }
            }
        }
    }
    return LocalStore.preview(data)
}

#Preview("Gráfica - Claro") {
    ScrollView {
        UsageLevelsChart(ingredientId: "ing-harina", store: makeChartPreviewStore())
            .padding()
    }
    .background(.canvasBackground)
}

#Preview("Gráfica - Oscuro") {
    ScrollView {
        UsageLevelsChart(ingredientId: "ing-harina", store: makeChartPreviewStore())
            .padding()
    }
    .background(.canvasBackground)
    .preferredColorScheme(.dark)
}

#Preview("Gráfica - AX3") {
    ScrollView {
        UsageLevelsChart(ingredientId: "ing-harina", store: makeChartPreviewStore())
            .padding()
    }
    .background(.canvasBackground)
    .dynamicTypeSize(.accessibility3)
}

#Preview("Gráfica - Sin datos") {
    ScrollView {
        UsageLevelsChart(ingredientId: "ing-azucar", store: makeChartPreviewStore(withMovements: false))
            .padding()
    }
    .background(.canvasBackground)
}
#endif
