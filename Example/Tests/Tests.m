//
//  ZFPlayerTests.m
//  ZFPlayerTests
//
//  Created by renzifeng on 05/23/2018.
//  Copyright (c) 2018 renzifeng. All rights reserved.
//

@import XCTest;
#import <ZFPlayer/ZFAVPlayerManager.h>
#import <ZFPlayer/UIScrollView+ZFPlayer.h>
#import <ZFPlayer/ZFPlayerController.h>
#import <ZFPlayer/ZFPlayerControlView.h>
#import <ZFPlayer/ZFUtilities.h>
#import <ZFPlayer/ZFSliderView.h>
#import <ZFPlayer/ZFPlayerNotification.h>
#import <ZFPlayer/ZFLandscapeRotationManager_iOS15.h>

@interface ZFPlayerControlView (FullscreenTests)
- (void)showControlViewWithAnimated:(BOOL)animated;
- (void)hideControlViewWithAnimated:(BOOL)animated;
@end

@interface PlaybackTableDataSource : NSObject <UITableViewDataSource>
@end

@implementation PlaybackTableDataSource

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return 10;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"video"];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"video"];
        UIView *container = [[UIView alloc] initWithFrame:cell.contentView.bounds];
        container.tag = 110;
        container.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [cell.contentView addSubview:container];
    }
    return cell;
}

@end

@interface Tests : XCTestCase
@end

@implementation Tests

- (void)testSeekFromReplacedItemCompletesAsCancelled {
    ZFAVPlayerManager *manager = [ZFAVPlayerManager new];
    manager.shouldAutoPlay = NO;
    manager.assetURL = [NSURL fileURLWithPath:@"/zfplayer-missing-a.mp4"];
    XCTestExpectation *cancelled = [self expectationWithDescription:@"Old seek cancelled"];
    cancelled.assertForOverFulfill = YES;
    [manager seekToTime:0 completionHandler:^(BOOL finished) {
        XCTAssertFalse(finished);
        XCTAssertTrue(NSThread.isMainThread);
        XCTAssertEqualObjects(manager.assetURL.lastPathComponent, @"zfplayer-missing-b.mp4");
        [cancelled fulfill];
    }];
    manager.assetURL = [NSURL fileURLWithPath:@"/zfplayer-missing-b.mp4"];
    [self waitForExpectations:@[cancelled] timeout:2];
    [manager stop];
}

- (void)testInvalidListIndexDoesNotScrollOrReturnACell {
    UITableView *table = [UITableView new];
    NSIndexPath *indexPath = [NSIndexPath indexPathForRow:1 inSection:1];
    XCTAssertNil([table zf_getCellForIndexPath:indexPath]);
    XCTAssertNoThrow([table zf_scrollToRowAtIndexPath:indexPath atScrollPosition:ZFPlayerScrollViewScrollPositionTop animated:NO completionHandler:^{
        XCTFail(@"Invalid index path triggered the scroll callback");
    }]);
}

