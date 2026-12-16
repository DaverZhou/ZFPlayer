# ZFPlayer

ZFPlayer is an AVPlayer-based iOS library for standalone and list video playback. This repository is a maintenance fork of [renzifeng/ZFPlayer](https://github.com/renzifeng/ZFPlayer).

Version [5.0.1](https://github.com/DaverZhou/ZFPlayer/tree/5.0.1) supports **Swift Package Manager (SPM)** and **CocoaPods**. The minimum deployment target is iOS 15.

## Installation

### Swift Package Manager (SPM)

Use Xcode 15 or later.

1. In Xcode, open **File > Add Package Dependencies**.
2. Enter `https://github.com/DaverZhou/ZFPlayer.git`.
3. Set the dependency rule to **Exact Version** and enter `5.0.1`.
4. Add the `ZFPlayer` product to your app target.

In Swift, import the three modules.

```swift
import ZFPlayer
import ZFAVPlayer
import ZFControlView
```

In Objective-C, use `@import ZFPlayer;`, `@import ZFAVPlayer;`, and `@import ZFControlView;`.

### CocoaPods

Add the following dependency to your app target in the `Podfile`, then run `pod install`.

```ruby
pod 'ZFPlayer',
    :git => 'https://github.com/DaverZhou/ZFPlayer.git',
    :tag => '5.0.1',
    :subspecs => ['AVPlayer', 'ControlView']
```

With CocoaPods, import `ZFPlayer` in Swift or use `@import ZFPlayer;` in Objective-C. Both subspecs depend on `Core`.

## Playback examples

### Standalone playback

Pass the view that displays the video as `containerView` and an MP4 or HLS URL as `videoURL`. Keep a strong reference to the controller in your view controller's `player` property.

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

Give the video container in every reusable cell the same `tag` and pass that value as `containerViewTag`. Create one player for the list. To start a video, call `playTheIndexPath` with its index path and URL.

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
2. If you use the CocoaPods `ZFPlayer/ijkplayer` subspec, switch to `ZFPlayer/AVPlayer`.
3. Replace `ZFIJKPlayerManager` with `ZFAVPlayerManager`. You can pass the new manager to the same `ZFPlayerController` initializer.
4. Remove `IJKFFOptions` and any FFmpeg-specific settings. Check that each stream plays with AVPlayer. For sources that require a different engine, supply a manager that conforms to `ZFPlayerMediaPlayback`.

## Run the example

1. Run `pod install` in [`Example`](Example).
2. Open `Example/ZFPlayer.xcworkspace`.
3. Select the `ZFPlayer-Example` scheme and run it on an iOS simulator. For a physical device, set your team and bundle identifier in **Signing & Capabilities** before running.

## License

ZFPlayer is available under the [MIT license](LICENSE).
