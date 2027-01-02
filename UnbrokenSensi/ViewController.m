#import "ViewController.h"
#import <WebKit/WebKit.h>
#import <AVFoundation/AVFoundation.h>
#import <Photos/Photos.h>
#import <CoreMedia/CoreMedia.h>
#import <QuartzCore/QuartzCore.h>
#include <mach/mach.h>
#import <objc/message.h>
#include <sys/utsname.h>

@interface ViewController () <WKScriptMessageHandler, WKNavigationDelegate>
@property (nonatomic, strong) WKWebView *webView;
@property (nonatomic, strong) AVPlayer *introPlayer;
@property (nonatomic, strong) AVPlayerLayer *introLayer;
@property (nonatomic, strong) UIView *introView;
@property (nonatomic, strong) AVPlayer *headerPlayer;
@property (nonatomic, strong) AVAudioPlayer *activationPlayer;
@property (nonatomic, strong) AVPlayerLayer *headerLayer;
@property (nonatomic, assign) CGFloat headerHeight;
@property (nonatomic, assign) unsigned long long photosBytes;
@property (nonatomic, assign) BOOL breakdownRequested;
@property (nonatomic, strong) CADisplayLink *fpsDisplayLink;
@property (nonatomic, strong) NSTimer *fpsMetricsTimer;
@property (nonatomic, assign) NSInteger fpsFrameCount;
@property (nonatomic, assign) CFTimeInterval fpsLastTime;
@property (nonatomic, assign) double currentFPS;
@property (nonatomic, assign) double previousOverlayFPS;
@property (nonatomic, assign) unsigned long long prevCpuUsed;
@property (nonatomic, assign) unsigned long long prevCpuTotal;
@property (nonatomic, strong) UIWindow *fpsWindow;
@property (nonatomic, strong) UILabel *fpsWindowLabel;
@property (nonatomic, copy) NSString *pendingGameVariant;
@property (nonatomic, copy) NSArray<NSString *> *overlaySelection;
@property (nonatomic, copy) NSDictionary *latestFPSMetrics;
@end

@implementation ViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithRed:0.05 green:0.03 blue:0.10 alpha:1];
    [self setupWebView];
    [self setupHeaderVideo];
    [self loadApp];
    // Play the entrance animation natively (WKWebView video was static/glitchy
    // on iPhone 7 Plus). The page skips its web intro via nativeIntroPlayed.
    [self playNativeIntro];
    // Re-read exact storage every time the user returns to the app.
    [[NSNotificationCenter defaultCenter] addObserver:self
        selector:@selector(pushFreshDeviceInfo)
        name:UIApplicationDidBecomeActiveNotification object:nil];
}

- (void)pushFreshDeviceInfo {
    // resumeHeaderAfterReturn: background animation must keep working
    // after ACTIVATION opens Free Fire and the user comes back.
    if (self.headerPlayer && !self.headerLayer.hidden) {
        [self.headerPlayer play];
    }
    NSString *js = [NSString stringWithFormat:
        @"window.UnbrokenDevice = %@; if (window.onDeviceInfo) window.onDeviceInfo(window.UnbrokenDevice);"
         "document.querySelectorAll('video').forEach(function(v){ v.muted = true; var p = v.play(); if (p) p.catch(function(){}); });",
        [self deviceInfoJSON]];
    [self.webView evaluateJavaScript:js completionHandler:nil];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    self.webView.frame = self.view.bounds;
    [self layoutHeaderVideo];
}

#pragma mark - Web view

