// UnbrokenFPS - jailbreak overlay tweak (SpringBoard injection)
// Ultra-small transparent draggable FPS pill with locked frame/bounds/transform.
// Prevents auto-resizing / stretching when leaving the app.
// Works rootful + rootless (Dopamine/palera1n/checkra1n/unc0ver), iOS 12-18+,
// iPhone 7 .. 18 Pro Max (arm64 + arm64e fat dylib).
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <mach/mach.h>
#import <math.h>

static NSString *const kPrefsPath1 = @"/var/mobile/Library/Preferences/com.unbroken.sensi.fps.plist";
static NSString *const kPrefsPath2 = @"/var/jb/var/mobile/Library/Preferences/com.unbroken.sensi.fps.plist";

static const CGFloat kPillWidth        = 68.0;
static const CGFloat kPillHeightSingle = 20.0;
static const CGFloat kPillHeightMulti  = 32.0;

@interface USLockedWindow : UIWindow
@property (nonatomic, assign) CGSize lockedSize;
@property (nonatomic, assign) BOOL isLocking;
@end

@implementation USLockedWindow
- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.translatesAutoresizingMaskIntoConstraints = YES;
        self.autoresizingMask = UIViewAutoresizingNone;
        self.clipsToBounds = YES;
        self.windowLevel = UIWindowLevelAlert + 5000.0;
    }
    return self;
}
- (void)setFrame:(CGRect)frame {
    if (self.isLocking || CGSizeEqualToSize(self.lockedSize, CGSizeZero)) {
        [super setFrame:frame];
        return;
    }
    self.isLocking = YES;
    CGFloat x = isnan(frame.origin.x) ? 12.0 : frame.origin.x;
    CGFloat y = isnan(frame.origin.y) ? 48.0 : frame.origin.y;
    [super setFrame:CGRectMake(x, y, self.lockedSize.width, self.lockedSize.height)];
    self.layer.bounds = CGRectMake(0, 0, self.lockedSize.width, self.lockedSize.height);
    self.layer.transform = CATransform3DIdentity;
    self.isLocking = NO;
}
- (void)setBounds:(CGRect)bounds {
    if (CGSizeEqualToSize(self.lockedSize, CGSizeZero)) {
        [super setBounds:bounds];
        return;
    }
    [super setBounds:CGRectMake(0, 0, self.lockedSize.width, self.lockedSize.height)];
    self.layer.bounds = CGRectMake(0, 0, self.lockedSize.width, self.lockedSize.height);
}
- (void)setTransform:(CGAffineTransform)transform {
    [super setTransform:CGAffineTransformIdentity];
    self.layer.transform = CATransform3DIdentity;
}
- (void)setAutoresizingMask:(UIViewAutoresizing)autoresizingMask {
    [super setAutoresizingMask:UIViewAutoresizingNone];
}
- (void)setWindowLevel:(UIWindowLevel)windowLevel {
    [super setWindowLevel:UIWindowLevelAlert + 5000.0];
}
- (void)layoutSubviews {
    [super layoutSubviews];
    if (!CGSizeEqualToSize(self.lockedSize, CGSizeZero)) {
        CGRect f = self.frame;
        if (fabs(f.size.width - self.lockedSize.width) > 0.1 || fabs(f.size.height - self.lockedSize.height) > 0.1) {
            [self setFrame:CGRectMake(f.origin.x, f.origin.y, self.lockedSize.width, self.lockedSize.height)];
        }
    }
}
@end

@interface USFPSOverlay : NSObject
@property (nonatomic, strong) USLockedWindow *window;
@property (nonatomic, strong) UIView *pill;
@property (nonatomic, strong) UILabel *mainLabel;
@property (nonatomic, strong) UILabel *subLabel;
@property (nonatomic, strong) CADisplayLink *link;
@property (nonatomic, strong) NSTimer *timer;
@property (nonatomic, assign) NSInteger frames;
@property (nonatomic, assign) CFTimeInterval lastTime;
@property (nonatomic, assign) NSInteger fps;
@property (nonatomic, strong) NSDictionary *prefs;
+ (instancetype)shared;
- (void)start;
- (void)reloadPrefs;
@end

static void USPrefsChanged(CFNotificationCenterRef, void *, CFStringRef, const void *, CFDictionaryRef);

