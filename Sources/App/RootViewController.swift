// Overview: Root view controller: sets up the main tabs and handles status bar and fullscreen changes.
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

final class RootViewController:
    UITabBarController,
    UITabBarControllerDelegate
{
    private var magnistraIOS7StatusBackground: UIView? = nil
    private var nativePhotoPickerShowing = false
    private var magnistraWideTabBarSurface: UIImageView? = nil
    private var magnistraWideTabButtons: [UIButton] = []
    private var magnistraWideTabSize = CGSize.zero
    private var magnistraWideTabSelectedIndex = -1

    func showExistingStatusAbovePhotoPicker(_ showing: Bool) {
        guard nativePhotoPickerShowing != showing else { return }
        nativePhotoPickerShowing = showing
        let major = (UIDevice.current.systemVersion as NSString).integerValue
        if major == 5 || major == 6 {
            MagnistraLegacyClearStatusBarRenderer.shared
                .showRootStatusAbovePhotoPicker(showing, rootView: view)
            return
        }
        guard let window = view.window,
              let strip = magnistraIOS7StatusBackground else { return }
        let host: UIView = showing ? window : view
        if strip.superview !== host {
            strip.removeFromSuperview()
            host.addSubview(strip)
        }
        strip.frame = CGRect(x: 0.0, y: 0.0,
                            width: host.bounds.width, height: strip.bounds.height)
        host.bringSubviewToFront(strip)
    }

    private var magnistraReelsOwnsStatusRegion: Bool {
        guard !nativePhotoPickerShowing,
              let navigation = selectedViewController as? UINavigationController else { return false }
        return navigation.topViewController is MagnistraReelsViewController
    }

    private func magnistraRefreshStatusBackgrounds() {
        if magnistraReelsOwnsStatusRegion {
            MagnistraLegacyClearStatusBarRenderer.shared.hideStatusBackground()
            magnistraIOS7StatusBackground?.isHidden = true
            return
        }
        MagnistraLegacyClearStatusBarRenderer.shared.apply(on: view)
        magnistraSyncIOS6PlusStatusBackground()
    }

    private func magnistraSyncIOS6PlusStatusBackground() {
        // A navigation transition can temporarily report the old status state.
        if magnistraReelsOwnsStatusRegion {
            magnistraIOS7StatusBackground?.isHidden = true
            return
        }
        let major = (UIDevice.current.systemVersion as NSString).integerValue
        guard major >= 6 else { return }

        if major == 6 { return }

        guard let window = view.window else { return }
        let frame = UIApplication.shared.statusBarFrame
        let height = frame.height
        guard !UIApplication.shared.isStatusBarHidden,
              height >= 18.0 && height <= 24.0,
              window.bounds.width >= 240.0 else {
            magnistraIOS7StatusBackground?.isHidden = true
            return
        }
        let backingHost: UIView = nativePhotoPickerShowing ? window : view
        if let previous = magnistraIOS7StatusBackground,
           previous.superview !== backingHost {
            previous.removeFromSuperview()
            magnistraIOS7StatusBackground = nil
        }
        if magnistraIOS7StatusBackground == nil {
            let strip = UIView(frame: CGRect.zero)
            strip.backgroundColor = instaBlue()
            strip.isOpaque = true
            strip.isUserInteractionEnabled = false
            strip.autoresizingMask = [.flexibleWidth]
            backingHost.addSubview(strip)
            magnistraIOS7StatusBackground = strip
        }
        guard let strip = magnistraIOS7StatusBackground else { return }
        strip.backgroundColor = instaBlue()
        strip.frame = CGRect(x: 0, y: 0, width: backingHost.bounds.width, height: height)
        strip.isHidden = false
        if backingHost.subviews.last !== strip { backingHost.bringSubviewToFront(strip) }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if UIDevice.current.userInterfaceIdiom == .pad {
            updateApprovedTabSelection()
        }
        magnistraRefreshStatusBackgrounds()
    }

    private var magnistraFullscreenOwners = Set<ObjectIdentifier>()

    override var prefersStatusBarHidden: Bool {
        if (UIDevice.current.systemVersion as NSString).integerValue >= 7 {
            return !magnistraFullscreenOwners.isEmpty
        }

        return false
    }

    override var childForStatusBarHidden: UIViewController? { return nil }

    // UIKit may finish changing the status bar after a fullscreen view has gone.
    // Reconcile the visible hierarchy without replacing scroll offsets or insets.
    @objc private func magnistraRefreshAfterFullscreen() {
        let app = UIApplication.shared
        guard isViewLoaded, view.window != nil,
              app.applicationState == .active,
              !app.isStatusBarHidden,
              magnistraFullscreenOwners.isEmpty,
              presentedViewController == nil,
              !nativePhotoPickerShowing else { return }
        view.setNeedsLayout()
        if let navigation = selectedViewController as? UINavigationController,
           !navigation.isNavigationBarHidden,
           navigation.presentedViewController == nil {
            navigation.view.setNeedsLayout()
            if let visible = navigation.topViewController,
               visible.isViewLoaded, visible.view.window != nil {
                visible.view.setNeedsLayout()
                view.layoutIfNeeded()
                navigation.view.layoutIfNeeded()
                visible.view.layoutIfNeeded()
                NotificationCenter.default.post(
                    name: Notification.Name("MagnistraVisibleGeometryDidRefresh"),
                    object: visible.view)
            }
        } else {
            view.layoutIfNeeded()
        }
        magnistraRefreshStatusBackgrounds()
    }

    @objc private func magnistraScheduleGeometryRefresh(_ note: Notification) {
        magnistraScheduleGeometryRefresh()
    }

    private func magnistraScheduleGeometryRefresh() {
        NSObject.cancelPreviousPerformRequests(
            withTarget: self,
            selector: #selector(magnistraRefreshAfterFullscreen), object: nil)
        perform(#selector(magnistraRefreshAfterFullscreen),
                with: nil, afterDelay: 0.35)
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
        NSObject.cancelPreviousPerformRequests(withTarget: self)
    }

    @objc private func magnistraFullscreenStatusChanged(_ note: Notification) {
        guard let owner = note.object as? NSObject,
              let hidden = note.userInfo?["hidden"] as? Bool
        else { return }

        // The fullscreen notification is also emitted after Reels reappears.
        // Hide only the app-owned backgrounds, independent of OS status timing.
        if hidden && magnistraReelsOwnsStatusRegion {
            MagnistraLegacyClearStatusBarRenderer.shared.hideStatusBackground()
            magnistraIOS7StatusBackground?.isHidden = true
        }

        // Preserve the iOS 5/6 status-bar mechanism; only schedule a layout repair.
        guard (UIDevice.current.systemVersion as NSString).integerValue >= 7 else {
            if !hidden { magnistraScheduleGeometryRefresh() }
            return
        }
        let identifier = ObjectIdentifier(owner)
        let wasHidden = !magnistraFullscreenOwners.isEmpty
        if hidden {
            magnistraFullscreenOwners.insert(identifier)
        } else {
            magnistraFullscreenOwners.remove(identifier)
        }
        if wasHidden != !magnistraFullscreenOwners.isEmpty {
            setNeedsStatusBarAppearanceUpdate()
            magnistraSyncIOS6PlusStatusBackground()
        }
        if !hidden && magnistraFullscreenOwners.isEmpty {
            magnistraScheduleGeometryRefresh(note)
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        magnistraScheduleGeometryRefresh()
        if Bundle.main.bundleIdentifier == "com.zirka.magnistra" {

            UIApplication.shared.setStatusBarHidden(false, with: .none)
            UIApplication.shared.statusBarStyle = .lightContent
            magnistraApplyBlueNavigationBars(viewControllers)
            magnistraRefreshStatusBackgrounds()
            _ = magnistraOpenAuthIfNeeded()
        }
    }

    private var magnistraAuthPresented = false

    private func magnistraOpenAuthIfNeeded() -> Bool {
        guard !magnistraAuthPresented,
              Bundle.main.bundleIdentifier == "com.zirka.magnistra" else {
            return presentedViewController is MagnistraInitialAuthViewController
        }
        if MagnistraV2SessionCache.snapshot() != nil { return false }
        if let dir = NSSearchPathForDirectoriesInDomains(.documentDirectory, .userDomainMask, true).first {
            let file = (dir as NSString).appendingPathComponent("MagnistraSession.mgsession")
            if let bytes = try? Data(contentsOf: URL(fileURLWithPath: file)),
               let object = try? JSONSerialization.jsonObject(with: bytes, options: []),
               let session = object as? [String: Any],
               session["format"] as? String == "magnistra-session-v1",
               session["profile"] is [String: Any],
               let cookies = session["cookies"] as? [[String: Any]], !cookies.isEmpty {
                return false
            }
        }
        magnistraAuthPresented = true
        let screen = MagnistraInitialAuthViewController()
        let mgxSystemMajor = (UIDevice.current.systemVersion as NSString).integerValue
        if mgxSystemMajor == 5 || mgxSystemMajor == 6 {
            let setter = NSSelectorFromString("setWantsFullScreenLayout:")
            if screen.responds(to: setter) {
                screen.setValue(NSNumber(value: true), forKey: "wantsFullScreenLayout")
            }
        }
        screen.modalPresentationStyle = .fullScreen
        present(screen, animated: false, completion: nil)
        return true
    }

    override var preferredStatusBarStyle: UIStatusBarStyle {
        if #available(iOS 7.0, *) { return .lightContent }
        return .lightContent
    }

    override var childForStatusBarStyle: UIViewController? { return nil }

    private func applyApprovedTabBarLayout() {

        tabBar.clipsToBounds = true
        if let items = tabBar.items {
            for item in items {
                item.title = nil
                item.imageInsets = UIEdgeInsets(
                    top: 7.0, left: 0.0, bottom: -7.0, right: 0.0
                )
                item.titlePositionAdjustment = UIOffset(
                    horizontal: 0.0, vertical: 100.0
                )
            }
        }
    }

    private func updateApprovedTabSelection() {

        if UIDevice.current.userInterfaceIdiom == .pad {
            magnistraLayoutWideTabBar()
            return
        }

        tabBar.backgroundImage = magnistraMatchedInboxTabBackground()
        tabBar.selectionIndicatorImage = selectedIndex == 2
            ? magnistraInboxSelectedDarkImage()
            : MagnistraApprovedAssets.darkSelection
    }

    // Keep UIKit's tab bar/controller for its lifecycle and navigation geometry.
    // On iPad its legacy item layout is centered rather than distributed.
    // Render the same five iPhone items over it with full-width touch regions.
    private func magnistraLayoutWideTabBar() {
        guard tabBar.bounds.width > 1.0, tabBar.bounds.height > 1.0,
              let controllers = viewControllers, controllers.count == 5 else { return }

        let surface: UIImageView
        if let existing = magnistraWideTabBarSurface {
            surface = existing
        } else {
            let created = UIImageView(image: magnistraMatchedInboxTabBackground())
            created.contentMode = .scaleToFill
            created.isUserInteractionEnabled = true
            created.isOpaque = true
            created.backgroundColor = UIColor.black
            // UIKit may reorder its own item/selection layers after a tab change.
            // Keep the approved surface above them, inside the native bar so its
            // visibility and navigation transitions still follow UIKit.
            created.layer.zPosition = 1000.0
            created.clipsToBounds = true
            created.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            let labels = ["Home", "Explore", "Direct", "Activity", "Profile"]
            for index in 0..<controllers.count {
                let button = UIButton(type: .custom)
                button.tag = index
                button.accessibilityLabel = labels[index]
                button.adjustsImageWhenHighlighted = false
                button.adjustsImageWhenDisabled = false
                button.imageView?.contentMode = .center
                // Custom buttons already display the approved bitmap assets as supplied.
                // No UIImage rendering-mode API: it is unavailable on iOS 5 and 6.
                let normal = magnistraApprovedTabIcon(index, selected: false)
                let active = magnistraApprovedTabIcon(index, selected: true)
                button.setImage(normal, for: .normal)
                button.setImage(active, for: .selected)
                button.setImage(active, for: [.selected, .highlighted])
                button.setBackgroundImage(index == 2
                    ? magnistraInboxSelectedDarkImage()
                    : MagnistraApprovedAssets.darkSelection, for: .selected)
                button.addTarget(self, action: #selector(magnistraWideTabTapped(_:)),
                                 for: .touchUpInside)
                created.addSubview(button)
                magnistraWideTabButtons.append(button)
            }
            tabBar.addSubview(created)
            magnistraWideTabBarSurface = created
            surface = created
        }
        if surface.superview !== tabBar { tabBar.addSubview(surface) }
        let size = tabBar.bounds.size
        if magnistraWideTabSize != size || surface.frame != tabBar.bounds {
            surface.frame = tabBar.bounds
            for index in 0..<magnistraWideTabButtons.count {
                let left = floor(size.width * CGFloat(index) / 5.0)
                let right = index == 4 ? size.width
                    : floor(size.width * CGFloat(index + 1) / 5.0)
                magnistraWideTabButtons[index].frame = CGRect(
                    x: left, y: 0.0, width: right - left, height: size.height)
            }
            magnistraWideTabSize = size
        }
        if magnistraWideTabSelectedIndex != selectedIndex {
            for button in magnistraWideTabButtons {
                button.isSelected = button.tag == selectedIndex
            }
            magnistraWideTabSelectedIndex = selectedIndex
        }
        // The native controller remains responsible for selectedIndex and child
        // lifecycles, but its item views must not render or receive touches here.
        for nativeView in tabBar.subviews where nativeView !== surface {
            if nativeView.alpha != 0.0 { nativeView.alpha = 0.0 }
            if nativeView.isUserInteractionEnabled {
                nativeView.isUserInteractionEnabled = false
            }
        }
        if tabBar.subviews.last !== surface { tabBar.bringSubviewToFront(surface) }
    }

    @objc private func magnistraWideTabTapped(_ sender: UIButton) {
        guard let controllers = viewControllers,
              sender.tag >= 0, sender.tag < controllers.count else { return }
        let index = sender.tag
        let controller = controllers[index]
        if index == selectedIndex,
           let navigation = controller as? UINavigationController,
           navigation.viewControllers.count > 1 {
            _ = navigation.popToRootViewController(animated: true)
            updateApprovedTabSelection()
            return
        }
        selectedIndex = index
        // Programmatic selection does not send the user-selection delegate callback.
        // Reuse the existing callback, including the re-tap-to-top behavior.
        tabBarController(self, didSelect: controller)
    }

    private var previouslySelectedTab = 0

    func tabBarController(_ tabBarController: UITabBarController,
                          didSelect viewController: UIViewController) {
        let index = tabBarController.selectedIndex
        if index == previouslySelectedTab,
           let navigation = viewController as? UINavigationController,
           navigation.viewControllers.count == 1 {
            switch index {
            case 0:
                (navigation.topViewController as? HomeViewController)?
                    .magnistraReturnToTop()
            case 1:
                (navigation.topViewController as? ExploreViewController)?
                    .magnistraReturnToTop()
            case 4:
                (navigation.topViewController as? ProfileViewController)?
                    .magnistraReturnToTop()
            default:
                break
            }
        }
        previouslySelectedTab = index
        updateApprovedTabSelection()
        magnistraApplyBlueNavigationBars(viewControllers)
        magnistraRefreshStatusBackgrounds()

    }

    override func viewDidLoad() {
        super.viewDidLoad()

        let legacyStatusMajor = (UIDevice.current.systemVersion as NSString).integerValue
        if legacyStatusMajor == 5 || legacyStatusMajor == 6 {
            let setter = NSSelectorFromString("setWantsFullScreenLayout:")

            if responds(to: setter) {
                setValue(NSNumber(value: true), forKey: "wantsFullScreenLayout")
            } else {
                NSLog("MAGNISTRA_LEGACY_STATUS_FULLSCREEN_UNAVAILABLE")
            }
        }
        if Bundle.main.bundleIdentifier == "com.zirka.magnistra" {
            _ = MagnistraV2SessionCache.restoreIfAvailable()
        }
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(magnistraFullscreenStatusChanged(_:)),
            name: Notification.Name("MagnistraFullscreenStatusBarChanged"),
            object: nil)
        NotificationCenter.default.addObserver(
            self, selector: #selector(magnistraScheduleGeometryRefresh(_:)),
            name: UIApplication.didBecomeActiveNotification, object: nil)
        NotificationCenter.default.addObserver(
            self, selector: #selector(magnistraScheduleGeometryRefresh(_:)),
            name: UIApplication.didChangeStatusBarFrameNotification, object: nil)
        magnistraApplyFlatTopBarButtonAppearance()
        view.backgroundColor = instaBlue()

        if #available(iOS 7.0, *) {
            UIApplication.shared.statusBarStyle = .lightContent
        } else {
            UIApplication.shared.statusBarStyle =
                UIStatusBarStyle(rawValue: 1) ?? .default
        }

        let home =
            MagnistraSectionNavigationController(
                rootViewController:
                    HomeViewController()
            )

        let explore =
            MagnistraSectionNavigationController(
                rootViewController:
                    ExploreViewController()
            )

        let direct =
            MagnistraSectionNavigationController(
                rootViewController:
                    DirectViewController()
            )

        let activity =
            MagnistraSectionNavigationController(
                rootViewController:
                    ActivityViewController()
            )

        let profile =
            MagnistraSectionNavigationController(
                rootViewController:
                    ProfileViewController()
            )

        let controllers = [
            home,
            explore,
            direct,
            activity,
            profile
        ]

        let flatNavigationBackground =
            magnistraFlatBarImage(instaBlue())

        for controller in controllers {

            if #available(iOS 7.0, *) {
                controller.navigationBar.isTranslucent = false
                let magnistraIOS5BarTintCompatColor0 = instaBlue()
                if controller.navigationBar.responds(to: NSSelectorFromString("setBarTintColor:")) {
                    controller.navigationBar.barTintColor = magnistraIOS5BarTintCompatColor0
                } else if controller.navigationBar.responds(to: NSSelectorFromString("setTintColor:")) {
                    controller.navigationBar.setValue(magnistraIOS5BarTintCompatColor0, forKey: "tintColor")
                }
                controller.navigationBar.backgroundColor = instaBlue()
            }

            if #available(iOS 7.0, *) {
                controller.navigationBar.tintColor = UIColor.white
            } else {
                controller.navigationBar.tintColor = instaBlue()
            }
            controller.navigationBar.setBackgroundImage(
                flatNavigationBackground,
                for: .default
            )
        }

        home.tabBarItem =
            UITabBarItem(
                title: "Home",
                image:
                    magnistraApprovedTabIcon(0, selected: false),
                tag: 0
            )

        explore.tabBarItem =
            UITabBarItem(
                title: "Explore",
                image:
                    magnistraApprovedTabIcon(1, selected: false),
                tag: 1
            )

        direct.tabBarItem =
            UITabBarItem(
                title: "Direct",
                image:
                    magnistraApprovedTabIcon(2, selected: false),
                tag: 2
            )

        activity.tabBarItem =
            UITabBarItem(
                title: "Activity",
                image:
                    magnistraApprovedTabIcon(3, selected: false),
                tag: 3
            )

        profile.tabBarItem =
            UITabBarItem(
                title: "Profile",
                image:
                    magnistraApprovedTabIcon(4, selected: false),
                tag: 4
            )

        // Native item images are transparent on iPad even if UIKit recreates
        // its views after selecting a controller. The custom buttons retain
        // their original approved artwork. iPhone uses the original path.
        let wideTabBlank: UIImage?
        if UIDevice.current.userInterfaceIdiom == .pad {
            UIGraphicsBeginImageContextWithOptions(CGSize(width: 1.0, height: 1.0), false, 1.0)
            wideTabBlank = UIGraphicsGetImageFromCurrentImageContext()
            UIGraphicsEndImageContext()
        } else {
            wideTabBlank = nil
        }

        let finishedImageSelector =
            NSSelectorFromString(
                "setFinishedSelectedImage:withFinishedUnselectedImage:"
            )

        let labels = [
            "Home",
            "Explore",
            "Direct",
            "Activity",
            "Profile"
        ]

        for index in
            0..<controllers.count
        {
            let item =
                controllers[
                    index
                ].tabBarItem!

            let normalImage:
                UIImage

            let selectedImage:
                UIImage

            normalImage = wideTabBlank ?? magnistraApprovedTabIcon(index, selected: false)
            selectedImage = wideTabBlank ?? magnistraApprovedTabIcon(index, selected: true)

            item.title =
                labels[index]

            item.image =
                normalImage

            if item.responds(
                to:
                    finishedImageSelector
            ) {
                _ =
                    item.perform(
                        finishedImageSelector,
                        with:
                            selectedImage,
                        with:
                            normalImage
                    )
            }
        }

        viewControllers =
            controllers

        if #available(iOS 7.0, *) {

        } else {
            tabBar.barStyle =
                .black
        }

        tabBar.tintColor =
            UIColor.white

        tabBar.backgroundImage = magnistraMatchedInboxTabBackground()
        if let blank = wideTabBlank {
            tabBar.selectionIndicatorImage = blank
        }
        if tabBar.responds(to: NSSelectorFromString("setTranslucent:")) {
            tabBar.isTranslucent = false
        }
        applyApprovedTabBarLayout()

        selectedIndex = 0
        delegate = self
        updateApprovedTabSelection()
    }
}