- (void)setupWebView {
    WKWebViewConfiguration *config = [[WKWebViewConfiguration alloc] init];
    WKUserContentController *ucc = [[WKUserContentController alloc] init];

    // Inject real device info before any page script runs:
    // window.UnbrokenDevice = {model, iosVersion, totalStorage, freeStorage, usedStorage}
    NSString *js = [NSString stringWithFormat:@"window.UnbrokenDevice = %@;", [self deviceInfoJSON]];
    WKUserScript *script = [[WKUserScript alloc] initWithSource:js
                                                  injectionTime:WKUserScriptInjectionTimeAtDocumentStart
                                               forMainFrameOnly:YES];
    [ucc addUserScript:script];
    [ucc addScriptMessageHandler:self name:@"deviceInfo"];
    [ucc addScriptMessageHandler:self name:@"openFreeFire"];
    [ucc addScriptMessageHandler:self name:@"headerVideo"];
    [ucc addScriptMessageHandler:self name:@"playActivation"];
    [ucc addScriptMessageHandler:self name:@"cleanStorage"];
    [ucc addScriptMessageHandler:self name:@"requestStorageBreakdown"];
    [ucc addScriptMessageHandler:self name:@"activeFPS"];
    [ucc addScriptMessageHandler:self name:@"startFPSMetrics"];
    config.userContentController = ucc;
    config.allowsInlineMediaPlayback = YES;
    if (@available(iOS 10.0, *)) {
        config.mediaTypesRequiringUserActionForPlayback = WKAudiovisualMediaTypeNone;
    }

    self.webView = [[WKWebView alloc] initWithFrame:self.view.bounds configuration:config];
    self.webView.navigationDelegate = self;
    self.webView.opaque = NO; if(@available(iOS 11.0,*)) self.webView.scrollView.contentInsetAdjustmentBehavior=UIScrollViewContentInsetAdjustmentNever;
    self.webView.backgroundColor = [UIColor clearColor];
    self.webView.scrollView.backgroundColor = [UIColor clearColor];
    // Feel like a native app, not a website: no bounce, no pinch zoom,
    // no scroll indicators, no link preview / callout.
    self.webView.scrollView.bounces = NO;
    self.webView.scrollView.alwaysBounceVertical = NO;
    self.webView.scrollView.alwaysBounceHorizontal = NO;
    self.webView.scrollView.showsVerticalScrollIndicator = NO;
    self.webView.scrollView.showsHorizontalScrollIndicator = NO;
    self.webView.scrollView.pinchGestureRecognizer.enabled = NO;
    if (@available(iOS 13.0, *)) {
        self.webView.allowsLinkPreview = NO;
    }
    self.webView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.view addSubview:self.webView];
}

- (void)loadApp {
    NSString *wwwPath = [[NSBundle mainBundle] pathForResource:@"www" ofType:nil];
    NSString *indexPath = [wwwPath stringByAppendingPathComponent:@"index.html"];
    NSURL *indexURL = [NSURL fileURLWithPath:indexPath];
    NSURL *wwwURL = [NSURL fileURLWithPath:wwwPath isDirectory:YES];
    [self.webView loadFileURL:indexURL allowingReadAccessToURL:wwwURL];
}



#pragma mark - Native header background video (no web play button)

- (void)setupHeaderVideo {
    NSString *wwwPath = [[NSBundle mainBundle] pathForResource:@"www" ofType:nil];
    NSString *path = [wwwPath stringByAppendingPathComponent:@"assets/header-yuta.mp4"];
    if (![[NSFileManager defaultManager] fileExistsAtPath:path]) return;
    self.headerHeight = 320;
    AVPlayerItem *item = [AVPlayerItem playerItemWithURL:[NSURL fileURLWithPath:path]];
    self.headerPlayer = [AVPlayer playerWithPlayerItem:item];
    self.headerPlayer.muted = YES;
    self.headerPlayer.actionAtItemEnd = AVPlayerActionAtItemEndNone;
    [[NSNotificationCenter defaultCenter] addObserver:self
        selector:@selector(headerVideoLoop:)
        name:AVPlayerItemDidPlayToEndTimeNotification object:item];
    self.headerLayer = [AVPlayerLayer playerLayerWithPlayer:self.headerPlayer];
    self.headerLayer.videoGravity = AVLayerVideoGravityResizeAspectFill;
    self.headerLayer.backgroundColor = [UIColor blackColor].CGColor;
    [self.view.layer insertSublayer:self.headerLayer atIndex:0];
    [self layoutHeaderVideo];
    [self.headerPlayer play];
}

- (void)headerVideoLoop:(NSNotification *)note {
    [self.headerPlayer seekToTime:kCMTimeZero];
    [self.headerPlayer play];
}

- (void)layoutHeaderVideo {
    CGFloat h = self.headerHeight > 0 ? self.headerHeight : 320;
    self.headerLayer.frame = CGRectMake(0, 0, self.view.bounds.size.width, h);
}

#pragma mark - Native entrance animation

- (void)playNativeIntro {
    NSString *wwwPath = [[NSBundle mainBundle] pathForResource:@"www" ofType:nil];
    NSString *introPath = [wwwPath stringByAppendingPathComponent:@"assets/intro.mp4"];
    if (![[NSFileManager defaultManager] fileExistsAtPath:introPath]) return;
    NSURL *url = [NSURL fileURLWithPath:introPath];
    self.introPlayer = [AVPlayer playerWithURL:url];
    self.introPlayer.actionAtItemEnd = AVPlayerActionAtItemEndPause;
    self.introView = [[UIView alloc] initWithFrame:self.view.bounds];
    self.introView.backgroundColor = [UIColor blackColor];
    self.introView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.introLayer = [AVPlayerLayer playerLayerWithPlayer:self.introPlayer];
    self.introLayer.frame = self.introView.bounds;
    self.introLayer.videoGravity = AVLayerVideoGravityResizeAspectFill;
    [self.introView.layer addSublayer:self.introLayer];
    [self.view addSubview:self.introView];
    [[NSNotificationCenter defaultCenter] addObserver:self
        selector:@selector(introDidFinish:)
        name:AVPlayerItemDidPlayToEndTimeNotification
        object:self.introPlayer.currentItem];
    // Safety fallback: never trap the user on the intro.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(9.5 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{ [self finishIntro]; });
    [self.introPlayer play];
}

