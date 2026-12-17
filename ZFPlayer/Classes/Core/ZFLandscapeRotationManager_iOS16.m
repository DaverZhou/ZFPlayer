//
//  ZFLandscapeRotationManager_iOS16.m
//  ZFPlayer
//
// Copyright (c) 2020年 任子丰 ( http://github.com/renzifeng )
//
// Permission is hereby granted, free of charge, to any person obtaining a copy
// of this software and associated documentation files (the "Software"), to deal
// in the Software without restriction, including without limitation the rights
// to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
// copies of the Software, and to permit persons to whom the Software is
// furnished to do so, subject to the following conditions:
//
// The above copyright notice and this permission notice shall be included in
// all copies or substantial portions of the Software.
//
// THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
// IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
// AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
// LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
// OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN
// THE SOFTWARE.

#import "ZFLandscapeRotationManager_iOS16.h"

static NSInteger ZFQuarterTurns(UIInterfaceOrientation orientation) {
    switch (orientation) {
        case UIInterfaceOrientationLandscapeLeft: return -1;
        case UIInterfaceOrientationLandscapeRight: return 1;
        case UIInterfaceOrientationPortraitUpsideDown: return 2;
        default: return 0;
    }
}

static void ZFLayoutLandscapeView(UIView *view, CGRect containerBounds, NSInteger turns) {
    CGSize size = containerBounds.size;
    if (turns % 2 != 0) size = CGSizeMake(size.height, size.width);
    view.bounds = (CGRect){ CGPointZero, size };
    view.center = CGPointMake(CGRectGetMidX(containerBounds), CGRectGetMidY(containerBounds));
    view.transform = CGAffineTransformMakeRotation(turns * M_PI_2);
}

@interface ZFLandscapeFullscreenViewController : ZFLandscapeViewController
@property (nonatomic, strong) UIView *playerContainer;
@property (nonatomic) UIInterfaceOrientation playerOrientation;
@end

@implementation ZFLandscapeFullscreenViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.playerContainer = [UIView new];
    [self.view addSubview:self.playerContainer];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    // The scene can stay in portrait even when the player enters landscape fullscreen.
    NSInteger turns = ZFQuarterTurns(self.playerOrientation) - ZFQuarterTurns(self.view.window.windowScene.interfaceOrientation);
    ZFLayoutLandscapeView(self.playerContainer, self.view.bounds, turns);
}

- (void)viewWillTransitionToSize:(CGSize)size withTransitionCoordinator:(id<UIViewControllerTransitionCoordinator>)coordinator {
    [super viewWillTransitionToSize:size withTransitionCoordinator:coordinator];
    [coordinator animateAlongsideTransition:nil completion:^(id<UIViewControllerTransitionCoordinatorContext> context) {
        [self.view setNeedsLayout];
    }];
}

- (void)viewSafeAreaInsetsDidChange {
    [super viewSafeAreaInsetsDidChange];
    [self.view setNeedsLayout];
}

@end

@implementation ZFLandscapeRotationManager_iOS16
@synthesize landscapeViewController = _landscapeViewController;

- (ZFLandscapeViewController *)landscapeViewController {
    if (!_landscapeViewController) {
        _landscapeViewController = [[ZFLandscapeFullscreenViewController alloc] init];
    }
    return _landscapeViewController;
}

- (void)setNeedsUpdateOfSupportedInterfaceOrientations {
    if (@available(iOS 16.0, *)) {
        [self.containerView.window.rootViewController setNeedsUpdateOfSupportedInterfaceOrientations];
        [self.window.rootViewController setNeedsUpdateOfSupportedInterfaceOrientations];
    }
}

