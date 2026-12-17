// Overview: Settings screens: Direct and photo quality.
import UIKit
import Security
import QuartzCore
import CoreText
import ImageIO
import AVFoundation
import CoreMedia
import AudioToolbox
import MediaPlayer
import SystemConfiguration

final class SettingsViewController:
    UITableViewController
{
    override func viewDidLoad() {
        super.viewDidLoad()

        title = "Settings"

        tableView.backgroundView = nil
    }

    override func numberOfSections(
        in tableView: UITableView
    ) -> Int {
        return 2
    }

    override func tableView(
        _ tableView: UITableView,
        numberOfRowsInSection section: Int
    ) -> Int {
        if section == 1 { return 1 }
        return 1
    }

    override func tableView(
        _ tableView: UITableView,
        titleForHeaderInSection section: Int
    ) -> String? {
        if section == 1 { return "Direct" }
        return "Media"
    }

    override func tableView(
        _ tableView: UITableView,
        cellForRowAt indexPath: IndexPath
    ) -> UITableViewCell {
        if indexPath.section == 1 {
            let identifier =
                "MagnistraMatrixSettingsEntryCell"

            var cell =
                tableView.dequeueReusableCell(
                    withIdentifier:
                        identifier
                )

            if cell == nil {
                cell =
                    UITableViewCell(
                        style:
                            .value1,
                        reuseIdentifier:
                            identifier
                    )
            }

            guard let result = cell else {
                return UITableViewCell()
            }

            result.textLabel?.text =
                "Matrix / Beeper"

            result.detailTextLabel?.text =
                MagnistraMatrixAccountStore
                    .matrixReady
                    ? "Ready"
                    : "Not Ready"

            result.accessoryType =
                .disclosureIndicator

            result.selectionStyle =
                .blue

            return result
        }

        let identifier =
            "MediaSettingsCell"

        var cell =
            tableView.dequeueReusableCell(
                withIdentifier:
                    identifier
            )

        if cell == nil {
            cell =
                UITableViewCell(
                    style: .value1,
                    reuseIdentifier:
                        identifier
                )
        }

        guard let result = cell else {
            return UITableViewCell()
        }

        result.textLabel?.text = nil
        result.detailTextLabel?.text = nil
        result.accessoryType = .none
        result.selectionStyle = .default

        if indexPath.row == 0 {
            result.textLabel?.text =
                "Photo Quality"

            result.detailTextLabel?.text =
                MagnistraMediaPreferences
                    .photoQuality
                    .displayName

            result.accessoryType =
                .disclosureIndicator
        }

        return result
    }

    override func viewWillAppear(
        _ animated: Bool
    ) {
        super.viewWillAppear(animated)

        tableView.reloadData()
    }

    override func tableView(
        _ tableView: UITableView,
        didSelectRowAt indexPath: IndexPath
    ) {
        if indexPath.section == 1 {
            tableView.deselectRow(
                at:
                    indexPath,
                animated:
                    true
            )

            let controller =
                MagnistraMatrixSettingsViewController(style: .grouped)

            navigationController?
                .pushViewController(
                    controller,
                    animated:
                        true
                )

            return
        }

        tableView.deselectRow(
            at: indexPath,
            animated: true
        )

        guard indexPath.row == 0 else {
            return
        }

        let controller =
            PhotoQualityViewController(
                style: .grouped
            )

        navigationController?
            .pushViewController(
                controller,
                animated: true
            )
    }

}

func magnistraUseIOS7GroupedSettingsBackdrop(_ tableView: UITableView) {
    let systemGroupedGrey = UIColor(red: 239.0 / 255.0,
                                    green: 239.0 / 255.0,
                                    blue: 244.0 / 255.0,
                                    alpha: 1.0)
    tableView.backgroundColor = systemGroupedGrey
    let flatBackground = UIView(frame: tableView.bounds)
    flatBackground.backgroundColor = systemGroupedGrey
    flatBackground.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    tableView.backgroundView = flatBackground
}

final class PhotoQualityViewController:
    UITableViewController
{
    private let qualities:
        [MagnistraPhotoQuality] =
            [
                .standard,
                .retina,
                .highest
            ]

    override func viewDidLoad() {
        super.viewDidLoad()

        title = "Photo Quality"
        tableView.backgroundView = nil
        if UIDevice.current.systemVersion.hasPrefix("7.") {
            magnistraUseIOS7GroupedSettingsBackdrop(tableView)
        }
    }

    override func tableView(
        _ tableView: UITableView,
        numberOfRowsInSection section: Int
    ) -> Int {
        return qualities.count
    }

    override func tableView(
        _ tableView: UITableView,
        titleForHeaderInSection section: Int
    ) -> String? {
        return "Feed Photos"
    }

    override func tableView(
        _ tableView: UITableView,
        titleForFooterInSection section: Int
    ) -> String? {
        return
            "Standard uses about 320 px. Retina targets about 640 px. " +
            "Highest chooses the largest image offered for each post."
    }

    override func tableView(
        _ tableView: UITableView,
        cellForRowAt indexPath: IndexPath
    ) -> UITableViewCell {
        let identifier =
            "PhotoQualityCell"

        var cell =
            tableView.dequeueReusableCell(
                withIdentifier:
                    identifier
            )

        if cell == nil {
            cell =
                UITableViewCell(
                    style: .subtitle,
                    reuseIdentifier:
                        identifier
                )
        }

        guard let result = cell else {
            return UITableViewCell()
        }

        let quality =
            qualities[
                indexPath.row
            ]

        result.textLabel?.text =
            quality.displayName

        switch quality {
        case .standard:
            result.detailTextLabel?.text =
                "About 320 px - fastest"
        case .retina:
            result.detailTextLabel?.text =
                "About 640 px - sharper on Retina"
        case .highest:
            result.detailTextLabel?.text =
                "Largest available image"
        }

        if quality.rawValue ==
            MagnistraMediaPreferences
                .photoQuality
                .rawValue
        {
            result.accessoryType =
                .checkmark
        } else {
            result.accessoryType =
                .none
        }

        return result
    }

    override func tableView(
        _ tableView: UITableView,
        didSelectRowAt indexPath: IndexPath
    ) {
        tableView.deselectRow(
            at: indexPath,
            animated: true
        )

        let quality =
            qualities[
                indexPath.row
            ]

        MagnistraMediaPreferences
            .setPhotoQuality(
                quality
            )

        tableView.reloadData()

        navigationController?
            .popViewController(
                animated: true
            )
    }
}