- (void)introDidFinish:(NSNotification *)note { [self finishIntro]; }

- (void)finishIntro {
    if (!self.introView) return;
    UIView *view = self.introView;
    self.introView = nil;
    [self.introPlayer pause];
    [UIView animateWithDuration:0.35 animations:^{ view.alpha = 0; }
                     completion:^(BOOL done) {
        [view removeFromSuperview];
        self.introPlayer = nil;
        self.introLayer = nil;
        // kickHeaderVideo: start header background automatically, no tap.
        [self pushFreshDeviceInfo];
    }];
}

#pragma mark - Device info

- (NSString *)deviceModelIdentifier {
    struct utsname systemInfo;
    uname(&systemInfo);
    return [NSString stringWithCString:systemInfo.machine encoding:NSUTF8StringEncoding];
}

- (NSDictionary *)deviceInfo {
    NSString *home = NSHomeDirectory();
    NSDictionary *attrs = [[NSFileManager defaultManager] attributesOfFileSystemForPath:home error:nil];
    unsigned long long total = [attrs[NSFileSystemSize] unsignedLongLongValue];
    unsigned long long freeSpace = [attrs[NSFileSystemFreeSize] unsignedLongLongValue];
    unsigned long long used = (total > freeSpace) ? (total - freeSpace) : 0;
    UIDevice *device = [UIDevice currentDevice];
    return @{
        @"model": [self deviceModelIdentifier] ?: @"",
        @"deviceName": device.name ?: @"",
        @"iosVersion": device.systemVersion ?: @"",
        @"systemName": device.systemName ?: @"",
        @"totalStorage": @(total),
        @"freeStorage": @(freeSpace),
        @"usedStorage": @(used),
        @"totalBytes": @(total),
        @"freeBytes": @(freeSpace),
        @"usedBytes": @(used),
        @"nativeIntroPlayed": @YES,
        @"nativeHeaderVideo": @YES,
        @"cacheBytes": @([self appCacheBytes]),
        @"appsBytes": @([self appsBytes]),
        @"filesBytes": @([self filesBytes]),
        @"photosBytes": @(self.photosBytes),
        @"photosAuthorized": @([self photosAuthorized])
    };
}

- (NSString *)deviceInfoJSON {
    NSData *data = [NSJSONSerialization dataWithJSONObject:[self deviceInfo] options:0 error:nil];
    return data ? [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] : @"{}";
}

#pragma mark - WKScriptMessageHandler

// From JS:
//   window.webkit.messageHandlers.deviceInfo.postMessage(null);
//   -> calls window.onDeviceInfo({...}) if defined
//   window.webkit.messageHandlers.openFreeFire.postMessage(null);
- (void)userContentController:(WKUserContentController *)userContentController
      didReceiveScriptMessage:(WKScriptMessage *)message {
    if ([message.name isEqualToString:@"deviceInfo"]) {
        NSString *js = [NSString stringWithFormat:
            @"window.UnbrokenDevice = %@; if (window.onDeviceInfo) window.onDeviceInfo(window.UnbrokenDevice);",
            [self deviceInfoJSON]];
        [self.webView evaluateJavaScript:js completionHandler:nil];
    } else if ([message.name isEqualToString:@"headerVideo"]) {
        if ([message.body isKindOfClass:[NSDictionary class]]) {
            NSNumber *h = message.body[@"height"];
            if (h) { self.headerHeight = h.doubleValue; [self layoutHeaderVideo]; }
            NSNumber *vis = message.body[@"visible"];
            if (vis) {
                self.headerLayer.hidden = !vis.boolValue;
                if (vis.boolValue) [self.headerPlayer play]; else [self.headerPlayer pause];
            }
        }
    } else if ([message.name isEqualToString:@"requestStorageBreakdown"]) {
        [self requestStorageBreakdown];
    } else if ([message.name isEqualToString:@"cleanStorage"]) {
        [self cleanStorage];
    } else if ([message.name isEqualToString:@"playActivation"]) {
        [self playActivationSound];
    } else if ([message.name isEqualToString:@"activeFPS"]) {
        NSString *variant = @"";
        id overlay = nil;
        if ([message.body isKindOfClass:[NSString class]]) {
            variant = message.body;
        } else if ([message.body isKindOfClass:[NSArray class]]) {
            overlay = message.body;
        } else if ([message.body isKindOfClass:[NSDictionary class]]) {
            if ([message.body[@"variant"] isKindOfClass:[NSString class]]) variant = message.body[@"variant"];
            overlay = message.body[@"overlay"] ?: message.body[@"overlayItems"] ?: message.body[@"items"];
        }
        [self setOverlaySelectionFromObject:overlay];
        [self activeFPS:variant openGame:([message.body isKindOfClass:[NSDictionary class]] && message.body[@"openGame"] ? [message.body[@"openGame"] boolValue] : YES)];
    } else if ([message.name isEqualToString:@"startFPSMetrics"]) {
        if ([message.body isKindOfClass:[NSDictionary class]] &&
            (message.body[@"overlay"] || message.body[@"overlayItems"] || message.body[@"items"])) {
            [self setOverlaySelectionFromObject:message.body[@"overlay"] ?: message.body[@"overlayItems"] ?: message.body[@"items"]];
        } else if ([message.body isKindOfClass:[NSArray class]]) {
            [self setOverlaySelectionFromObject:message.body];
        }
        [self startFPSMetrics];
    } else if ([message.name isEqualToString:@"openFreeFire"]) {
        NSString *variant = [message.body isKindOfClass:[NSString class]] ? message.body : @"";
        [self openFreeFireVariant:variant];
    }
}

