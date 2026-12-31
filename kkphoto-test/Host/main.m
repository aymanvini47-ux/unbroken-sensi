#import <UIKit/UIKit.h>

@interface HostViewController : UIViewController
@end
@implementation HostViewController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithRed:0.05 green:0.15 blue:0.45 alpha:1.0];
    UILabel *l = [[UILabel alloc] initWithFrame:CGRectMake(0, 300, self.view.bounds.size.width, 60)];
    l.text = @"HOST APP";
    l.textColor = [UIColor whiteColor];
    l.font = [UIFont boldSystemFontOfSize:34];
    l.textAlignment = NSTextAlignmentCenter;
    l.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [self.view addSubview:l];
    NSLog(@"[HOST] root view loaded bounds=%@", NSStringFromCGRect(self.view.bounds));
}
@end

@interface SceneDelegate : UIResponder <UIWindowSceneDelegate>
@property (nonatomic, strong) UIWindow *window;
@end
@implementation SceneDelegate
- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session
      options:(UISceneConnectionOptions *)connectionOptions {
    UIWindowScene *ws = (UIWindowScene *)scene;
    self.window = [[UIWindow alloc] initWithWindowScene:ws];
    self.window.rootViewController = [[HostViewController alloc] init];
    [self.window makeKeyAndVisible];
    NSLog(@"[HOST] scene connected, window=%@", self.window);
}
@end

@interface AppDelegate : UIResponder <UIApplicationDelegate>
@end
@implementation AppDelegate
- (UISceneConfiguration *)application:(UIApplication *)application
    configurationForConnectingSceneSession:(UISceneSession *)connectingSceneSession
                                   options:(UISceneConnectionOptions *)options {
    UISceneConfiguration *cfg = [[UISceneConfiguration alloc]
        initWithName:@"Default Configuration" sessionRole:connectingSceneSession.role];
    cfg.delegateClass = [SceneDelegate class];
    return cfg;
}
@end

int main(int argc, char *argv[]) {
    @autoreleasepool {
        return UIApplicationMain(argc, argv, nil, NSStringFromClass([AppDelegate class]));
    }
}