- (void)testLocalPlaybackSurvivesFullscreenRoundTrip {
    NSURL *URL = [[NSBundle bundleForClass:self.class] URLForResource:@"PlaybackFixture" withExtension:@"mp4"];
    XCTAssertNotNil(URL);
    XCTAssertNotNil([ZFUtilities imageNamed:@"ZFPlayer_play"]);
    UIWindow *window = nil;
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if ([scene isKindOfClass:UIWindowScene.class]) {
            window = ((UIWindowScene *)scene).windows.firstObject;
            if (window.rootViewController) break;
        }
    }
    XCTAssertNotNil(window.rootViewController);
    UIView *container = [[UIView alloc] initWithFrame:CGRectMake(0, 80, 320, 180)];
    [window.rootViewController.view addSubview:container];
    ZFAVPlayerManager *manager = [ZFAVPlayerManager new];
    ZFPlayerController *controller = [[ZFPlayerController alloc] initWithPlayerManager:manager containerView:container];
    ZFPlayerControlView *controls = [ZFPlayerControlView new];
    controls.prepareShowControlView = YES;
    controls.showCustomStatusBar = YES;
    controls.autoHiddenTimeInterval = 10;
    controller.controlView = controls;
    XCTestExpectation *playing = [self expectationWithDescription:@"Visible playback advances"];
    controller.playerPlayTimeChanged = ^(id<ZFPlayerMediaPlayback> player, NSTimeInterval time, NSTimeInterval duration) {
        if (time > 0.2 && manager.avPlayerLayer.readyForDisplay) [playing fulfill];
    };
    playing.assertForOverFulfill = NO;
    controller.assetURL = URL;
    [self waitForExpectations:@[playing] timeout:6];
    controller.playerPlayTimeChanged = nil;
    AVPlayerItem *item = manager.playerItem;
    [controls showTitle:@"Fullscreen playback" coverImage:[UIImage new] fullScreenMode:ZFFullScreenModeLandscape];
    [controls showControlViewWithAnimated:NO];

    XCTestExpectation *rotated = [self expectationWithDescription:@"Full screen finishes"];
    UIInterfaceOrientation initialOrientation = window.windowScene.interfaceOrientation;
    UIView *topToolView = controls.landScapeControlView.topToolView;
    [controller enterFullScreen:YES animated:YES completion:^{
        XCTAssertTrue(controller.isFullScreen);
        XCTAssertFalse(topToolView.hidden);
        if (@available(iOS 16.0, *)) {
            XCTAssertNotEqual(manager.view.window, window);
            if (UIInterfaceOrientationIsLandscape(initialOrientation)) {
                XCTAssertEqual(controller.orientationObserver.currentOrientation, initialOrientation);
                XCTAssertTrue(CGAffineTransformIsIdentity(manager.view.superview.transform));
            }
        } else {
            XCTAssertEqual(manager.view.window, window);
        }
        XCTAssertEqual(manager.view.window.windowScene, window.windowScene);
        XCTAssertEqual(manager.playerItem, item);
        [rotated fulfill];
    }];
    if (@available(iOS 16.0, *)) {
        if (!UIInterfaceOrientationIsLandscape(initialOrientation) && window.windowScene.interfaceOrientation == initialOrientation) {
            XCTAssertTrue(topToolView.hidden);
        }
    }
    [self waitForExpectations:@[rotated] timeout:4];
    UIButton *backButton = [controls.landScapeControlView valueForKey:@"backBtn"];
    UILabel *titleLabel = [controls.landScapeControlView valueForKey:@"titleLabel"];
    // Upstream #1355 reported that full screen immediately reverted to portrait.
    XCTestExpectation *stayedLandscape = [self expectationWithDescription:@"Full screen remains active after rotation"];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        XCTAssertTrue(controller.isFullScreen);
        XCTAssertEqual(manager.playerItem, item);
        UIView *playerView = manager.view;
        XCTAssertGreaterThan(CGRectGetWidth(playerView.bounds), CGRectGetHeight(playerView.bounds));
        CGRect frameInWindow = [playerView convertRect:playerView.bounds toView:playerView.window];
        XCTAssertEqualWithAccuracy(CGRectGetWidth(frameInWindow), CGRectGetWidth(playerView.window.bounds), 1);
        XCTAssertEqualWithAccuracy(CGRectGetHeight(frameInWindow), CGRectGetHeight(playerView.window.bounds), 1);
        [stayedLandscape fulfill];
    });
    [self waitForExpectations:@[stayedLandscape] timeout:3];

    UIWindow *fullscreenWindow = manager.view.window;
    CGRect safeBounds = UIEdgeInsetsInsetRect(fullscreenWindow.bounds, fullscreenWindow.safeAreaInsets);
    CGRect initialBackFrame = [backButton convertRect:backButton.bounds toView:fullscreenWindow];
    CGRect initialTitleFrame = [titleLabel convertRect:titleLabel.bounds toView:fullscreenWindow];
    XCTAssertTrue(CGRectContainsRect(safeBounds, initialBackFrame));
    XCTAssertTrue(CGRectContainsRect(safeBounds, initialTitleFrame));

    [controls hideControlViewWithAnimated:NO];
    XCTestExpectation *controlsShownAgain = [self expectationWithDescription:@"Fullscreen controls reopen in the same position"];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC / 4), dispatch_get_main_queue(), ^{
        [controls showControlViewWithAnimated:NO];
        CGPoint backCenter = CGPointMake(CGRectGetMidX(backButton.bounds), CGRectGetMidY(backButton.bounds));
        CGPoint tap = [backButton convertPoint:backCenter toView:fullscreenWindow];
        XCTAssertTrue(CGRectEqualToRect(initialBackFrame, [backButton convertRect:backButton.bounds toView:fullscreenWindow]));
        XCTAssertTrue(CGRectEqualToRect(initialTitleFrame, [titleLabel convertRect:titleLabel.bounds toView:fullscreenWindow]));
        XCTAssertEqual([fullscreenWindow hitTest:tap withEvent:nil], backButton);
        [controlsShownAgain fulfill];
    });
    [self waitForExpectations:@[controlsShownAgain] timeout:2];
    if (@available(iOS 16.0, *)) {
        UIView *playerView = manager.view;
        CGPoint origin = [playerView convertPoint:CGPointZero toView:window];
        CGPoint right = [playerView convertPoint:CGPointMake(1, 0) toView:window];
        controller.orientationWillChange = ^(ZFPlayerController *player, BOOL fullScreen) {
            if (fullScreen) return;
            XCTAssertEqual(playerView.window, window);
            XCTAssertEqualWithAccuracy(playerView.transform.a, right.x - origin.x, 0.01);
            XCTAssertEqualWithAccuracy(playerView.transform.b, right.y - origin.y, 0.01);
        };
    }
    XCTestExpectation *returned = [self expectationWithDescription:@"Inline playback returns"];
    controller.orientationDidChanged = ^(ZFPlayerController *player, BOOL fullScreen) {
        if (fullScreen) return;
        XCTAssertFalse(player.isFullScreen);
        XCTAssertEqual(manager.view.superview, container);
        XCTAssertTrue(CGAffineTransformIsIdentity(manager.view.transform));
        XCTAssertTrue(CGRectEqualToRect(manager.view.frame, container.bounds));
        XCTAssertEqual(manager.playerItem, item);
        XCTAssertTrue(window.isKeyWindow);
        [returned fulfill];
    };
    [backButton sendActionsForControlEvents:UIControlEventTouchUpInside];
    [self waitForExpectations:@[returned] timeout:4];
    controller.orientationWillChange = nil;
    controller.orientationDidChanged = nil;
    [controller stop];
    [container removeFromSuperview];
}