- (unsigned long long)sizeOfDirectory:(NSString *)path {
    unsigned long long total = 0;
    NSDirectoryEnumerator *e = [[NSFileManager defaultManager] enumeratorAtPath:path];
    for (NSString *f in e) {
        NSDictionary *a = [[NSFileManager defaultManager] attributesOfItemAtPath:[path stringByAppendingPathComponent:f] error:nil];
        if ([a[NSFileType] isEqualToString:NSFileTypeRegular]) total += [a[NSFileSize] unsignedLongLongValue];
    }
    return total;
}
- (unsigned long long)appCacheBytes {
    NSString *caches = NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES).firstObject;
    return [self sizeOfDirectory:caches] + [self sizeOfDirectory:NSTemporaryDirectory()];
}
- (unsigned long long)filesBytes { NSString *d=NSSearchPathForDirectoriesInDomains(NSDocumentDirectory,NSUserDomainMask,YES).firstObject; return [self sizeOfDirectory:d]; }
- (unsigned long long)appsBytes {
  unsigned long long total=0;
  @try { Class c=NSClassFromString(@"LSApplicationWorkspace"); id ws=[c performSelector:NSSelectorFromString(@"defaultWorkspace")]; NSArray *apps=[ws performSelector:NSSelectorFromString(@"allApplications")];
    for(id app in apps){ for(NSString *k in @[@"staticDiskUsage",@"dynamicDiskUsage"]){ @try{NSNumber *n=[app valueForKey:k]; if(n) total+=n.unsignedLongLongValue;}@catch(NSException *e){} } }
  }@catch(NSException *e){}
  NSDictionary *attrs=[[NSFileManager defaultManager] attributesOfFileSystemForPath:NSHomeDirectory() error:nil];
  unsigned long long cap=[attrs[NSFileSystemSize] unsignedLongLongValue]; unsigned long long freeSpace=[attrs[NSFileSystemFreeSize] unsignedLongLongValue];
  unsigned long long used=cap>freeSpace?cap-freeSpace:0;
  unsigned long long systemEst=cap/8; if(systemEst>12ULL*1000*1000*1000) systemEst=12ULL*1000*1000*1000;
  unsigned long long accounted=self.photosBytes+[self filesBytes]+[self appCacheBytes]+systemEst;
  unsigned long long derived=used>accounted?used-accounted:0;
  return total>derived?total:derived;
}
- (BOOL)photosAuthorized { PHAuthorizationStatus st; if(@available(iOS 14.0,*)) st=[PHPhotoLibrary authorizationStatusForAccessLevel:PHAccessLevelReadWrite]; else st=[PHPhotoLibrary authorizationStatus]; return st==PHAuthorizationStatusAuthorized||st==PHAuthorizationStatusLimited; }
- (void)requestStorageBreakdown {
  void (^calc)(void)=^{ dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{
    unsigned long long total=0;
    PHFetchOptions *opt=[[PHFetchOptions alloc] init]; opt.includeAllBurstAssets=YES; opt.includeHiddenAssets=YES;
    PHFetchResult *r=[PHAsset fetchAssetsWithOptions:opt];
    for(PHAsset *a in r){ @autoreleasepool{ unsigned long long assetTotal=0;
      for(PHAssetResource *res in [PHAssetResource assetResourcesForAsset:a]){ @try{ NSNumber *sz=[res valueForKey:@"fileSize"]; if(sz) assetTotal+=sz.unsignedLongLongValue; }@catch(NSException *e){} }
      if(assetTotal==0){ if(a.mediaType==PHAssetMediaTypeVideo) assetTotal=(unsigned long long)(a.duration*2500000); else assetTotal=(unsigned long long)a.pixelWidth*a.pixelHeight/4; }
      total+=assetTotal;
    }}
    dispatch_async(dispatch_get_main_queue(),^{ self.photosBytes=total; [self pushFreshDeviceInfo]; });
  }); };
  PHAuthorizationStatus st;
  if(@available(iOS 14.0,*)) st=[PHPhotoLibrary authorizationStatusForAccessLevel:PHAccessLevelReadWrite]; else st=[PHPhotoLibrary authorizationStatus];
  if(st==PHAuthorizationStatusAuthorized||st==PHAuthorizationStatusLimited) calc();
  else if(st==PHAuthorizationStatusNotDetermined){
    if(@available(iOS 14.0,*)) [PHPhotoLibrary requestAuthorizationForAccessLevel:PHAccessLevelReadWrite handler:^(PHAuthorizationStatus s){ if(s==PHAuthorizationStatusAuthorized||s==PHAuthorizationStatusLimited) calc(); else dispatch_async(dispatch_get_main_queue(),^{ [self pushFreshDeviceInfo]; }); }];
    else [PHPhotoLibrary requestAuthorization:^(PHAuthorizationStatus s){ if(s==PHAuthorizationStatusAuthorized||s==PHAuthorizationStatusLimited) calc(); else dispatch_async(dispatch_get_main_queue(),^{ [self pushFreshDeviceInfo]; }); }];
  } else {
    NSURL *u=[NSURL URLWithString:UIApplicationOpenSettingsURLString];
    [[UIApplication sharedApplication] openURL:u options:@{} completionHandler:nil];
  }
}
- (void)cleanStorage {
    unsigned long long before = [self appCacheBytes];
    NSString *caches = NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES).firstObject;
    NSFileManager *fm = [NSFileManager defaultManager];
    for (NSString *dir in @[caches, NSTemporaryDirectory()]) {
        for (NSString *f in [fm contentsOfDirectoryAtPath:dir error:nil]) {
            [fm removeItemAtPath:[dir stringByAppendingPathComponent:f] error:nil];
        }
    }
    NSSet *types = [NSSet setWithArray:@[WKWebsiteDataTypeDiskCache, WKWebsiteDataTypeMemoryCache, WKWebsiteDataTypeOfflineWebApplicationCache, WKWebsiteDataTypeFetchCache, WKWebsiteDataTypeServiceWorkerRegistrations]];
    [[WKWebsiteDataStore defaultDataStore] removeDataOfTypes:types modifiedSince:[NSDate dateWithTimeIntervalSince1970:0] completionHandler:^{
        unsigned long long after = [self appCacheBytes];
        unsigned long long freed = before > after ? before - after : 0;
        NSString *js = [NSString stringWithFormat:@"window.UnbrokenDevice = %@; if (window.onDeviceInfo) window.onDeviceInfo(window.UnbrokenDevice); if (window.onStorageCleaned) window.onStorageCleaned({freedBytes:%llu});", [self deviceInfoJSON], freed];
        [self.webView evaluateJavaScript:js completionHandler:nil];
    }];
}
- (void)playActivationSound {
    NSString *wwwPath = [[NSBundle mainBundle] pathForResource:@"www" ofType:nil];
    NSString *path = [wwwPath stringByAppendingPathComponent:@"assets/activation.m4a"];
    if (![[NSFileManager defaultManager] fileExistsAtPath:path]) return;
    NSError *err = nil;
    [[AVAudioSession sharedInstance] setCategory:AVAudioSessionCategoryPlayback error:nil];
    [[AVAudioSession sharedInstance] setActive:YES error:nil];
    self.activationPlayer = [[AVAudioPlayer alloc] initWithContentsOfURL:[NSURL fileURLWithPath:path] error:&err];
    self.activationPlayer.volume = 1.0;
    [self.activationPlayer prepareToPlay];
    [self.activationPlayer play];
}

