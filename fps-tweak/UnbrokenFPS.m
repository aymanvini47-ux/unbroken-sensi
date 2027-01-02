// UnbrokenFPS - jailbreak overlay tweak (SpringBoard injection)
// Small draggable FPS square, Yuta moving background, NO PiP / no system controls.
// Works rootful + rootless (Dopamine/palera1n/checkra1n/unc0ver), iOS 12-18+,
// iPhone 7 .. 18 Pro Max (arm64 + arm64e fat dylib).
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <mach/mach.h>
#import <math.h>

static NSString *const kPrefsPath1 = @"/var/mobile/Library/Preferences/com.unbroken.sensi.fps.plist";
static NSString *const kPrefsPath2 = @"/var/jb/var/mobile/Library/Preferences/com.unbroken.sensi.fps.plist";

@interface USFPSOverlay : NSObject
@property (nonatomic, strong) UIWindow *window;
@property (nonatomic, strong) UIView *pill;
@property (nonatomic, strong) UIImageView *yutaView;
@property (nonatomic, strong) UILabel *mainLabel;
@property (nonatomic, strong) UILabel *subLabel;
@property (nonatomic, strong) CADisplayLink *link;
@property (nonatomic, strong) NSTimer *timer;
@property (nonatomic, assign) NSInteger frames;
@property (nonatomic, assign) CFTimeInterval lastTime;
@property (nonatomic, assign) double phase;
@property (nonatomic, assign) NSInteger fps;
@property (nonatomic, strong) NSDictionary *prefs;
+ (instancetype)shared;
- (void)start;
- (void)reloadPrefs;
@end