- (void)testPlaylistAdvancesThroughDuplicateURLs {
    ZFAVPlayerManager *manager = [ZFAVPlayerManager new];
    manager.shouldAutoPlay = NO;
    ZFPlayerController *controller = [[ZFPlayerController alloc] initWithPlayerManager:manager containerView:[UIView new]];
    NSURL *a = [NSURL fileURLWithPath:@"/a.mp4"];
    NSURL *b = [NSURL fileURLWithPath:@"/b.mp4"];
    controller.assetURLs = @[a, a, b];
    [controller playTheIndex:0];
    [controller playTheNext];
    XCTAssertEqual(controller.currentPlayIndex, 1);
    [controller playTheNext];
    XCTAssertEqualObjects(controller.assetURL, b);
    [controller playThePrevious];
    XCTAssertEqual(controller.currentPlayIndex, 1);
    [controller stop];
}

- (void)testNaturalEndClearsPlayingBeforeCompletion {
    ZFAVPlayerManager *manager = [ZFAVPlayerManager new];
    XCTestExpectation *ended = [self expectationWithDescription:@"Video reached its end"];
    manager.playerDidToEnd = ^(id<ZFPlayerMediaPlayback> player) {
        XCTAssertFalse(player.isPlaying);
        XCTAssertEqual(player.playState, ZFPlayerPlayStatePlayStopped);
        [ended fulfill];
    };
    manager.assetURL = [[NSBundle bundleForClass:self.class] URLForResource:@"PlaybackFixture" withExtension:@"mp4"];
    [self waitForExpectations:@[ended] timeout:8];
    [manager stop];
}