- (void)openFreeFireVariant:(NSString *)variant {
    // Let the ACTIVATION sound finish fully before leaving to Free Fire.
    if (self.activationPlayer.isPlaying) {
        NSTimeInterval soundRemaining = self.activationPlayer.duration - self.activationPlayer.currentTime + 0.15;
        if (soundRemaining > 0.05 && soundRemaining < 4.0) {
            NSString *v = [variant copy];
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(soundRemaining * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{ [self openFreeFireVariant:v]; });
            return;
        }
    }
    BOOL maxFirst = [variant.lowercaseString containsString:@"max"];
    NSArray<NSString *> *schemes = maxFirst ? @[@"freefiremax://", @"freefire://"]
                                            : @[@"freefire://", @"freefiremax://"];
    // Prefer selected variant, but use whichever Free Fire is installed.
    for (NSString *scheme in schemes) {
        NSURL *url = [NSURL URLWithString:scheme];
        if ([[UIApplication sharedApplication] canOpenURL:url]) {
            [[UIApplication sharedApplication] openURL:url options:@{} completionHandler:nil];
            return;
        }
    }
    [self openFirstAvailableScheme:schemes index:0];
}

- (void)openFirstAvailableScheme:(NSArray<NSString *> *)schemes index:(NSUInteger)index {
    if (index >= schemes.count) return;
    NSURL *url = [NSURL URLWithString:schemes[index]];
    [[UIApplication sharedApplication] openURL:url options:@{} completionHandler:^(BOOL success) {
        if (!success) [self openFirstAvailableScheme:schemes index:index + 1];
    }];
}

