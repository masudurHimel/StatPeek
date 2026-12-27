import SwiftUI

/// One stat. A wide tile puts its value beside the name; a half tile stacks them.
struct TileView: View {
    var kind: StatKind
    var isWide: Bool
    var readings: Readings
    var history: [Double]
    var mac: MacInfo

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content }
            // Digits roll and bars glide to each new value.
            .contentTransition(.numericText())
            .animation(reduceMotion ? nil : .easeOut(duration: 0.35), value: readings)
            .padding(.horizontal, 13)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Palette.tile, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .contentShape(Rectangle())
            .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var content: some View {
        switch kind {
        case .cpu:
            title("CPU", readings.cpu.map(Format.percent))
            Sparkline(values: history).frame(height: 44).padding(.vertical, 5)
            CoreBars(loads: readings.cores ?? [], efficiencyCores: mac.efficiencyCores, count: mac.coreCount)
                .frame(height: 32)
                .padding(.bottom, 6)
            note(isWide ? mac.cpuCores : mac.cpuCoresShort)
        case .memory:
            title("Memory", readings.memory.map { Format.percent($0.fraction) })
            meter(readings.memory?.fraction)
            note(readings.memory.map { "\(Format.memory($0.used)) of \(Format.wholeMemory($0.total))" })
        case .gpu:
            title("GPU", readings.gpu.map(Format.percent))
            meter(readings.gpu)
            note(mac.gpuCores)
        case .storage:
            let storage = readings.storage
            title("Storage", storage.map { isWide ? "\(Format.storage($0.free)) free" : Format.percent($0.fraction) }, isSmall: isWide)
            meter(storage?.fraction)
            note(storage.map {
                isWide ? "\(Format.storage($0.used)) of \(Format.storage($0.total)) used" : "\(Format.storage($0.free)) free"
            })
        case .battery:
            title("Battery", readings.battery.map { Format.percent($0.fraction) })
            meter(readings.battery?.fraction, color: (readings.battery?.fraction ?? 1) <= 0.2 ? .red : .green)
            note(readings.battery?.status)
        case .network:
            network
        }
    }

    @ViewBuilder private var network: some View {
        let down = "↓ " + (readings.network.map { Format.rate($0.down) } ?? "–")
        let up = "↑ " + (readings.network.map { Format.rate($0.up) } ?? "–")
        if isWide {
            HStack(spacing: 14) {
                name("Network")
                Spacer(minLength: 0)
                Text(down)
                Text(up)
            }
            .font(.system(size: 15, weight: .semibold).monospacedDigit())
        } else {
            name("Network").padding(.bottom, 7)
            VStack(alignment: .leading, spacing: 3) {
                Text(down)
                Text(up)
            }
            .font(.system(size: 16, weight: .semibold).monospacedDigit())
        }
    }

    private func name(_ text: String) -> some View {
        Text(text).font(.system(size: 13, weight: .semibold))
    }

    @ViewBuilder private func title(_ label: String, _ value: String?, isSmall: Bool = false) -> some View {
        let number = Text(value ?? "–")
            .font(.system(size: isSmall ? 16 : 26, weight: .semibold).monospacedDigit())
        if isWide {
            HStack(alignment: .firstTextBaseline) {
                name(label)
                Spacer()
                number
            }
        } else {
            name(label)
            number
        }
    }

    private func meter(_ fraction: Double?, color: Color? = nil) -> some View {
        let value = min(max(fraction ?? 0, 0), 1)
        return Capsule().fill(Palette.track)
            .overlay(alignment: .leading) {
                GeometryReader { proxy in
                    Capsule().fill(color ?? Palette.load(value)).frame(width: proxy.size.width * value)
                }
            }
            .clipShape(Capsule())
            .frame(height: 8)
            .padding(.top, 8)
            .padding(.bottom, 6)
            .accessibilityHidden(true)
    }

    private func note(_ text: String?) -> some View {
        Text(text ?? " ").font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1)
    }
}

/// One bar per core, filled to its load. Efficiency cores are teal and
/// performance cores indigo.
struct CoreBars: View {
    var loads: [Double]
    var efficiencyCores: Set<Int>
    var count: Int

    var body: some View {
        HStack(spacing: count > 16 ? 1.5 : 3) {
            ForEach(0..<count, id: \.self) { core in
                let load = core < loads.count ? min(max(loads[core], 0), 1) : 0
                Rectangle().fill(Palette.track)
                    .overlay(alignment: .bottom) {
                        GeometryReader { proxy in
                            Rectangle()
                                .fill(efficiencyCores.contains(core) ? Color.teal : .indigo)
                                .frame(height: proxy.size.height * load)
                                .frame(maxHeight: .infinity, alignment: .bottom)
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: count > 16 ? 1.5 : 3, style: .continuous))
            }
        }
        .accessibilityHidden(true)
    }
}

/// The latest CPU readings, newest at the right, on a fixed 0–100% scale.
struct Sparkline: View {
    var values: [Double]

    var body: some View {
        Canvas { context, size in
            guard values.count > 1 else { return }
            let step = size.width / CGFloat(StatsStore.historyLength - 1)
            let start = size.width - step * CGFloat(values.count - 1)
            let points = values.enumerated().map { index, value in
                CGPoint(x: start + step * CGFloat(index), y: 1.5 + (size.height - 3) * (1 - value))
            }
            var line = Path()
            line.addLines(points)
            var area = line
            area.addLine(to: CGPoint(x: size.width, y: size.height))
            area.addLine(to: CGPoint(x: start, y: size.height))
            area.closeSubpath()
            context.fill(area, with: .color(.blue.opacity(0.16)))
            context.stroke(line, with: .color(.blue), style: StrokeStyle(lineWidth: 2, lineJoin: .round))
        }
        .accessibilityHidden(true)
    }
}