- (void)postInterruption:(AVAudioSessionInterruptionType)type {
    [NSNotificationCenter.defaultCenter postNotificationName:AVAudioSessionInterruptionNotification
                                                       object:AVAudioSession.sharedInstance
                                                     userInfo:@{AVAudioSessionInterruptionTypeKey: @(type),
                                                                AVAudioSessionInterruptionOptionKey: @(AVAudioSessionInterruptionOptionShouldResume)}];
    XCTestExpectation *processed = [self expectationWithDescription:@"Interruption delivered"];
    dispatch_async(dispatch_get_main_queue(), ^{ [processed fulfill]; });
    [self waitForExpectations:@[processed] timeout:2];
}

- (void)testInterruptionResumesUnlessPlaybackWasManuallyPaused {
    ZFAVPlayerManager *manager = [ZFAVPlayerManager new];
    ZFPlayerController *controller = [[ZFPlayerController alloc] initWithPlayerManager:manager containerView:[UIView new]];
    controller.pauseWhenAppResignActive = NO;
    controller.customAudioSession = YES;
    controller.assetURL = [[NSBundle bundleForClass:self.class] URLForResource:@"PlaybackFixture" withExtension:@"mp4"];
    XCTAssertTrue(manager.isPlaying);

    [self postInterruption:AVAudioSessionInterruptionTypeBegan];
    XCTAssertFalse(manager.isPlaying);
    [self postInterruption:AVAudioSessionInterruptionTypeEnded];
    XCTAssertTrue(manager.isPlaying);

    [self postInterruption:AVAudioSessionInterruptionTypeBegan];
    XCTAssertFalse(manager.isPlaying);
    [manager pause];
    [self postInterruption:AVAudioSessionInterruptionTypeEnded];
    XCTAssertFalse(manager.isPlaying);
    [controller stop];
}

- (void)testLegacyFullscreenUsesLandscapeContainerAndReturnsInline {
    UIWindow *window = nil;
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if ([scene isKindOfClass:UIWindowScene.class]) {
            window = ((UIWindowScene *)scene).windows.firstObject;
            if (window.rootViewController) break;
        }
    }
    XCTAssertNotNil(window.rootViewController);
    UIView *inlineContainer = [[UIView alloc] initWithFrame:CGRectMake(0, 80, 320, 180)];
    [window.rootViewController.view addSubview:inlineContainer];
    ZFAVPlayerManager *manager = [ZFAVPlayerManager new];
    UIView *player = manager.view;
    [inlineContainer addSubview:player];
    ZFLandscapeRotationManager_iOS15 *rotation = [ZFLandscapeRotationManager_iOS15 new];
    [rotation updateRotateView:manager.view containerView:inlineContainer];
    for (NSNumber *value in @[@(UIInterfaceOrientationLandscapeLeft), @(UIInterfaceOrientationLandscapeRight), @(UIInterfaceOrientationPortrait)]) {
        UIInterfaceOrientation orientation = value.integerValue;
        XCTestExpectation *completed = [self expectationWithDescription:@"Rotation completes"];
        [rotation rotateToOrientation:orientation animated:NO completion:^{
            XCTAssertEqual(player.window, window);
            XCTAssertTrue(window.isKeyWindow);
            if (UIInterfaceOrientationIsLandscape(orientation)) {
                XCTAssertGreaterThan(player.bounds.size.width, player.bounds.size.height);
                XCTAssertNotEqual(player.superview, inlineContainer);
            } else {
                XCTAssertEqual(player.superview, inlineContainer);
                XCTAssertTrue(CGRectEqualToRect(player.frame, inlineContainer.bounds));
            }
            [completed fulfill];
        }];
        [self waitForExpectations:@[completed] timeout:2];
    }
    [inlineContainer removeFromSuperview];
}

- (void)testFailedPlaybackPublishesConsistentState {
    ZFAVPlayerManager *manager = [ZFAVPlayerManager new];
    XCTestExpectation *failed = [self expectationWithDescription:@"Missing media fails"];
    manager.playerPlayStateChanged = ^(id<ZFPlayerMediaPlayback> player, ZFPlayerPlaybackState state) {
        if (state == ZFPlayerPlayStatePlayFailed) XCTAssertFalse(player.isPlaying);
    };
    manager.playerPlayFailed = ^(id<ZFPlayerMediaPlayback> player, id error) {
        XCTAssertNotNil(error);
        XCTAssertFalse(player.isPlaying);
        [failed fulfill];
    };
    manager.assetURL = [NSURL fileURLWithPath:@"/zfplayer-missing.mp4"];
    [self waitForExpectations:@[failed] timeout:5];
    [manager stop];
}