- (void)webView:(WKWebView *)webView
    decidePolicyForNavigationAction:(WKNavigationAction *)navigationAction
                    decisionHandler:(void (^)(WKNavigationActionPolicy))decisionHandler {
    NSString *scheme = navigationAction.request.URL.scheme.lowercaseString ?: @"";
    if ([scheme isEqualToString:@"freefire"] || [scheme isEqualToString:@"freefiremax"]) {
        [self openFreeFireVariant:([scheme isEqualToString:@"freefiremax"] ? @"max" : @"normal")];
        decisionHandler(WKNavigationActionPolicyCancel);
        return;
    }
    decisionHandler(WKNavigationActionPolicyAllow);
}


#pragma mark - FPS metrics + own FPS window

// Overlay selection from JS, e.g. {variant:"max", overlay:["fps","cpu","ram","temp"]}.
// Unknown/duplicate entries are dropped, order is preserved, and an
// empty/missing selection defaults to FPS only.
- (void)setOverlaySelectionFromObject:(id)object {
    NSArray *items = nil;
    if ([object isKindOfClass:[NSArray class]]) items = object;
    else if ([object isKindOfClass:[NSString class]] && [(NSString *)object length] > 0) items = @[object];
    NSMutableArray<NSString *> *selection = [NSMutableArray array];
    for (id item in items) {
        if (![item isKindOfClass:[NSString class]]) continue;
        NSString *key = [[item lowercaseString] stringByTrimmingCharactersInSet:
                         [NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if ([key isEqualToString:@"temperature"] || [key isEqualToString:@"thermal"]) key = @"temp";
        if ([key isEqualToString:@"memory"]) key = @"ram";
        if (([key isEqualToString:@"fps"] || [key isEqualToString:@"cpu"] ||
             [key isEqualToString:@"ram"] || [key isEqualToString:@"temp"]) &&
            ![selection containsObject:key]) {
            [selection addObject:key];
        }
    }
    self.overlaySelection = selection.count > 0 ? [selection copy] : @[@"fps"];
}

- (NSArray<NSString *> *)currentOverlaySelection {
    return self.overlaySelection.count > 0 ? self.overlaySelection : @[@"fps"];
}

- (void)startFPSMetrics {
    if (!self.fpsDisplayLink) {
        self.fpsDisplayLink = [CADisplayLink displayLinkWithTarget:self selector:@selector(fpsTick:)];
        if (@available(iOS 15.0, *)) {
            float maxFps = (float)[UIScreen mainScreen].maximumFramesPerSecond;
            self.fpsDisplayLink.preferredFrameRateRange = CAFrameRateRangeMake(30, maxFps, maxFps);
        }
        [self.fpsDisplayLink addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
    }
    if (!self.fpsMetricsTimer) {
        self.fpsMetricsTimer = [NSTimer timerWithTimeInterval:0.5 target:self selector:@selector(pushFPSMetrics) userInfo:nil repeats:YES];
        [[NSRunLoop mainRunLoop] addTimer:self.fpsMetricsTimer forMode:NSRunLoopCommonModes];
    }
    [self pushFPSMetrics];
}

- (void)fpsTick:(CADisplayLink *)link {
    if (self.fpsLastTime == 0) { self.fpsLastTime = link.timestamp; self.fpsFrameCount = 0; return; }
    self.fpsFrameCount++;
    CFTimeInterval elapsed = link.timestamp - self.fpsLastTime;
    if (elapsed >= 0.5) {
        self.currentFPS = self.fpsFrameCount / elapsed;
        self.fpsFrameCount = 0;
        self.fpsLastTime = link.timestamp;
    }
}

- (double)cpuUsagePercent {
    host_cpu_load_info_data_t info;
    mach_msg_type_number_t count = HOST_CPU_LOAD_INFO_COUNT;
    if (host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, (host_info_t)&info, &count) != KERN_SUCCESS) return 0;
    unsigned long long user = info.cpu_ticks[CPU_STATE_USER];
    unsigned long long system = info.cpu_ticks[CPU_STATE_SYSTEM];
    unsigned long long idle = info.cpu_ticks[CPU_STATE_IDLE];
    unsigned long long nice = info.cpu_ticks[CPU_STATE_NICE];
    if (self.prevCpuTotal == 0) {
        self.prevCpuUsed = user + system + nice;
        self.prevCpuTotal = user + system + idle + nice;
        return 0;
    }
    unsigned long long used = user + system + nice;
    unsigned long long total = used + idle;
    unsigned long long dUsed = used - self.prevCpuUsed;
    unsigned long long dTotal = total - self.prevCpuTotal;
    self.prevCpuUsed = used;
    self.prevCpuTotal = total;
    return dTotal > 0 ? (100.0 * dUsed / dTotal) : 0;
}

- (NSDictionary *)fpsMetrics {
    unsigned long long totalRam = [NSProcessInfo processInfo].physicalMemory;
    vm_statistics64_data_t vm;
    mach_msg_type_number_t count = HOST_VM_INFO64_COUNT;
    unsigned long long usedRam = 0;
    if (host_statistics64(mach_host_self(), HOST_VM_INFO64, (host_info_t)&vm, &count) == KERN_SUCCESS) {
        vm_size_t pageSize = 0;
        host_page_size(mach_host_self(), &pageSize);
        usedRam = (unsigned long long)(vm.active_count + vm.wire_count + vm.compressor_page_count) * pageSize;
        if (usedRam > totalRam) usedRam = totalRam;
    }
    NSProcessInfoThermalState thermal = [NSProcessInfo processInfo].thermalState;
    NSArray *labels = @[@"Nominal", @"Fair", @"Serious", @"Critical"];
    NSArray *temps = @[@32, @38, @42, @46];
    NSInteger idx = MIN(MAX((NSInteger)thermal, 0), 3);
    double fps = self.currentFPS > 0 ? self.currentFPS : [UIScreen mainScreen].maximumFramesPerSecond;
    return @{
        @"fps": @(round(fps)),
        @"maxFps": @([UIScreen mainScreen].maximumFramesPerSecond),
        @"refreshRate": @([UIScreen mainScreen].maximumFramesPerSecond),
        @"cpuPercent": @([self cpuUsagePercent]),
        @"ramUsedBytes": @(usedRam),
        @"ramTotalBytes": @(totalRam),
        @"ramPercent": @(totalRam > 0 ? 100.0 * usedRam / totalRam : 0),
        @"thermalState": @(thermal),
        @"thermalLabel": labels[idx],
        @"temperatureEstimateC": temps[idx]
    };
}

- (void)pushFPSMetrics {
    NSDictionary *m = [self fpsMetrics];
    self.latestFPSMetrics = m;
    NSData *data = [NSJSONSerialization dataWithJSONObject:m options:0 error:nil];
    if (data) {
        NSString *json = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
        NSString *js = [NSString stringWithFormat:@"if (window.onFPSMetrics) window.onFPSMetrics(%@);", json];
        [self.webView evaluateJavaScript:js completionHandler:nil];
    }
    [self updateFPSWindowWithMetrics:m];
}

#pragma mark - FPS window (own UIWindow, no picture-in-picture)

- (void)showFPSWindow {
    if (!self.fpsWindow) {
        CGRect frame = CGRectMake(12, 54, 140, 60);
        UIWindow *window = nil;
        if (@available(iOS 13.0, *)) {
            for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
                if ([scene isKindOfClass:[UIWindowScene class]]) {
                    window = [[UIWindow alloc] initWithWindowScene:(UIWindowScene *)scene];
                    break;
                }
            }
        }
        if (!window) window = [[UIWindow alloc] initWithFrame:frame];
        window.frame = frame;
        window.windowLevel = UIWindowLevelStatusBar + 100;
        window.backgroundColor = [UIColor clearColor];
        window.rootViewController = [UIViewController new];
        window.rootViewController.view.backgroundColor = [UIColor clearColor];

        UIView *pill = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 140, 60)];
        pill.backgroundColor = [UIColor colorWithRed:0.04 green:0.02 blue:0.09 alpha:0.92];
        pill.layer.cornerRadius = 18;
        pill.layer.borderWidth = 1.5;
        pill.layer.borderColor = [UIColor colorWithRed:0.62 green:0.30 blue:0.98 alpha:1].CGColor;
        pill.clipsToBounds = YES;
        [window.rootViewController.view addSubview:pill];

        UILabel *label = [[UILabel alloc] initWithFrame:pill.bounds];
        label.textAlignment = NSTextAlignmentCenter;
        label.numberOfLines = 2;
        label.font = [UIFont boldSystemFontOfSize:20];
        label.textColor = [UIColor colorWithRed:0.29 green:0.87 blue:0.50 alpha:1];
        label.text = @"-- FPS";
        [pill addSubview:label];
        self.fpsWindowLabel = label;

        UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc]
            initWithTarget:self action:@selector(onFPSWindowPan:)];
        [pill addGestureRecognizer:pan];
        pill.userInteractionEnabled = YES;
        self.fpsWindow = window;
    }
    self.fpsWindow.hidden = NO;
    [self updateFPSWindowWithMetrics:self.latestFPSMetrics ?: [self fpsMetrics]];
}

