import SwiftUI

struct BoxTab: View {
    let sheet: GameSheet
    @State private var mode = Mode.team
    @State private var side = PlayerSide.both

    enum Mode: String, CaseIterable { case team = "Team", players = "Players" }

    var body: some View {
        if sheet.state == .pre || (sheet.box.isEmpty && !sheet.playerBox.ready) {
            teamStats
        } else {
            VStack(spacing: 10) {
                ScaledSegments(label: "Box score", options: Mode.allCases.map { ($0, $0.rawValue) }, selection: $mode)
                switch mode {
                case .team: teamStats
                case .players: players
                }
            }
        }
    }

    @ViewBuilder private var teamStats: some View {
        if sheet.box.isEmpty {
            SheetEmpty(text: "Box score not available yet.", systemImage: "tablecells")
        } else {
            SheetCard {
                Grid(horizontalSpacing: 12, verticalSpacing: 0) {
                    GridRow {
                        Text(sheet.awayAbbr).gridColumnAlignment(.trailing)
                        Text("")
                        Text(sheet.homeAbbr).gridColumnAlignment(.leading)
                    }
                    .font(.caption.weight(.heavy)).foregroundStyle(.secondary)
                    ForEach(sheet.box) { r in
                        Divider().gridCellUnsizedAxes(.horizontal)
                        GridRow {
                            Text(r.away).fontWeight(.semibold)
                            Text(r.label).font(.footnote).foregroundStyle(.secondary).frame(maxWidth: .infinity)
                            Text(r.home).fontWeight(.semibold)
                        }
                        .font(.subheadline.monospacedDigit())
                        .padding(.vertical, 7)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(r.label): \(sheet.awayAbbr) \(r.away), \(sheet.homeAbbr) \(r.home)")
                    }
                }
            }
        }
    }

    @ViewBuilder private var players: some View {
        if sheet.playerBox.ready {
            ScaledSegments(label: "Team", options: [(PlayerSide.both, "Both"), (.away, sheet.awayAbbr), (.home, sheet.homeAbbr)],
                           selection: $side)
            let groups = sheet.playerBox.groups(side)
            if groups.isEmpty {
                SheetEmpty(text: "No player stats for \(side == .home ? sheet.homeAbbr : sheet.awayAbbr) yet.", systemImage: "person.3")
            }
            ForEach(groups, id: \.side) { group in
                let abbr = group.side == .away ? sheet.awayAbbr : sheet.homeAbbr
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        SheetChip(abbr: abbr, colors: sheet.chipColors(for: abbr))
                        Text(sheet.team(abbr)?.name ?? abbr).font(.headline)
                    }
                    .padding(.top, 4)
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isHeader)
                    ForEach(group.categories) { PlayerCategoryCard(category: $0) }
                }
            }
        } else {
            SheetEmpty(text: "Player stats aren't available for this game yet.", systemImage: "person.3")
        }
    }
}

/// One category: the player column stays put while the stat columns scroll sideways.
struct PlayerCategoryCard: View {
    let category: PlayerBoxCategory
    @Environment(\.horizontalSizeClass) private var sizeClass
    @ScaledMetric(relativeTo: .subheadline) private var rowHeight = 40.0
    @ScaledMetric(relativeTo: .caption) private var headerHeight = 26.0
    @ScaledMetric(relativeTo: .subheadline) private var nameWidth = 128.0
    @ScaledMetric(relativeTo: .subheadline) private var cellPad = 10.0

    private var roomy: Bool { sizeClass == .regular }

