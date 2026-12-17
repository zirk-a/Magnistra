// Overview: Explore: placeholder tiles shown while the grid loads.
import UIKit
import Foundation
import AVFoundation
import CoreMedia
import AudioToolbox
import MediaPlayer
import Security
import QuartzCore
import CoreText
import ImageIO
import SystemConfiguration

extension ExploreViewController {


    func placeholderColor(
        for index: Int
    ) -> UIColor {
        guard
            !placeholderColors.isEmpty
        else {
            return UIColor.lightGray
        }

        if
            placeholderColorOrder.count ==
                placeholderColors.count
        {
            let slot =
                index %
                placeholderColorOrder.count

            return placeholderColors[
                placeholderColorOrder[
                    slot
                ]
            ]
        }

        return placeholderColors[
            index %
            placeholderColors.count
        ]
    }

    var initialPlaceholderCount: Int {
        if !magnistraSavedGrid && UIDevice.current.userInterfaceIdiom == .pad {
            let viewport = view.bounds.width > 1.0 && view.bounds.height > 1.0
                ? view.bounds : UIScreen.main.bounds
            let columns = gridColumnCount()
            let spacing: CGFloat = 2.0
            let tile = max(1.0, floor((viewport.width - spacing * CGFloat(columns + 1)) / CGFloat(columns)))
            let available = max(0.0, viewport.height - 44.0)
            let rows = max(1, Int(ceil(available / (tile + spacing))))
            return rows * columns
        }
        return MagnistraContentLayout.placeholderCount(
            in: view.bounds, top: magnistraSavedGrid ? 0.0 : 44.0)
    }

    // Only the empty visual slots are resized. Slots backing real posts are untouched.
    func resizeEmptyPlaceholderCoverage() {
        guard placeholderViews.contains(where: { $0.tag - placeholderTagBase >= posts.count }) else { return }
        let count = max(posts.count, initialPlaceholderCount)
        let extra = placeholderViews.map { $0.tag - placeholderTagBase }.filter { $0 >= count }
        for index in extra { removePlaceholder(for: index) }
        for index in posts.count..<count { addPlaceholder(for: index) }
    }

    func installInitialPlaceholders() {
        removeAllPlaceholders()

        placeholderColorOrder =
            Array(
                0..<placeholderColors.count
            )

        if placeholderColorOrder.count > 1 {
            var position =
                placeholderColorOrder.count -
                1

            while position > 0 {
                let swapIndex =
                    Int(
                        arc4random_uniform(
                            UInt32(
                                position +
                                1
                            )
                        )
                    )

                if swapIndex != position {
                    let temporary =
                        placeholderColorOrder[
                            position
                        ]

                    placeholderColorOrder[
                        position
                    ] =
                        placeholderColorOrder[
                            swapIndex
                        ]

                    placeholderColorOrder[
                        swapIndex
                    ] =
                        temporary
                }

                position -= 1
            }
        }

        for index in 0..<initialPlaceholderCount {
            addPlaceholder(
                for: index
            )
        }

        layoutGrid()
    }

    func addPlaceholder(
        for index: Int
    ) {
        let tag =
            placeholderTagBase +
            index

        if
            scrollView.viewWithTag(
                tag
            ) != nil
        {
            return
        }

        let placeholder =
            UIView(
                frame: CGRect.zero
            )

        placeholder.tag =
            tag

        placeholder.backgroundColor =
            placeholderColor(
                for: index
            )

        placeholder.isUserInteractionEnabled =
            false

        placeholderViews.append(
            placeholder
        )

        scrollView.addSubview(
            placeholder
        )
    }

    func removePlaceholder(
        for index: Int
    ) {
        let tag =
            placeholderTagBase +
            index

        if let view =
            scrollView.viewWithTag(
                tag
            )
        {
            view.removeFromSuperview()
        }

        placeholderViews =
            placeholderViews.filter {
                $0.tag != tag
            }
    }

    func removeAllPlaceholders() {
        for view in placeholderViews {
            view.removeFromSuperview()
        }

        placeholderViews.removeAll(
            keepingCapacity: true
        )
    }
}
