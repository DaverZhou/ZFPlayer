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
    controller.controlView = [ZFPlayerControlView new];
    XCTestExpectation *playing = [self expectationWithDescription:@"Visible playback advances"];
    controller.playerPlayTimeChanged = ^(id<ZFPlayerMediaPlayback> player, NSTimeInterval time, NSTimeInterval duration) {
        if (time > 0.2 && manager.avPlayerLayer.readyForDisplay) [playing fulfill];
    };
    playing.assertForOverFulfill = NO;
    controller.assetURL = URL;
    [self waitForExpectations:@[playing] timeout:6];
    controller.playerPlayTimeChanged = nil;
    AVPlayerItem *item = manager.playerItem;

    XCTestExpectation *rotated = [self expectationWithDescription:@"Full screen finishes"];
    [controller rotateToOrientation:UIInterfaceOrientationLandscapeRight animated:YES completion:^{
        XCTAssertTrue(controller.isFullScreen);
        XCTAssertNotEqual(manager.view.window, window);
        XCTAssertEqual(manager.view.window.windowScene, window.windowScene);
        XCTAssertEqual(manager.playerItem, item);
        [rotated fulfill];
    }];
    [self waitForExpectations:@[rotated] timeout:4];
    XCTestExpectation *returned = [self expectationWithDescription:@"Inline playback returns"];
    [controller rotateToOrientation:UIInterfaceOrientationPortrait animated:YES completion:^{
        XCTAssertFalse(controller.isFullScreen);
        XCTAssertEqual(manager.view.superview, container);
        XCTAssertEqual(manager.playerItem, item);
        XCTAssertTrue(window.isKeyWindow);
        [returned fulfill];
    }];
    [self waitForExpectations:@[returned] timeout:4];
    [controller stop];
    [container removeFromSuperview];
}

@end