- (void)interfaceOrientation:(UIInterfaceOrientation)orientation completion:(void(^ __nullable)(void))completion {
    [super interfaceOrientation:orientation completion:completion];
    ZFLandscapeFullscreenViewController *fullscreenController = (ZFLandscapeFullscreenViewController *)self.landscapeViewController;
    UIView *player = self.contentView;
    UIWindow *sourceWindow = self.containerView.window;
    CGRect sourceBounds = sourceWindow.bounds;
    CGRect inlineFrame = [self.containerView convertRect:self.containerView.bounds toView:sourceWindow];
    BOOL enteringFullscreen = UIInterfaceOrientationIsLandscape(orientation);
    BOOL alreadyInFullscreenContainer = player.superview == fullscreenController.playerContainer && player.superview != nil;
    NSInteger sceneTurns = ZFQuarterTurns(sourceWindow.windowScene.interfaceOrientation);

    if (!enteringFullscreen) {
        player.autoresizingMask = UIViewAutoresizingNone;
        if (alreadyInFullscreenContainer && sourceWindow && player.window) {
            // Windows in the same scene can use different coordinate orientations during the handoff.
            CGPoint midpoint = CGPointMake(CGRectGetMidX(player.bounds), CGRectGetMidY(player.bounds));
            CGPoint center = [player convertPoint:midpoint toView:sourceWindow];
            CGPoint right = [player convertPoint:CGPointMake(midpoint.x + 1, midpoint.y) toView:sourceWindow];
            [sourceWindow addSubview:player];
            player.center = center;
            player.transform = CGAffineTransformMakeRotation(atan2(right.y - center.y, right.x - center.x));
        } else if (player) {
            [sourceWindow addSubview:player];
        }
        [sourceWindow makeKeyAndVisible];
        self.window.hidden = YES;
    } else if (!alreadyInFullscreenContainer) {
        fullscreenController.playerOrientation = orientation;
        player.autoresizingMask = UIViewAutoresizingNone;
        player.transform = CGAffineTransformIdentity;
        player.frame = inlineFrame;
        [sourceWindow addSubview:player];
        [self.window makeKeyAndVisible];
    }
    [player layoutIfNeeded];
    self.currentOrientation = orientation;
    [self setNeedsUpdateOfSupportedInterfaceOrientations];
    if (self.orientationWillChange) self.orientationWillChange(orientation);

    [UIView animateWithDuration:self.disableAnimations ? 0 : 0.3 animations:^{
        if (!enteringFullscreen) {
            player.transform = CGAffineTransformIdentity;
            player.frame = inlineFrame;
        } else if (alreadyInFullscreenContainer) {
            fullscreenController.playerOrientation = orientation;
            [fullscreenController.view setNeedsLayout];
            [fullscreenController.view layoutIfNeeded];
        } else {
            NSInteger turns = ZFQuarterTurns(orientation) - sceneTurns;
            ZFLayoutLandscapeView(player, sourceBounds, turns);
        }
        [player layoutIfNeeded];
    } completion:^(BOOL finished) {
        if (self.currentOrientation != orientation) {
            if (completion) completion();
            return;
        }
        UIView *destination = self.containerView;
        if (enteringFullscreen) {
            fullscreenController.playerOrientation = orientation;
            destination = self.fullScreenContainerView;
            [fullscreenController.view setNeedsLayout];
            [fullscreenController.view layoutIfNeeded];
        }
        // Playback can replace the content view while the transition is running.
        UIView *currentPlayer = self.contentView;
        if (currentPlayer && currentPlayer.superview != destination) {
            [destination addSubview:currentPlayer];
        }
        currentPlayer.transform = CGAffineTransformIdentity;
        currentPlayer.frame = destination.bounds;
        currentPlayer.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [currentPlayer setNeedsLayout];
        [currentPlayer layoutIfNeeded];
        if (self.orientationDidChanged) self.orientationDidChanged(orientation);
        if (completion) completion();
    }];
}


- (UIView *)fullScreenContainerView {
    ZFLandscapeFullscreenViewController *fullscreenController = (ZFLandscapeFullscreenViewController *)self.landscapeViewController;
    [fullscreenController loadViewIfNeeded];
    return fullscreenController.playerContainer;
}

- (UIInterfaceOrientationMask)supportedInterfaceOrientationsForWindow:(nullable UIWindow *)window {
    if (window == self.window) {
        return 1 << self.currentOrientation;
    }
    return UIInterfaceOrientationMaskPortrait;
}

@end