static void USPrefsChanged(CFNotificationCenterRef, void *, CFStringRef, const void *, CFDictionaryRef);
@implementation USFPSOverlay
+ (instancetype)shared {
    static USFPSOverlay *s; static dispatch_once_t once;
    dispatch_once(&once, ^{ s = [USFPSOverlay new]; });
    return s;
}
- (BOOL)pref:(NSString *)key def:(BOOL)d {
    id v = self.prefs[key]; return v ? [v boolValue] : d;
}
- (void)reloadPrefs {
    NSDictionary *p = [NSDictionary dictionaryWithContentsOfFile:kPrefsPath1];
    if (!p) p = [NSDictionary dictionaryWithContentsOfFile:kPrefsPath2];
    self.prefs = p ?: @{};
    BOOL enabled = [self pref:@"enabled" def:YES];
    dispatch_async(dispatch_get_main_queue(), ^{
        self.window.hidden = !enabled;
        [self layoutLabels];
    });
}
- (void)layoutLabels {
    BOOL cpu = [self pref:@"showCPU" def:NO];
    BOOL ram = [self pref:@"showRAM" def:NO];
    BOOL tmp = [self pref:@"showTemp" def:NO];
    BOOL multi = cpu || ram || tmp;
    self.subLabel.hidden = !multi;
    self.mainLabel.frame = multi ? CGRectMake(0, 4, 92, 30) : CGRectMake(0, 10, 92, 34);
    self.subLabel.frame = CGRectMake(0, 36, 92, 20);
}
- (UIImage *)yutaImage {
    NSArray *paths = @[@"/var/jb/Library/Application Support/UnbrokenFPS/yuta.png",
                       @"/Library/Application Support/UnbrokenFPS/yuta.png"];
    for (NSString *p in paths) {
        UIImage *im = [UIImage imageWithContentsOfFile:p];
        if (im) return im;
    }
    return nil;
}
- (void)start {
    if (self.window) return;
    [self reloadPrefs];
    // Fixed 92x60 SpringBoard overlay: never follows PiP/system window sizing.
    CGRect frame = CGRectMake(12, 60, 92, 60);
    UIWindow *w = nil;
    if (@available(iOS 13.0, *)) {
        for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
            if ([scene isKindOfClass:[UIWindowScene class]]) {
                w = [[UIWindow alloc] initWithWindowScene:(UIWindowScene *)scene];
                break;
            }
        }
    }
    if (!w) w = [[UIWindow alloc] initWithFrame:frame];
    w.frame = frame;
    w.autoresizingMask = UIViewAutoresizingNone;
    w.windowLevel = UIWindowLevelStatusBar + 1000;
    w.backgroundColor = [UIColor clearColor];
    w.rootViewController = [UIViewController new];
    w.rootViewController.view.backgroundColor = [UIColor clearColor];
    self.window = w;

    UIView *pill = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 92, 60)];
    pill.backgroundColor = [UIColor colorWithRed:0.07 green:0.03 blue:0.15 alpha:0.88];
    pill.layer.cornerRadius = 16;
    pill.layer.borderWidth = 1.5;
    pill.layer.borderColor = [UIColor colorWithRed:0.66 green:0.33 blue:0.97 alpha:1].CGColor;
    pill.clipsToBounds = YES;
    self.pill = pill;
    [w.rootViewController.view addSubview:pill];

    UIImage *yuta = [self yutaImage];
    if (yuta) {
        UIImageView *iv = [[UIImageView alloc] initWithImage:yuta];
        iv.frame = CGRectMake(-14, -30, 120, 120);
        iv.contentMode = UIViewContentModeScaleAspectFill;
        iv.alpha = 0.42;
        self.yutaView = iv;
        [pill addSubview:iv];
    }
    UIView *shade = [[UIView alloc] initWithFrame:pill.bounds];
    shade.backgroundColor = [UIColor colorWithWhite:0 alpha:0.25];
    [pill addSubview:shade];

    UILabel *main = [[UILabel alloc] initWithFrame:CGRectMake(0, 10, 92, 34)];
    main.textAlignment = NSTextAlignmentCenter;
    main.font = [UIFont boldSystemFontOfSize:24];
    main.textColor = [UIColor colorWithRed:0.29 green:0.87 blue:0.50 alpha:1];
    main.text = @"-- FPS";
    self.mainLabel = main;
    [pill addSubview:main];

    UILabel *sub = [[UILabel alloc] initWithFrame:CGRectMake(0, 36, 92, 20)];
    sub.textAlignment = NSTextAlignmentCenter;
    sub.font = [UIFont boldSystemFontOfSize:10];
    sub.textColor = [UIColor whiteColor];
    self.subLabel = sub;
    [pill addSubview:sub];
    [self layoutLabels];

    UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc]
        initWithTarget:self action:@selector(onPan:)];
    [pill addGestureRecognizer:pan];
    pill.userInteractionEnabled = YES;

    w.hidden = ![self pref:@"enabled" def:YES]; // visible, never key

    self.link = [CADisplayLink displayLinkWithTarget:self selector:@selector(onFrame:)];
    [self.link addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
    self.timer = [NSTimer scheduledTimerWithTimeInterval:0.5 target:self
        selector:@selector(onTick) userInfo:nil repeats:YES];
    [[NSRunLoop mainRunLoop] addTimer:self.timer forMode:NSRunLoopCommonModes];

    CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), NULL,
        (CFNotificationCallback)USPrefsChanged,
        CFSTR("com.unbroken.sensi.fps/reload"), NULL,
        CFNotificationSuspensionBehaviorDeliverImmediately);
}
static void USPrefsChanged(CFNotificationCenterRef c, void *o, CFStringRef n,
                           const void *obj, CFDictionaryRef info) {
    [[USFPSOverlay shared] reloadPrefs];
}
- (void)onPan:(UIPanGestureRecognizer *)g {
    CGPoint t = [g translationInView:self.window];
    CGRect f = self.window.frame;
    f.origin.x += t.x; f.origin.y += t.y;
    CGRect screen = [UIScreen mainScreen].bounds;
    f.origin.x = MAX(0, MIN(f.origin.x, screen.size.width - f.size.width));
    f.origin.y = MAX(0, MIN(f.origin.y, screen.size.height - f.size.height));
    self.window.frame = f;
    [g setTranslation:CGPointZero inView:self.window];
}
- (void)onFrame:(CADisplayLink *)link {
    self.frames++;
    if (self.lastTime == 0) { self.lastTime = link.timestamp; return; }
    CFTimeInterval dt = link.timestamp - self.lastTime;
    if (dt >= 0.5) {
        self.fps = (NSInteger)lround(self.frames / dt);
        self.frames = 0;
        self.lastTime = link.timestamp;
    }
}
- (double)cpuPercent {
    static natural_t prevUser = 0, prevSys = 0, prevIdle = 0, prevNice = 0;
    host_cpu_load_info_data_t info; mach_msg_type_number_t count = HOST_CPU_LOAD_INFO_COUNT;
    if (host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO,
                        (host_info_t)&info, &count) != KERN_SUCCESS) return 0;
    natural_t user = info.cpu_ticks[CPU_STATE_USER], sys = info.cpu_ticks[CPU_STATE_SYSTEM];
    natural_t idle = info.cpu_ticks[CPU_STATE_IDLE], nice = info.cpu_ticks[CPU_STATE_NICE];
    natural_t du = user - prevUser, ds = sys - prevSys, di = idle - prevIdle, dn = nice - prevNice;
    prevUser = user; prevSys = sys; prevIdle = idle; prevNice = nice;
    natural_t total = du + ds + di + dn;
    return total ? (100.0 * (du + ds + dn) / total) : 0;
}
- (double)ramPercent {
    vm_statistics64_data_t vm; mach_msg_type_number_t count = HOST_VM_INFO64_COUNT;
    if (host_statistics64(mach_host_self(), HOST_VM_INFO64,
                          (host_info64_t)&vm, &count) != KERN_SUCCESS) return 0;
    double page = vm_page_size;
    double used = (vm.active_count + vm.wire_count + vm.compressor_page_count) * page;
    double total = [NSProcessInfo processInfo].physicalMemory;
    return total ? (100.0 * used / total) : 0;
}
- (NSString *)tempText {
    switch ([NSProcessInfo processInfo].thermalState) {
        case NSProcessInfoThermalStateNominal: return @"Cool";
        case NSProcessInfoThermalStateFair: return @"Warm";
        case NSProcessInfoThermalStateSerious: return @"Hot";
        default: return @"Very Hot";
    }
}
- (void)onTick {
    self.phase += 0.5;
    if (self.yutaView) {
        CGFloat osc = (CGFloat)(sin(self.phase * 1.6) * 10.0);
        self.yutaView.frame = CGRectMake(-14 + osc, -30, 120, 120);
    }
    NSInteger cap = (NSInteger)[UIScreen mainScreen].maximumFramesPerSecond;
    if (cap <= 0) cap = 60;
    NSInteger fps = self.fps > 0 ? MIN(self.fps, cap) : cap;
    self.mainLabel.text = [NSString stringWithFormat:@"%ld FPS", (long)fps];
    double ratio = cap ? (double)fps / cap : 1;
    self.mainLabel.textColor = ratio >= 0.92
        ? [UIColor colorWithRed:0.29 green:0.87 blue:0.50 alpha:1]
        : (ratio >= 0.60 ? [UIColor colorWithRed:0.98 green:0.80 blue:0.08 alpha:1]
                         : [UIColor colorWithRed:0.97 green:0.44 blue:0.44 alpha:1]);
    NSMutableArray *parts = [NSMutableArray array];
    if ([self pref:@"showCPU" def:NO])
        [parts addObject:[NSString stringWithFormat:@"CPU %.0f%%", [self cpuPercent]]];
    if ([self pref:@"showRAM" def:NO])
        [parts addObject:[NSString stringWithFormat:@"RAM %.0f%%", [self ramPercent]]];
    if ([self pref:@"showTemp" def:NO])
        [parts addObject:[self tempText]];
    self.subLabel.text = [parts componentsJoinedByString:@"  "];
}
@end

__attribute__((constructor))
static void USFPSInit(void) {
    NSString *bid = [NSBundle mainBundle].bundleIdentifier;
    if (![bid isEqualToString:@"com.apple.springboard"]) return;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        [[USFPSOverlay shared] start];
    });
}
