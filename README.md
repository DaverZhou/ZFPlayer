# ZFPlayer

**支持使用 Swift Package Manager（SPM）导入 ZFPlayer SDK，也可使用 CocoaPods。**

在 Xcode 中选择 **File → Add Package Dependencies…**，输入 `https://github.com/DaverZhou/ZFPlayer.git`，选择 **Exact Version** `5.0.0`，再把 `ZFPlayer` 产品添加到 App target。最低支持 iOS 15。

[SPM 接入步骤与 import 示例](#swift-package-manager-spm) · [CocoaPods 接入步骤](#cocoapods) · [Swift 播放示例](#play-a-video)

This repository is a maintenance fork of [renzifeng/ZFPlayer](https://github.com/renzifeng/ZFPlayer), the original iOS video playback library for standalone views and scrollable lists.

The [5.0.0 release tag](https://github.com/DaverZhou/ZFPlayer/tree/5.0.0) adds Swift Package Manager support and continues to support CocoaPods. Use this fork's Git URL for either integration. Version 5.0.0 requires iOS 15 or later and ships with the AVPlayer backend. See [installation instructions](#install-zfplayer) and the [4.x migration guide](#migrate-from-4x).

## Install ZFPlayer

### Swift Package Manager (SPM)

Use Xcode 15 or later. In Xcode, choose **File → Add Package Dependencies** and enter `https://github.com/DaverZhou/ZFPlayer.git`. Select **Exact Version**, enter `5.0.0`, and add the `ZFPlayer` product to your app target.

Swift imports:

```swift
import ZFPlayer
import ZFAVPlayer
import ZFControlView
```

Objective-C imports:

```objc
@import ZFPlayer;
@import ZFAVPlayer;
@import ZFControlView;
```

### CocoaPods

Add the fork URL and tag to your `Podfile`, then run `pod install`.

```ruby
pod 'ZFPlayer',
    :git => 'https://github.com/DaverZhou/ZFPlayer.git',
    :tag => '5.0.0',
    :subspecs => ['AVPlayer', 'ControlView']
```

Both subspecs depend on `ZFPlayer/Core`. If you use your own playback manager and controls, omit the subspec list to install just `Core`. For CocoaPods, the headers for all selected subspecs are in the `ZFPlayer` module.

## Play a video

### Standalone playback

Create an AVPlayer manager and attach it to your video container. In these examples, `self.player` is a retained view controller property. Use a `URL` in Swift or an `NSURL` in Objective-C for your MP4 or HLS stream.

**Swift**

```swift
let manager = ZFAVPlayerManager()
let player = ZFPlayerController(playerManager: manager, containerView: containerView)
player.controlView = ZFPlayerControlView()
self.player = player
player.assetURL = videoURL
```

**Objective-C**

```objc
ZFAVPlayerManager *manager = [ZFAVPlayerManager new];
self.player = [ZFPlayerController playerWithPlayerManager:manager
                                           containerView:containerView];
self.player.controlView = [ZFPlayerControlView new];
self.player.assetURL = videoURL;
```

### List playback

Set the video container's `tag` to `containerViewTag` in each reusable cell. Create the player once for the list, then call the last line with the selected video's index path and URL whenever playback should start.

**Swift**

```swift
let player = ZFPlayerController(
    scrollView: tableView,
    playerManager: ZFAVPlayerManager(),
    containerViewTag: containerViewTag
)
player.controlView = ZFPlayerControlView()
self.player = player
player.playTheIndexPath(indexPath, assetURL: videoURL)
```

**Objective-C**

```objc
ZFAVPlayerManager *manager = [ZFAVPlayerManager new];
self.player = [ZFPlayerController playerWithScrollView:tableView
                                        playerManager:manager
                                     containerViewTag:containerViewTag];
self.player.controlView = [ZFPlayerControlView new];
[self.player playTheIndexPath:indexPath assetURL:videoURL];
```

Custom playback managers conform to `ZFPlayerMediaPlayback`. Custom control views conform to `ZFPlayerMediaControl`.

## Migrate from 4.x

1. Set your app's minimum deployment target to iOS 15. Keep using 4.x if you support an earlier iOS version.
2. Replace the `ZFPlayer/ijkplayer` subspec with `ZFPlayer/AVPlayer`.
3. Replace `ZFIJKPlayerManager` with `ZFAVPlayerManager`. You can pass the new manager to the same `ZFPlayerController` initializer.
4. Remove `IJKFFOptions` and any FFmpeg-specific settings. Check that each stream plays with AVPlayer. For sources that require a different engine, supply a manager that conforms to `ZFPlayerMediaPlayback`.

## Run the example

Run `pod install` in `Example`, open `Example/ZFPlayer.xcworkspace`, and run the `ZFPlayer-Example` scheme. For a physical device, select your development team and an available bundle identifier in **Signing & Capabilities**.

## License

ZFPlayer was originally created by [任子丰](https://github.com/renzifeng). It is available under the [MIT license](LICENSE).