- (void)testVolumeMuteAndScalingSurviveSourceReplacement {
    ZFAVPlayerManager *manager = [ZFAVPlayerManager new];
    NSURL *URL = [[NSBundle bundleForClass:self.class] URLForResource:@"PlaybackFixture" withExtension:@"mp4"];
    manager.shouldAutoPlay = NO;
    manager.volume = 0.25;
    manager.muted = YES;
    manager.scalingMode = ZFPlayerScalingModeAspectFill;
    for (NSInteger item = 0; item < 3; item++) {
        manager.assetURL = URL;
        XCTAssertEqualWithAccuracy(manager.player.volume, 0.25, 0.001);
        XCTAssertTrue(manager.player.isMuted);
        XCTAssertEqualObjects(manager.avPlayerLayer.videoGravity, AVLayerVideoGravityResizeAspectFill);
    }
    [manager stop];
}

- (void)testPauseSeekResumeAtSelectedRate {
    ZFAVPlayerManager *manager = [ZFAVPlayerManager new];
    manager.shouldAutoPlay = NO;
    XCTestExpectation *ready = [self expectationWithDescription:@"Media ready"];
    manager.playerReadyToPlay = ^(id<ZFPlayerMediaPlayback> player, NSURL *URL) { [ready fulfill]; };
    manager.assetURL = [[NSBundle bundleForClass:self.class] URLForResource:@"PlaybackFixture" withExtension:@"mp4"];
    [self waitForExpectations:@[ready] timeout:6];
    XCTAssertFalse(manager.isPlaying);
    [manager play];
    [manager pause];
    XCTAssertEqual(manager.playState, ZFPlayerPlayStatePaused);
    XCTestExpectation *seek = [self expectationWithDescription:@"Seek while paused"];
    [manager seekToTime:1.5 completionHandler:^(BOOL finished) {
        XCTAssertTrue(finished);
        XCTAssertEqualWithAccuracy(manager.currentTime, 1.5, 0.08);
        XCTAssertFalse(manager.isPlaying);
        [seek fulfill];
    }];
    [self waitForExpectations:@[seek] timeout:5];
    manager.rate = 1.5;
    [manager play];
    XCTAssertEqualWithAccuracy(manager.player.rate, 1.5, 0.001);
    [manager stop];
    XCTAssertFalse(manager.isPlaying);
    XCTAssertFalse(manager.isPreparedToPlay);
}

- (void)testRepeatedNotificationRegistrationDeliversInterruptionOnce {
    ZFPlayerNotification *notification = [ZFPlayerNotification new];
    __block NSUInteger received = 0;
    notification.audioInterruptionCallback = ^(AVAudioSessionInterruptionType type) { received++; };
    [notification addNotification];
    [notification addNotification];
    [self postInterruption:AVAudioSessionInterruptionTypeBegan];
    XCTAssertEqual(received, 1U);
    [notification removeNotification];
    [self postInterruption:AVAudioSessionInterruptionTypeEnded];
    XCTAssertEqual(received, 1U);
}

- (void)testStoppingClearsPlayingBeforeStateCallback {
    ZFAVPlayerManager *manager = [ZFAVPlayerManager new];
    manager.assetURL = [[NSBundle bundleForClass:self.class] URLForResource:@"PlaybackFixture" withExtension:@"mp4"];
    XCTAssertTrue(manager.isPlaying);
    XCTestExpectation *stopped = [self expectationWithDescription:@"Stop state delivered"];
    manager.playerPlayStateChanged = ^(id<ZFPlayerMediaPlayback> player, ZFPlayerPlaybackState state) {
        if (state == ZFPlayerPlayStatePlayStopped) {
            XCTAssertFalse(player.isPlaying);
            [stopped fulfill];
        }
    };
    [manager stop];
    [self waitForExpectations:@[stopped] timeout:2];
}

