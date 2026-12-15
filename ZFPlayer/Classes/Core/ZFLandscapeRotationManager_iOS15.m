//
//  ZFLandscapeRotationManager_iOS15.m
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

#import "ZFLandscapeRotationManager_iOS15.h"

static NSInteger ZFQuarterTurns(UIInterfaceOrientation orientation) {
    switch (orientation) {
        case UIInterfaceOrientationLandscapeLeft: return -1;
        case UIInterfaceOrientationLandscapeRight: return 1;
        case UIInterfaceOrientationPortraitUpsideDown: return 2;
        default: return 0;
    }
}

@interface ZFLandscapeOverlay : UIView
@property (nonatomic, strong) UIView *playerContainer;
@property (nonatomic) UIInterfaceOrientation playerOrientation;
@end

@implementation ZFLandscapeOverlay

- (void)layoutSubviews {
    [super layoutSubviews];
    NSInteger turns = ZFQuarterTurns(self.playerOrientation) - ZFQuarterTurns(self.window.windowScene.interfaceOrientation);
    CGSize size = self.bounds.size;
    if (turns % 2 != 0) size = CGSizeMake(size.height, size.width);
    self.playerContainer.bounds = (CGRect){CGPointZero, size};
    self.playerContainer.center = CGPointMake(CGRectGetMidX(self.bounds), CGRectGetMidY(self.bounds));
    self.playerContainer.transform = CGAffineTransformMakeRotation(turns * M_PI_2);
}

@end

@interface ZFLandscapeRotationManager_iOS15 ()
@property (nonatomic, strong) ZFLandscapeOverlay *overlay;
@end

@implementation ZFLandscapeRotationManager_iOS15

- (void)dealloc {
    [_overlay removeFromSuperview];
}

- (void)rotateToOrientation:(UIInterfaceOrientation)orientation animated:(BOOL)animated completion:(void (^)(void))completion {
    UIWindow *sourceWindow = self.containerView.window;
    UIView *player = self.contentView;
    BOOL fullScreen = UIInterfaceOrientationIsLandscape(orientation);
    if (!player || (fullScreen && !sourceWindow) || (!fullScreen && !self.overlay)) {
        if (completion) completion();
        return;
    }

    self.currentOrientation = orientation;
    if (fullScreen) {
        if (!self.overlay) {
            self.overlay = [[ZFLandscapeOverlay alloc] initWithFrame:sourceWindow.bounds];
            self.overlay.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
            self.overlay.backgroundColor = UIColor.blackColor;
            self.overlay.playerContainer = [UIView new];
            [self.overlay addSubview:self.overlay.playerContainer];
            self.overlay.alpha = animated ? 0 : 1;
        }
        [sourceWindow addSubview:self.overlay];
        self.overlay.playerOrientation = orientation;
        [self.overlay setNeedsLayout];
        [self.overlay layoutIfNeeded];
        [self.overlay.playerContainer addSubview:player];
        player.frame = self.overlay.playerContainer.bounds;
    }
    player.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    if (self.orientationWillChange) self.orientationWillChange(orientation);
    [UIView animateWithDuration:animated ? 0.3 : 0
                          delay:0
                        options:UIViewAnimationOptionBeginFromCurrentState
                     animations:^{
        self.overlay.alpha = fullScreen ? 1 : 0;
    } completion:^(BOOL finished) {
        if (self.currentOrientation == orientation) {
            if (!fullScreen) {
                [self.containerView addSubview:player];
                player.frame = self.containerView.bounds;
                [self.overlay removeFromSuperview];
                self.overlay = nil;
            }
            if (self.orientationDidChanged) self.orientationDidChanged(orientation);
        }
        if (completion) completion();
    }];
}

- (void)interfaceOrientation:(UIInterfaceOrientation)orientation completion:(void (^)(void))completion {
    [self rotateToOrientation:orientation animated:!self.disableAnimations completion:completion];
}

- (UIView *)fullScreenContainerView {
    return self.overlay.playerContainer;
}

- (UIInterfaceOrientationMask)supportedInterfaceOrientationsForWindow:(UIWindow *)window {
    return UIInterfaceOrientationMaskAllButUpsideDown;
}

@end
