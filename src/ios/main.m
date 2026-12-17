#import <UIKit/UIKit.h>

// Wails creates a window without a UIScene, and apps built with the iPadOS 27
// SDK are terminated at launch unless they adopt the scene life cycle. This
// delegate attaches the Wails window to the scene.
@interface TomorrowSceneDelegate : UIResponder <UIWindowSceneDelegate>
@end

@implementation TomorrowSceneDelegate
- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session options:(UISceneConnectionOptions *)options {
    UIWindow *window = UIApplication.sharedApplication.delegate.window;
    window.windowScene = (UIWindowScene *)scene;
    window.frame = window.windowScene.coordinateSpace.bounds;
    [window makeKeyAndVisible];
}
@end

// The Go archive provides WailsAppDelegate, which starts the Go runtime only
// after UIKit has finished launching.
int main(int argc, char *argv[]) {
    @autoreleasepool {
        return UIApplicationMain(argc, argv, nil, @"WailsAppDelegate");
    }
}