- (void)testRepeatedPrepareKeepsCurrentPlaybackItem {
    ZFAVPlayerManager *manager = [ZFAVPlayerManager new];
    manager.assetURL = [[NSBundle bundleForClass:self.class] URLForResource:@"PlaybackFixture" withExtension:@"mp4"];
    AVPlayerItem *item = manager.playerItem;
    XCTAssertNotNil(item);
    [manager prepareToPlay];
    XCTAssertEqual(manager.playerItem, item);
    [manager stop];
}

- (void)testUpstream1421ManualSwitchThenSeekAndAutoAdvance {
    NSURL *fixture = [[NSBundle bundleForClass:self.class] URLForResource:@"PlaybackFixture" withExtension:@"mp4"];
    NSURL *directory = [NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString] isDirectory:YES];
    NSFileManager *files = NSFileManager.defaultManager;
    XCTAssertTrue([files createDirectoryAtURL:directory withIntermediateDirectories:NO attributes:nil error:nil]);
    NSMutableArray<NSURL *> *URLs = [NSMutableArray array];
    for (NSString *name in @[@"one.mp4", @"two.mp4", @"three.mp4"]) {
        NSURL *URL = [directory URLByAppendingPathComponent:name];
        XCTAssertTrue([files copyItemAtURL:fixture toURL:URL error:nil]);
        [URLs addObject:URL];
    }

    UIView *container = [UIView new];
    ZFAVPlayerManager *manager = [ZFAVPlayerManager new];
    ZFPlayerController *controller = [[ZFPlayerController alloc] initWithPlayerManager:manager containerView:container];
    controller.customAudioSession = YES;
    controller.assetURLs = URLs;
    for (NSNumber *value in @[@0, @2, @0, @1]) {
        NSInteger index = value.integerValue;
        XCTestExpectation *progress = [self expectationWithDescription:@"Selected episode advances"];
        progress.assertForOverFulfill = NO;
        controller.playerPlayTimeChanged = ^(id<ZFPlayerMediaPlayback> player, NSTimeInterval time, NSTimeInterval duration) {
            if (time > 0.15 && [player.assetURL isEqual:URLs[index]]) [progress fulfill];
        };
        [controller playTheIndex:index];
        [self waitForExpectations:@[progress] timeout:5];
    }
    controller.playerPlayTimeChanged = nil;
    XCTestExpectation *advanced = [self expectationWithDescription:@"Next episode advances after seek and end"];
    __weak ZFPlayerController *weakController = controller;
    controller.playerDidToEnd = ^(id<ZFPlayerMediaPlayback> player) { [weakController playTheNext]; };
    advanced.assertForOverFulfill = NO;
    controller.playerPlayTimeChanged = ^(id<ZFPlayerMediaPlayback> player, NSTimeInterval time, NSTimeInterval duration) {
        if (time > 0.15 && [player.assetURL isEqual:URLs[2]]) [advanced fulfill];
    };
    XCTestExpectation *sought = [self expectationWithDescription:@"Seek into middle episode"];
    [controller seekToTime:2 completionHandler:^(BOOL finished) {
        XCTAssertTrue(finished);
        [sought fulfill];
    }];
    [self waitForExpectations:@[sought, advanced] timeout:7];
    XCTAssertEqual(controller.currentPlayIndex, 2);
    [controller stop];
    [files removeItemAtURL:directory error:nil];
}

