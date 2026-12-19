import SwiftUI

struct DashboardEditor: View {
    let username: String
    @EnvironmentObject private var accounts: AccountStore
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var studio = PreviewStudio.shared
    @State private var draft = DashboardSettings()
    @State private var loaded = false
    @State private var saved = false
    @State private var preset = DashboardSettings.presets[0]
    @State private var notice: String?
    @State private var error: String?
    var body: some View {
        Form {
            Section {
                Picker("Preset", selection: $preset) { ForEach(DashboardSettings.presets, id: \.self) { Text($0).tag($0) } }
                LabeledContent("Profile followers", value: studio.followerNumber(username, accounts: accounts))
                Button("Apply Preset") {
                    draft = .preset(preset, followers: studio.followerNumber(username, accounts: accounts), posts: studio.posts(at: "profile", username: username), now: draft.endDate)
                    notice = "\(preset) applied to this draft. Save to keep your changes."
                }
                if let notice { Text(notice).font(.caption).foregroundStyle(.secondary) }
            } header: { Text("Presets") } footer: { Text("Statistics are simulated for this preview. Presets use your edited profile follower count and change only dashboard statistics.") }
            Section("Reporting Period") {
                Picker("Default period", selection: $draft.periodDays) { ForEach(DashboardSettings.periods, id: \.self) { Text("\($0) days").tag($0) } }
                DatePicker("End date", selection: $draft.endDate, displayedComponents: .date)
            }
            Section("Overview") {
                DashboardCountField(title: "Views", value: $draft.views)
                DashboardCountField(title: "Viewers", value: $draft.viewers)
                DashboardCountField(title: "New followers", value: $draft.newFollowers)
                DashboardCountField(title: "Unfollows", value: $draft.unfollows)
                DashboardCountField(title: "Interactions", value: $draft.interactions)
                DashboardCountField(title: "Content shared", value: $draft.contentShared)
                DashboardPercentField(title: "Views from followers (%)", value: $draft.followerViewsPercent)
                DashboardPercentField(title: "Interactions from followers (%)", value: $draft.followerInteractionsPercent)
            }
            Section("Profile Activity") {
                DashboardCountField(title: "Profile visits", value: $draft.profileVisits)
                DashboardCountField(title: "Bio link taps", value: $draft.bioLinkTaps)
                DashboardCountField(title: "Business address taps", value: $draft.businessAddressTaps)
            }
            Section("Audience") {
                DashboardCountField(title: "Followers", value: $draft.followerCount)
                Button("Use Profile Follower Count") { draft.followerCount = DashboardSettings.parseFollowers(studio.followerNumber(username, accounts: accounts)) }
                DashboardPercentField(title: "Follower change (%)", value: $draft.followerChangePercent, signed: true)
                DashboardPercentField(title: "Women (%)", value: $draft.womenPercent)
                LabeledContent("Men", value: DashboardStyle.percent(100 - draft.womenPercent))
                NavigationLink("Age Ranges") { DashboardSegmentsEditor(title: "Age Ranges", values: $draft.ages, showGender: true) }
                NavigationLink("Countries") { DashboardSegmentsEditor(title: "Countries", values: $draft.countries) }
                NavigationLink("Cities") { DashboardSegmentsEditor(title: "Cities", values: $draft.cities) }
                NavigationLink("Follower Active Times") { DashboardHoursEditor(days: $draft.activeDays) }
            }
            Section("Content Type Statistics") {
                ForEach(draft.breakdown.indices, id: \.self) { index in
                    NavigationLink(draft.breakdown[index].id) { DashboardBreakdownEditor(value: $draft.breakdown[index]) }
                }
            }
            Section {
                NavigationLink("Daily Chart Values") { DashboardDaysEditor(days: $draft.days, endDate: draft.endDate) }
                NavigationLink("Edit My Posts") { StudioPostList(username: username) }
            } footer: { Text("Daily values control the trend lines. Cards and content-type totals can be edited separately. Other reporting periods scale the summary totals; the Content tab uses each post's saved publication date. Posts without a date remain visible.") }
            if let error { Section { Text(error).foregroundStyle(.red) } }
        }.navigationTitle("Dashboard Settings").navigationBarTitleDisplayMode(.inline).toolbar(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Save") { save() } }
                ToolbarItemGroup(placement: .keyboard) { Spacer(); Button("Done") { KeyboardDismissal.dismiss() } }
            }.scrollDismissesKeyboard(.interactively)
            .alert("Dashboard saved", isPresented: $saved) { Button("Done") { dismiss() } }
            .onAppear {
                guard !loaded else { return }; loaded = true
                draft = studio.preferences(username).dashboard ?? .initial(followers: studio.followerNumber(username, accounts: accounts), posts: studio.posts(at: "profile", username: username))
            }
    }
    private func save() {
        guard draft.isValid else { error = "Use non-negative counts up to 1 trillion, percentages from 0 to 100, and unique daily dates. Check that every age and location has a name."; return }
        var prefs = studio.preferences(username)
        prefs.dashboard = draft
        guard studio.setPreferences(prefs, for: username) else {
            error = studio.errorMessage ?? "Could not save these settings."; return
        }
        KeyboardDismissal.dismiss(); saved = true
    }
}
private struct DashboardCountField: View {
    let title: String
    @Binding var value: Int
    var body: some View {
        HStack {
            Text(title); Spacer(minLength: 8)
            TextField(title, value: $value, format: .number.grouping(.never)).keyboardType(.numberPad)
                .multilineTextAlignment(.trailing).frame(maxWidth: 155).accessibilityLabel(title)
        }
    }
}
private struct DashboardPercentField: View {
    let title: String
    @Binding var value: Double
    var signed = false
    var body: some View {
        HStack {
            Text(title); Spacer(minLength: 8)
            TextField(title, value: $value, format: .number.grouping(.never).precision(.fractionLength(0...2)))
                .keyboardType(signed ? .numbersAndPunctuation : .decimalPad).multilineTextAlignment(.trailing).frame(maxWidth: 110).accessibilityLabel(title)
        }
    }
}
private struct DashboardBreakdownEditor: View {
    @Binding var value: DashboardBreakdown
    var body: some View {
        Form {
            DashboardCountField(title: "Views", value: $value.views)
            DashboardCountField(title: "Viewers", value: $value.viewers)
            DashboardCountField(title: "Follows", value: $value.follows)
            DashboardCountField(title: "Likes", value: $value.likes)
            DashboardCountField(title: "Comments", value: $value.comments)
            DashboardCountField(title: "Reposts", value: $value.reposts)
            DashboardCountField(title: "Shares", value: $value.shares)
            DashboardCountField(title: "Saves", value: $value.saves)
        }.navigationTitle(value.id).navigationBarTitleDisplayMode(.inline).scrollDismissesKeyboard(.interactively)
    }
}
private struct DashboardSegmentsEditor: View {
    let title: String
    @Binding var values: [DashboardSegment]
    var showGender = false
    var body: some View {
        List {
            ForEach($values) { $value in
                Section {
                    TextField("Name", text: $value.name)
                    DashboardPercentField(title: "Audience (%)", value: $value.percent)
                    if showGender { DashboardPercentField(title: "Women within this age range (%)", value: $value.womenShare) }
                }
            }.onDelete { values.remove(atOffsets: $0) }
            Button("Add \(showGender ? "Age Range" : "Location")") { values.append(DashboardSegment(name: showGender ? "New age range" : "New location", percent: 0)) }.disabled(values.count >= 50)
        }.navigationTitle(title).navigationBarTitleDisplayMode(.inline).toolbar { EditButton() }.scrollDismissesKeyboard(.interactively)
    }
}
private struct DashboardHoursEditor: View {
    @Binding var days: [DashboardActivityDay]
    var body: some View {
        Form {
            ForEach(days.indices, id: \.self) { day in
                Section(DashboardStyle.fullWeekdays[days[day].id]) {
                    ForEach(0..<8) { hour in DashboardPercentField(title: DashboardStyle.hourRanges[hour], value: $days[day].hours[hour]) }
                }
            }
        }.navigationTitle("Active Times").navigationBarTitleDisplayMode(.inline).scrollDismissesKeyboard(.interactively)
    }
}
private struct DashboardDaysEditor: View {
    @Binding var days: [DashboardDay]
    let endDate: Date
    var body: some View {
        List {
            Section {
                Button("Add Day") {
                    let calendar = Calendar.current
                    var date = calendar.startOfDay(for: endDate)
                    while days.contains(where: { calendar.isDate($0.date, inSameDayAs: date) }) { date = calendar.date(byAdding: .day, value: -1, to: date)! }
                    days.append(DashboardDay(date: date)); days.sort { $0.date < $1.date }
                }.disabled(days.count >= 366)
            } footer: { Text("Edit values to control the views, interactions, and follower-growth charts. Empty days appear as zero.") }
            ForEach($days) { $day in
                NavigationLink {
                    Form {
                        DatePicker("Date", selection: $day.date, displayedComponents: .date)
                        DashboardCountField(title: "Views", value: $day.views)
                        DashboardCountField(title: "Interactions", value: $day.interactions)
                        DashboardCountField(title: "Follows", value: $day.follows)
                        DashboardCountField(title: "Unfollows", value: $day.unfollows)
                    }.navigationTitle("Daily Values").navigationBarTitleDisplayMode(.inline).scrollDismissesKeyboard(.interactively)
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(day.date, format: .dateTime.month(.abbreviated).day().year())
                        Text("\(FeedNumber.compact(day.views)) views · \(day.follows - day.unfollows) net followers").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }.onDelete { days.remove(atOffsets: $0) }
        }.navigationTitle("Daily Chart Values").navigationBarTitleDisplayMode(.inline).toolbar { EditButton() }
    }
}