    var body: some View {
        SheetCard {
            VStack(alignment: .leading, spacing: 6) {
                Text(category.title).font(.headline).accessibilityAddTraits(.isHeader)
                HStack(alignment: .top, spacing: 0) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Player").font(.caption.weight(.heavy)).foregroundStyle(.secondary)
                            .frame(height: headerHeight, alignment: .bottomLeading).accessibilityHidden(true)
                        ForEach(Array(category.rows.enumerated()), id: \.offset) { i, row in
                            nameCell(row).background(stripe(i))
                        }
                        if !category.totals.isEmpty {
                            Text("Team").font(.subheadline.weight(.heavy)).foregroundStyle(.secondary)
                                .frame(height: rowHeight, alignment: .leading)
                                .accessibilityLabel(totalsLabel)
                        }
                    }
                    .frame(width: roomy ? nameWidth * 1.45 : nameWidth, alignment: .leading)
                    ScrollView(.horizontal, showsIndicators: false) {
                        Grid(alignment: .trailing, horizontalSpacing: 0, verticalSpacing: 0) {
                            GridRow {
                                ForEach(Array(category.labels.enumerated()), id: \.offset) { i, label in
                                    Text(label).font(.caption.weight(.heavy)).foregroundStyle(.secondary)
                                        .padding(.horizontal, cellPad)
                                        .frame(height: headerHeight, alignment: .bottomTrailing)
                                        .accessibilityLabel(i < category.long.count && !category.long[i].isEmpty ? category.long[i] : label)
                                }
                            }
                            ForEach(Array(category.rows.enumerated()), id: \.offset) { i, row in
                                GridRow {
                                    ForEach(Array(row.stats.enumerated()), id: \.offset) { _, v in
                                        statCell(v)
                                    }
                                }
                                .background(stripe(i))
                            }
                            if !category.totals.isEmpty {
                                GridRow {
                                    ForEach(Array(category.totals.enumerated()), id: \.offset) { _, v in
                                        statCell(v, bold: true)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private var totalsLabel: String {
        "Team totals, " + zip(category.labels, category.totals).filter { !$0.1.isEmpty }.map { "\($0) \($1)" }.joined(separator: ", ")
    }

    private func stripe(_ i: Int) -> Color { i.isMultiple(of: 2) ? .clear : Color.white.opacity(0.04) }

    private func statCell(_ v: String, bold: Bool = false) -> some View {
        Text(v.isEmpty ? "–" : v)
            .font(.subheadline.monospacedDigit().weight(bold ? .heavy : .regular))
            .foregroundStyle(bold ? .secondary : .primary)
            .padding(.horizontal, cellPad)
            .frame(maxWidth: .infinity, minHeight: rowHeight, maxHeight: rowHeight, alignment: .trailing)
            .accessibilityHidden(true)
    }

    private func nameCell(_ row: PlayerBoxRow) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(row.name).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
            let sub = [row.number.isEmpty ? nil : "#" + row.number, row.position.isEmpty ? nil : row.position].compactMap { $0 }
            Text(sub.joined(separator: " · ")).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
        }
        .frame(maxWidth: .infinity, minHeight: rowHeight, maxHeight: rowHeight, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(category.accessibilityLabel(for: row))
    }
}

struct LeadersTab: View {
    let sheet: GameSheet

    var body: some View {
        VStack(spacing: 10) {
            column(sheet.awayAbbr, sheet.leaders.away)
            column(sheet.homeAbbr, sheet.leaders.home)
        }
    }

    private func column(_ abbr: String, _ list: [Leader]) -> some View {
        SheetCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    SheetChip(abbr: abbr, colors: sheet.chipColors(for: abbr))
                    Text(sheet.team(abbr)?.name ?? abbr).font(.headline)
                }
                if list.isEmpty {
                    Text("None yet.").font(.footnote).foregroundStyle(.secondary)
                }
                ForEach(list) { l in
                    VStack(alignment: .leading, spacing: 1) {
                        Text(l.label).font(.caption).foregroundStyle(.secondary)
                        Text([l.name, l.position].compactMap { $0 }.joined(separator: " · ")).font(.subheadline.weight(.semibold))
                        if let line = l.line { Text(line).font(.footnote).foregroundStyle(.secondary) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }
}


/// A segmented choice built from scaled text, so it grows with the text zoom (the system segmented control does not).
struct ScaledSegments<T: Hashable>: View {
    let label: String
    let options: [(T, String)]
    @Binding var selection: T
    @ScaledMetric(relativeTo: .subheadline) private var minHeight = 34.0

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 2) { buttons }
            VStack(spacing: 2) { buttons }
        }
        .padding(2)
        .background(BoardTheme.chip, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }

    private var buttons: some View {
        ForEach(options.indices, id: \.self) { i in
            let on = options[i].0 == selection
            Button { selection = options[i].0 } label: {
                Text(options[i].1).font(.subheadline.weight(.semibold)).lineLimit(1)
                    .frame(maxWidth: .infinity, minHeight: minHeight)
                    .background(on ? BoardTheme.gold : Color.clear, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .foregroundStyle(on ? Color.black : BoardTheme.text)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(on ? .isSelected : [])
        }
    }
}
