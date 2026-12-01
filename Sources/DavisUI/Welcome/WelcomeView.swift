import AppKit
import SwiftUI

/// Recent project row for the Welcome window's left column.
public struct RecentProjectItem: Identifiable, Equatable {
    public let id: String
    public let title: String
    public let displayPath: String
    public let url: URL?

    public init(title: String, displayPath: String, url: URL? = nil) {
        self.id = url?.path ?? displayPath
        self.title = title
        self.displayPath = displayPath
        self.url = url
    }

    public static func fromSystemRecents(limit: Int = 5) -> [RecentProjectItem] {
        NSDocumentController.shared.recentDocumentURLs.prefix(limit).map { url in
            let title = url.deletingPathExtension().lastPathComponent
            let path = (url.path as NSString).abbreviatingWithTildeInPath
            return RecentProjectItem(title: title, displayPath: path, url: url)
        }
    }
}

public enum WelcomeTab: String, CaseIterable, Identifiable {
    case learn = "Learn"
    case samples = "Samples"
    public var id: String { rawValue }
}

/// Welcome to Davis window (docs/04-instruction-and-samples.md §2,
/// mockups 03-welcome.png and 04-welcome-learn.png). 760 × 520 pt.
public struct WelcomeView: View {
    private static let launchedOnceKey = "davis.welcome.hasLaunchedOnce"

    static func displayVersion(bundleInfo: [String: Any]?) -> String {
        bundleInfo?["CFBundleShortVersionString"] as? String ?? "2.0"
    }

    @State private var selectedTab: WelcomeTab
    @Bindable var settings: AppSettings
    let progress: TutorialProgress
    let recents: [RecentProjectItem]
    let samples: [SampleEntry]
    let onDismiss: () -> Void

    public init(
        initialTab: WelcomeTab? = nil,
        settings: AppSettings = .shared,
        progress: TutorialProgress = .shared,
        recents: [RecentProjectItem]? = nil,
        samples: [SampleEntry]? = nil,
        onDismiss: @escaping () -> Void = {}
    ) {
        let resolvedTab: WelcomeTab
        if let initialTab {
            resolvedTab = initialTab
        } else {
            let launchedBefore = UserDefaults.standard.bool(forKey: Self.launchedOnceKey)
            UserDefaults.standard.set(true, forKey: Self.launchedOnceKey)
            resolvedTab = launchedBefore ? .samples : .learn
        }
        self._selectedTab = State(initialValue: resolvedTab)
        self.settings = settings
        self.progress = progress
        self.recents = recents ?? RecentProjectItem.fromSystemRecents()
        self.samples = samples ?? SampleCatalog.all
        self.onDismiss = onDismiss
    }

    public var body: some View {
        HStack(spacing: 0) {
            leftColumn
            Divider()
            rightColumn
        }
        .frame(width: DS.Size.welcomeWidth, height: DS.Size.welcomeHeight)
        .background(DS.windowBackground)
    }

    // MARK: - Left column

