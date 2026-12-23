import UIKit

final class SidebarViewController: UICollectionViewController {
    private let onSelect: (LabScreen) -> Void
    private var dataSource: UICollectionViewDiffableDataSource<Int, LabScreen>!

    init(onSelect: @escaping (LabScreen) -> Void) {
        self.onSelect = onSelect
        let config = UICollectionLayoutListConfiguration(appearance: .sidebar)
        super.init(collectionViewLayout: UICollectionViewCompositionalLayout.list(using: config))
        title = "Tests"
    }

    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        let cell = UICollectionView.CellRegistration<UICollectionViewListCell, LabScreen> { cell, _, screen in
            var c = cell.defaultContentConfiguration()
            c.text = screen.title
            c.image = UIImage(systemName: screen.symbol)
            cell.contentConfiguration = c
        }
        dataSource = UICollectionViewDiffableDataSource(collectionView: collectionView) { cv, ip, screen in
            cv.dequeueConfiguredReusableCell(using: cell, for: ip, item: screen)
        }
        #if targetEnvironment(macCatalyst)
        // Which copy is this? The time it was built, below the list.
        if let built = Bundle.main.executableURL.flatMap({ try? FileManager.default.attributesOfItem(atPath: $0.path)[.modificationDate] as? Date }) {
            let label = UILabel(), back = UIView()
            label.text = "Built " + built.formatted(date: .abbreviated, time: .shortened)
            label.font = .systemFont(ofSize: 11); label.textColor = .secondaryLabel
            label.translatesAutoresizingMaskIntoConstraints = false
            back.addSubview(label)
            collectionView.backgroundView = back
            NSLayoutConstraint.activate([label.leadingAnchor.constraint(equalTo: back.leadingAnchor, constant: 28), label.bottomAnchor.constraint(equalTo: back.bottomAnchor, constant: -24)])
        }
        #endif
        var snap = NSDiffableDataSourceSnapshot<Int, LabScreen>()
        snap.appendSections([0])
        snap.appendItems(LabScreen.listed)
        dataSource.apply(snap, animatingDifferences: false)
        collectionView.selectItem(at: IndexPath(item: 0, section: 0), animated: false, scrollPosition: [])
        // MC_TAP_ROW=n: after launch, select row n through the same path as a real tap (navigation smoke test).
        if let row = ProcessInfo.processInfo.environment["MC_TAP_ROW"].flatMap(Int.init) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
                guard let self else { return }
                let ip = IndexPath(item: row, section: 0)
                self.collectionView.selectItem(at: ip, animated: true, scrollPosition: [])
                self.collectionView(self.collectionView, didSelectItemAt: ip)
            }
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)       // a screen with its own bar hid it
        // Collapsed (iPhone): coming back from a test must let the same row be tapped again.
        if splitViewController?.isCollapsed == true {
            collectionView.indexPathsForSelectedItems?.forEach { collectionView.deselectItem(at: $0, animated: animated) }
        }
    }

    override func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        guard let screen = dataSource.itemIdentifier(for: indexPath) else { return }
        onSelect(screen)
    }
}