@implementation USFPSOverlay
+ (instancetype)shared {
    static USFPSOverlay *s;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ s = [USFPSOverlay new]; });
    return s;
}
- (BOOL)pref:(NSString *)key def:(BOOL)d {
    id v = self.prefs[key];
    return v ? [v boolValue] : d;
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
    CGFloat h = multi ? kPillHeightMulti : kPillHeightSingle;

    self.window.lockedSize = CGSizeMake(kPillWidth, h);
    CGRect wf = self.window.frame;
    self.window.frame = CGRectMake(wf.origin.x, wf.origin.y, kPillWidth, h);

    self.pill.frame = CGRectMake(0, 0, kPillWidth, h);
    self.pill.layer.cornerRadius = h / 2.0;

    self.subLabel.hidden = !multi;
    self.mainLabel.frame = multi ? CGRectMake(0, 2, kPillWidth, 14) : CGRectMake(0, 0, kPillWidth, h);
    self.subLabel.frame  = CGRectMake(0, 16, kPillWidth, 13);
}
- (void)start {
    if (self.window) return;
    [self reloadPrefs];

    CGRect frame = CGRectMake(12, 48, kPillWidth, kPillHeightSingle);
    USLockedWindow *w = nil;
    if (@available(iOS 13.0, *)) {
        for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
            if ([scene isKindOfClass:[UIWindowScene class]]) {
                w = [[USLockedWindow alloc] initWithWindowScene:(UIWindowScene *)scene];
                break;
            }
        }
    }
    if (!w) w = [[USLockedWindow alloc] initWithFrame:frame];
    w.lockedSize = CGSizeMake(kPillWidth, kPillHeightSingle);
    w.frame = frame;
    w.windowLevel = UIWindowLevelStatusBar + 1000;
    w.backgroundColor = [UIColor clearColor];
    w.clipsToBounds = YES;
    w.autoresizingMask = UIViewAutoresizingNone;

    UIViewController *root = [UIViewController new];
    root.view.backgroundColor = [UIColor clearColor];
    root.view.autoresizingMask = UIViewAutoresizingNone;
    root.view.frame = CGRectMake(0, 0, kPillWidth, kPillHeightSingle);
    w.rootViewController = root;
    self.window = w;

    UIView *pill = [[UIView alloc] initWithFrame:CGRectMake(0, 0, kPillWidth, kPillHeightSingle)];
    pill.backgroundColor = [[UIColor blackColor] colorWithAlphaComponent:0.22];
    pill.layer.cornerRadius = kPillHeightSingle / 2.0;
    pill.layer.borderWidth = 0.5;
    pill.layer.borderColor = [[UIColor whiteColor] colorWithAlphaComponent:0.18].CGColor;
    pill.clipsToBounds = YES;
    pill.autoresizingMask = UIViewAutoresizingNone;
    self.pill = pill;
    [root.view addSubview:pill];

    UILabel *main = [[UILabel alloc] initWithFrame:pill.bounds];
    main.textAlignment = NSTextAlignmentCenter;
    main.font = [UIFont monospacedDigitSystemFontOfSize:10.0 weight:UIFontWeightSemibold];
    main.textColor = [[UIColor colorWithRed:0.29 green:0.87 blue:0.50 alpha:1] colorWithAlphaComponent:0.90];
    main.text = @"-- FPS";
    main.adjustsFontSizeToFitWidth = NO;
    main.autoresizingMask = UIViewAutoresizingNone;
    self.mainLabel = main;
    [pill addSubview:main];

    UILabel *sub = [[UILabel alloc] initWithFrame:CGRectMake(0, 16, kPillWidth, 13)];
    sub.textAlignment = NSTextAlignmentCenter;
    sub.font = [UIFont monospacedDigitSystemFontOfSize:7.5 weight:UIFontWeightMedium];
    sub.textColor = [[UIColor whiteColor] colorWithAlphaComponent:0.80];
    sub.adjustsFontSizeToFitWidth = YES;
    sub.autoresizingMask = UIViewAutoresizingNone;
    self.subLabel = sub;
    [pill addSubview:sub];

    [self layoutLabels];

    UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc]
        initWithTarget:self action:@selector(onPan:)];
    [pill addGestureRecognizer:pan];
    pill.userInteractionEnabled = YES;

    w.hidden = ![self pref:@"enabled" def:YES];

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
    CGPoint t = [g translationInView:nil];
    CGRect f = self.window.frame;
    f.origin.x += t.x;
    f.origin.y += t.y;
    CGRect screen = [UIScreen mainScreen].bounds;
    f.origin.x = MAX(4.0, MIN(f.origin.x, screen.size.width - self.window.lockedSize.width - 4.0));
    f.origin.y = MAX(4.0, MIN(f.origin.y, screen.size.height - self.window.lockedSize.height - 4.0));
    self.window.frame = f;
    [g setTranslation:CGPointZero inView:nil];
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
        default: return @"Hot!";
    }
}
- (void)onTick {
    NSInteger cap = (NSInteger)[UIScreen mainScreen].maximumFramesPerSecond;
    if (cap <= 0) cap = 60;
    NSInteger fps = self.fps > 0 ? MIN(self.fps, cap) : cap;
    self.mainLabel.text = [NSString stringWithFormat:@"%ld FPS", (long)fps];
    double ratio = cap ? (double)fps / cap : 1;
    UIColor *c = ratio >= 0.92
        ? [UIColor colorWithRed:0.29 green:0.87 blue:0.50 alpha:0.90]
        : (ratio >= 0.60 ? [UIColor colorWithRed:0.98 green:0.80 blue:0.08 alpha:0.90]
                         : [UIColor colorWithRed:0.97 green:0.44 blue:0.44 alpha:0.90]);
    self.mainLabel.textColor = c;

    NSMutableArray *parts = [NSMutableArray array];
    if ([self pref:@"showCPU" def:NO])
        [parts addObject:[NSString stringWithFormat:@"C%.0f%%", [self cpuPercent]]];
    if ([self pref:@"showRAM" def:NO])
        [parts addObject:[NSString stringWithFormat:@"R%.0f%%", [self ramPercent]]];
    if ([self pref:@"showTemp" def:NO])
        [parts addObject:[self tempText]];
    self.subLabel.text = [parts componentsJoinedByString:@" "];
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