    private var leftColumn: some View {
        VStack(alignment: .leading, spacing: DS.Space.l) {
            VStack(alignment: .leading, spacing: DS.Space.xxs) {
                Text(String(localized: "Davis"))
                    .font(DS.Fonts.welcomeTitle)
                    .foregroundStyle(DS.label)
                Text(Self.displayVersion(bundleInfo: Bundle.main.infoDictionary))
                    .font(DS.Fonts.body)
                    .foregroundStyle(DS.secondaryLabel)
            }
            .padding(.top, DS.Space.xs)

            VStack(alignment: .leading, spacing: DS.Space.s) {
                actionRow(
                    symbol: "plus",
                    title: String(localized: "New Project")
                ) {
                    LaunchCoordinator.shared.openNewProject()
                    onDismiss()
                }
                actionRow(
                    symbol: "folder",
                    title: String(localized: "Open…")
                ) {
                    LaunchCoordinator.shared.openExisting()
                    onDismiss()
                }
                actionRow(
                    symbol: "square.and.arrow.down",
                    title: String(localized: "Import Data…")
                ) {
                    LaunchCoordinator.shared.openImportData()
                    onDismiss()
                }
            }

            Divider()

            VStack(alignment: .leading, spacing: DS.Space.m) {
                Text(String(localized: "Recent"))
                    .font(DS.Fonts.section)
                    .foregroundStyle(DS.secondaryLabel)
                if recents.isEmpty {
                    Text(String(localized: "No recent projects"))
                        .font(DS.Fonts.control)
                        .foregroundStyle(DS.tertiaryLabel)
                } else {
                    ForEach(recents) { item in
                        Button {
                            if let url = item.url {
                                LaunchCoordinator.shared.openRecent(url)
                                onDismiss()
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: DS.Space.xxs) {
                                Text(item.title)
                                    .font(DS.Fonts.body)
                                    .foregroundStyle(DS.label)
                                    .lineLimit(1)
                                Text(item.displayPath)
                                    .font(DS.Fonts.control)
                                    .foregroundStyle(DS.secondaryLabel)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Spacer()
        }
        .padding(DS.Space.xl)
        .frame(width: DS.Size.welcomeSidebar, alignment: .topLeading)
        .background(DS.controlBackground)
    }

    private func actionRow(
        symbol: String, title: String, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: DS.Space.m) {
                Image(systemName: symbol)
                    .font(DS.Fonts.body)
                    .frame(width: DS.Space.xl, alignment: .center)
                    .foregroundStyle(DS.label)
                Text(title)
                    .font(DS.Fonts.body)
                    .foregroundStyle(DS.label)
                Spacer()
            }
            .padding(.vertical, DS.Space.xxs)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Right column

    private var rightColumn: some View {
        VStack(spacing: 0) {
            Picker(String(localized: "Welcome content"), selection: $selectedTab) {
                ForEach(WelcomeTab.allCases) { tab in
                    Text(tab.rawValue).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: DS.Size.sidebarMin)
            .padding(.top, DS.Space.l)
            .padding(.bottom, DS.Space.m)

            Group {
                switch selectedTab {
                case .samples: samplesGrid
                case .learn: learnList
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            HStack {
                Toggle(
                    String(localized: "Show this window at launch"),
                    isOn: $settings.showWelcomeAtLaunch
                )
                .toggleStyle(.checkbox)
                .font(DS.Fonts.control)
                Spacer()
            }
            .padding(.horizontal, DS.Space.xl)
            .padding(.vertical, DS.Space.m)
        }
    }

    private var samplesGrid: some View {
        ScrollView {
            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: DS.Space.m),
                    GridItem(.flexible(), spacing: DS.Space.m),
                    GridItem(.flexible(), spacing: DS.Space.m),
                ],
                spacing: DS.Space.m
            ) {
                ForEach(samples) { entry in
                    SampleCardButton(entry: entry) {
                        LaunchCoordinator.shared.openSample(id: entry.id)
                        onDismiss()
                    }
                }
            }
            .padding(.horizontal, DS.Space.xl)
            .padding(.bottom, DS.Space.m)
        }
    }

    private var learnList: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.Space.m) {
                ForEach(TutorialSummaries.all) { item in
                    Button {
                        LaunchCoordinator.shared.startTutorial(id: item.id)
                        onDismiss()
                    } label: {
                        HStack(alignment: .top, spacing: DS.Space.m) {
                            Group {
                                if progress.isCompleted(item.id) {
                                    Image(systemName: "checkmark.circle")
                                        .foregroundStyle(DS.accent)
                                } else {
                                    Color.clear
                                }
                            }
                            .frame(width: DS.Space.xl, height: DS.Space.xl)

                            VStack(alignment: .leading, spacing: DS.Space.xxs) {
                                Text(item.title)
                                    .font(DS.Fonts.bodySemibold)
                                    .foregroundStyle(DS.label)
                                Text(item.detailLine)
                                    .font(DS.Fonts.control)
                                    .foregroundStyle(DS.secondaryLabel)
                            }
                            Spacer()
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }

                Button(String(localized: "Open the Handbook")) {
                    LaunchCoordinator.shared.openHandbook(topic: nil)
                }
                .buttonStyle(.link)
                .font(DS.Fonts.body)
                .padding(.leading, DS.Space.xxl)
                .padding(.top, DS.Space.xs)
            }
            .padding(.horizontal, DS.Space.xl)
            .padding(.top, DS.Space.s)
            .padding(.bottom, DS.Space.m)
        }
    }
}

private struct SampleCardButton: View {
    let entry: SampleEntry
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: DS.Space.s) {
                ZStack {
                    RoundedRectangle(cornerRadius: DS.Radius.control)
                        .fill(DS.paper)
                    if let url = entry.thumbnailURL, let img = NSImage(contentsOf: url) {
                        Image(nsImage: img)
                            .resizable()
                            .interpolation(.high)
                            .aspectRatio(4.0 / 3.0, contentMode: .fit)
                            .padding(DS.Space.xxs)
                    }
                }
                .aspectRatio(4.0 / 3.0, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: DS.Radius.control))

                VStack(alignment: .leading, spacing: DS.Space.xxs) {
                    Text(entry.title)
                        .font(DS.Fonts.section)
                        .foregroundStyle(DS.label)
                        .lineLimit(2)
                        .frame(minHeight: DS.Size.sampleTitleHeight, alignment: .topLeading)
                    Text(entry.tag)
                        .font(DS.Fonts.control)
                        .foregroundStyle(DS.secondaryLabel)
                        .lineLimit(1)
                }
            }
            .padding(DS.Space.m)
            .background(
                RoundedRectangle(cornerRadius: DS.Radius.card)
                    .fill(DS.controlBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: DS.Radius.card)
                    .stroke(DS.separator, lineWidth: DS.Size.hairline)
            )
        }
        .buttonStyle(.plain)
        .help(entry.summary)
    }
}