- (void)testUpstream1275StoppingFullscreenDetachesPlayer {
    UIWindow *window = nil;
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if ([scene isKindOfClass:UIWindowScene.class]) {
            window = ((UIWindowScene *)scene).windows.firstObject;
            if (window.rootViewController) break;
        }
    }
    XCTAssertNotNil(window.rootViewController);
    UIView *container = [[UIView alloc] initWithFrame:CGRectMake(0, 80, 320, 180)];
    [window.rootViewController.view addSubview:container];
    ZFAVPlayerManager *manager = [ZFAVPlayerManager new];
    ZFPlayerController *controller = [[ZFPlayerController alloc] initWithPlayerManager:manager containerView:container];
    controller.customAudioSession = YES;
    controller.assetURL = [[NSBundle bundleForClass:self.class] URLForResource:@"PlaybackFixture" withExtension:@"mp4"];
    XCTestExpectation *opened = [self expectationWithDescription:@"Enter landscape"];
    [controller enterFullScreen:YES animated:YES completion:^{ [opened fulfill]; }];
    [self waitForExpectations:@[opened] timeout:5];
    XCTAssertTrue(controller.isFullScreen);
    [controller stop];
    NSPredicate *stoppedAndDetached = [NSPredicate predicateWithBlock:^BOOL(id object, NSDictionary *bindings) {
        return !controller.isFullScreen && !manager.isPreparedToPlay && manager.view.superview == nil && window.isKeyWindow;
    }];
    XCTestExpectation *stopped = [[XCTNSPredicateExpectation alloc] initWithPredicate:stoppedAndDetached object:nil];
    [self waitForExpectations:@[stopped] timeout:5];
    [container removeFromSuperview];
}

- (void)testEmptyThumbnailRequestCompletesWithoutAnImage {
    ZFAVPlayerManager *manager = [ZFAVPlayerManager new];
    XCTestExpectation *completed = [self expectationWithDescription:@"Empty thumbnail finishes"];
    [manager thumbnailImageAtCurrentTime:^(UIImage *image) {
        XCTAssertNil(image);
        [completed fulfill];
    }];
    [self waitForExpectations:@[completed] timeout:2];
}

- (void)testThumbnailAndReloadPreserveCurrentPosition {
    ZFAVPlayerManager *manager = [ZFAVPlayerManager new];
    manager.shouldAutoPlay = NO;
    XCTestExpectation *ready = [self expectationWithDescription:@"Ready to seek"];
    manager.playerReadyToPlay = ^(id<ZFPlayerMediaPlayback> player, NSURL *URL) { [ready fulfill]; };
    NSURL *URL = [[NSBundle bundleForClass:self.class] URLForResource:@"PlaybackFixture" withExtension:@"mp4"];
    manager.assetURL = URL;
    [self waitForExpectations:@[ready] timeout:5];
    XCTestExpectation *seek = [self expectationWithDescription:@"Seek completes"];
    [manager seekToTime:1 completionHandler:^(BOOL finished) {
        XCTAssertTrue(finished);
        [seek fulfill];
    }];
    [self waitForExpectations:@[seek] timeout:4];
    XCTAssertNotNil([manager thumbnailImageAtCurrentTime]);
    XCTestExpectation *thumbnail = [self expectationWithDescription:@"Thumbnail is decoded"];
    [manager thumbnailImageAtCurrentTime:^(UIImage *image) {
        XCTAssertGreaterThan(image.size.width, 0);
        [thumbnail fulfill];
    }];
    [self waitForExpectations:@[thumbnail] timeout:4];
    manager.playerReadyToPlay = nil;
    [manager reloadPlayer];
    NSPredicate *restored = [NSPredicate predicateWithBlock:^BOOL(id object, NSDictionary *bindings) {
        return fabs(manager.currentTime - 1) < 0.08;
    }];
    [self waitForExpectations:@[[[XCTNSPredicateExpectation alloc] initWithPredicate:restored object:nil]] timeout:5];
    XCTAssertEqualObjects(manager.assetURL, URL);
    XCTAssertFalse(manager.isPlaying);
    [manager stop];
}

- (void)testSliderClampsProgressAndCanReenableTaps {
    ZFSliderView *slider = [[ZFSliderView alloc] initWithFrame:CGRectMake(0, 0, 240, 32)];
    [slider layoutIfNeeded];
    slider.value = -0.5;
    slider.bufferValue = -0.25;
    XCTAssertEqual(slider.value, 0);
    XCTAssertEqual(slider.bufferValue, 0);
    slider.value = 2;
    slider.bufferValue = 2;
    XCTAssertEqual(slider.value, 1);
    XCTAssertEqual(slider.bufferValue, 1);
    slider.allowTapped = NO;
    slider.allowTapped = YES;
    NSPredicate *isTap = [NSPredicate predicateWithBlock:^BOOL(UIGestureRecognizer *gesture, NSDictionary *bindings) {
        return [gesture isKindOfClass:UITapGestureRecognizer.class] && gesture.enabled;
    }];
    XCTAssertEqual([slider.gestureRecognizers filteredArrayUsingPredicate:isTap].count, 1U);
}