- (void)onFPSWindowPan:(UIPanGestureRecognizer *)gesture {
    CGPoint move = [gesture translationInView:self.fpsWindow];
    CGRect frame = self.fpsWindow.frame;
    frame.origin.x += move.x;
    frame.origin.y += move.y;
    CGRect screen = [UIScreen mainScreen].bounds;
    frame.origin.x = MAX(0, MIN(frame.origin.x, screen.size.width - frame.size.width));
    frame.origin.y = MAX(0, MIN(frame.origin.y, screen.size.height - frame.size.height));
    self.fpsWindow.frame = frame;
    [gesture setTranslation:CGPointZero inView:self.fpsWindow];
}

- (void)updateFPSWindowWithMetrics:(NSDictionary *)metrics {
    if (!self.fpsWindowLabel || !metrics) return;
    NSMutableArray<NSString *> *parts = [NSMutableArray array];
    for (NSString *key in [self currentOverlaySelection]) {
        if ([key isEqualToString:@"fps"])
            [parts addObject:[NSString stringWithFormat:@"%ld FPS", (long)lround([metrics[@"fps"] doubleValue])]];
        else if ([key isEqualToString:@"cpu"])
            [parts addObject:[NSString stringWithFormat:@"CPU %.0f%%", [metrics[@"cpuPercent"] doubleValue]]];
        else if ([key isEqualToString:@"ram"])
            [parts addObject:[NSString stringWithFormat:@"RAM %.0f%%", [metrics[@"ramPercent"] doubleValue]]];
        else if ([key isEqualToString:@"temp"])
            [parts addObject:[NSString stringWithFormat:@"%.0f\u00B0C", [metrics[@"temperatureEstimateC"] doubleValue]]];
    }
    if (parts.count == 0)
        [parts addObject:[NSString stringWithFormat:@"%ld FPS", (long)lround([metrics[@"fps"] doubleValue])]];
    self.fpsWindowLabel.text = [parts componentsJoinedByString:@"  "];
    self.fpsWindowLabel.font = [UIFont boldSystemFontOfSize:(parts.count > 1 ? 13 : 20)];
    double cap = [metrics[@"maxFps"] doubleValue]; if (cap < 30) cap = 60;
    double fps = [metrics[@"fps"] doubleValue];
    self.fpsWindowLabel.textColor = fps >= cap * 0.92
        ? [UIColor colorWithRed:0.29 green:0.87 blue:0.50 alpha:1]
        : (fps >= cap * 0.60 ? [UIColor colorWithRed:0.98 green:0.80 blue:0.08 alpha:1]
                             : [UIColor colorWithRed:0.97 green:0.44 blue:0.44 alpha:1]);
}

- (void)activeFPS:(NSString *)variant openGame:(BOOL)openGame {
    // Prompt change: ACTIVE shows the app's own small FPS window first,
    // then enters Free Fire (Normal or MAX, whichever is installed).
    // No picture-in-picture is created anywhere in this source.
    self.pendingGameVariant = variant ?: @"";
    [self startFPSMetrics];
    [self showFPSWindow];
    if (openGame) {
        NSString *gameVariant = self.pendingGameVariant;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            [self openFreeFireVariant:gameVariant];
        });
    }
}

- (BOOL)prefersStatusBarHidden { return YES; }

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

@end
