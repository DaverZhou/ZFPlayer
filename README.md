# ZFPlayer

This repository is a maintenance fork of [renzifeng/ZFPlayer](https://github.com/renzifeng/ZFPlayer), the original iOS video playback library for standalone views and scrollable lists.

The [5.0.0 release tag](https://github.com/DaverZhou/ZFPlayer/tree/5.0.0) adds Swift Package Manager support and continues to support CocoaPods. Use this fork's Git URL for either integration. Version 5.0.0 requires iOS 15 or later and ships with the AVPlayer backend. See [installation instructions](#install-zfplayer) and the [4.x migration guide](#migrate-from-4x).

## Install ZFPlayer

### Swift Package Manager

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

With the modules above imported, create an AVPlayer manager and attach it to your video container. Retain the controller for as long as the view needs playback. Set `videoURL` to an `NSURL` for your MP4 or HLS stream.

```objc
ZFAVPlayerManager *manager = [ZFAVPlayerManager new];
self.player = [ZFPlayerController playerWithPlayerManager:manager
                                           containerView:containerView];
self.player.controlView = [ZFPlayerControlView new];
self.player.assetURL = videoURL;
```

For video in reusable cells, give the video container in each cell the same `containerViewTag`. Pass that tag when you create the controller, then start playback with the index path and URL for the selected video.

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