- (void)testReplayAndRejectInvalidSeek {
    ZFAVPlayerManager *manager = [ZFAVPlayerManager new];
    XCTestExpectation *ended = [self expectationWithDescription:@"Natural end"];
    manager.playerDidToEnd = ^(id<ZFPlayerMediaPlayback> player) { [ended fulfill]; };
    manager.assetURL = [[NSBundle bundleForClass:self.class] URLForResource:@"PlaybackFixture" withExtension:@"mp4"];
    [self waitForExpectations:@[ended] timeout:7];
    manager.playerDidToEnd = nil;
    XCTestExpectation *rejected = [self expectationWithDescription:@"Invalid seek returns failure"];
    [manager seekToTime:NAN completionHandler:^(BOOL finished) {
        XCTAssertFalse(finished);
        [rejected fulfill];
    }];
    [self waitForExpectations:@[rejected] timeout:2];
    XCTestExpectation *replayed = [self expectationWithDescription:@"Playback restarts near zero"];
    replayed.assertForOverFulfill = NO;
    manager.playerPlayTimeChanged = ^(id<ZFPlayerMediaPlayback> player, NSTimeInterval time, NSTimeInterval duration) {
        if (player.isPlaying && time > 0.05 && time < 1) [replayed fulfill];
    };
    [manager replay];
    [self waitForExpectations:@[replayed] timeout:5];
    [manager stop];
}

- (void)testRollingListRestoresPlayerToVisibleCellAfterFloating {
    UIWindow *window = nil;
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if ([scene isKindOfClass:UIWindowScene.class]) {
            window = ((UIWindowScene *)scene).windows.firstObject;
            if (window.rootViewController) break;
        }
    }
    XCTAssertNotNil(window.rootViewController);
    UITableView *table = [[UITableView alloc] initWithFrame:CGRectMake(0, 80, 320, 240) style:UITableViewStylePlain];
    table.rowHeight = 180;
    PlaybackTableDataSource *dataSource = [PlaybackTableDataSource new];
    table.dataSource = dataSource;
    [window.rootViewController.view addSubview:table];
    [table reloadData];
    [table layoutIfNeeded];

    ZFAVPlayerManager *manager = [ZFAVPlayerManager new];
    ZFPlayerController *controller = [ZFPlayerController playerWithScrollView:table playerManager:manager containerViewTag:110];
    controller.stopWhileNotVisible = NO;
    controller.customAudioSession = YES;
    NSURL *URL = [[NSBundle bundleForClass:self.class] URLForResource:@"PlaybackFixture" withExtension:@"mp4"];
    NSIndexPath *first = [NSIndexPath indexPathForRow:0 inSection:0];
    NSIndexPath *last = [NSIndexPath indexPathForRow:9 inSection:0];
    [controller playTheIndexPath:first assetURL:URL];
    XCTAssertEqual(manager.view.superview, [[table cellForRowAtIndexPath:first] viewWithTag:110]);
    AVPlayerItem *item = manager.playerItem;
    [table scrollToRowAtIndexPath:last atScrollPosition:UITableViewScrollPositionBottom animated:NO];
    [table layoutIfNeeded];
    XCTAssertNil([table cellForRowAtIndexPath:first]);
    [controller addPlayerViewToCell];
    XCTAssertTrue(controller.isSmallFloatViewShow);
    XCTAssertEqual(manager.view.superview, controller.smallFloatView);
    [table scrollToRowAtIndexPath:first atScrollPosition:UITableViewScrollPositionTop animated:NO];
    [table layoutIfNeeded];
    [controller addPlayerViewToCell];
    XCTAssertFalse(controller.isSmallFloatViewShow);
    XCTAssertEqual(manager.view.superview, [[table cellForRowAtIndexPath:first] viewWithTag:110]);
    XCTAssertEqual(manager.playerItem, item);
    [controller stop];
    [table removeFromSuperview];
}

@end
