#import "ViewController.h"
#import <WebKit/WebKit.h>
#import <AVFoundation/AVFoundation.h>
#import <Photos/Photos.h>
#import <AVKit/AVKit.h>
#import <CoreMedia/CoreMedia.h>
#import <CoreVideo/CoreVideo.h>
#import <QuartzCore/QuartzCore.h>
#include <mach/mach.h>
#import <objc/message.h>
#include <sys/utsname.h>

@interface ViewController () <WKScriptMessageHandler, WKNavigationDelegate, AVPictureInPictureControllerDelegate, AVPictureInPictureSampleBufferPlaybackDelegate>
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
@property (nonatomic, strong) AVSampleBufferDisplayLayer *pipLayer;
@property (nonatomic, strong) UIView *pipView;
@property (nonatomic, assign) NSInteger pipStartAttempts;
@property (nonatomic, strong) AVPictureInPictureController *pipController;
@property (nonatomic, strong) AVAudioPlayer *silentPlayer;
@property (nonatomic, copy) NSString *pendingGameVariant;
@property (nonatomic, assign) BOOL pipOpenedGame;
@property (nonatomic, assign) BOOL pipShouldOpenGame;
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


#pragma mark - FPS metrics + PiP overlay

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
    [self enqueueOverlayFrame:m];
}

// Live original overlay: AVSampleBufferDisplayLayer PiP (iOS 15+).
// Frames are rendered live from metrics every 0.5s, NOT a video file.
- (void)enqueueOverlayFrame:(NSDictionary *)metrics {
    if (!self.pipLayer) return;
    @try {
        if (self.pipLayer.status == AVQueuedSampleBufferRenderingStatusFailed) [self.pipLayer flush];
        CVPixelBufferRef frame = [self renderOverlayPixelBufferWithMetrics:metrics];
        if (!frame) return;
        CMVideoFormatDescriptionRef format = NULL;
        CMVideoFormatDescriptionCreateForImageBuffer(kCFAllocatorDefault, frame, &format);
        CMSampleTimingInfo timing;
        timing.presentationTimeStamp = self.pipLayer.controlTimebase ? CMTimebaseGetTime(self.pipLayer.controlTimebase) : CMClockGetTime(CMClockGetHostTimeClock());
        timing.duration = CMTimeMake(3600, 1); // keep last live frame visible, never expire to black
        timing.decodeTimeStamp = kCMTimeInvalid;
        CMSampleBufferRef sample = NULL;
        CMSampleBufferCreateReadyWithImageBuffer(kCFAllocatorDefault, frame, format, &timing, &sample);
        if (sample) {
            CFArrayRef att = CMSampleBufferGetSampleAttachmentsArray(sample, YES);
            if (att && CFArrayGetCount(att) > 0) {
                CFMutableDictionaryRef d = (CFMutableDictionaryRef)CFArrayGetValueAtIndex(att, 0);
                CFDictionarySetValue(d, kCMSampleAttachmentKey_DisplayImmediately, kCFBooleanTrue);
            }
            [self.pipLayer enqueueSampleBuffer:sample];
            CFRelease(sample);
        }
        if (format) CFRelease(format);
        CVPixelBufferRelease(frame);
    } @catch (NSException *e) {}
}

- (void)startSilentKeepAlive {
    if (self.silentPlayer && self.silentPlayer.isPlaying) return;
    NSString *www = [[NSBundle mainBundle] pathForResource:@"www" ofType:nil];
    NSString *path = [www stringByAppendingPathComponent:@"assets/activation.m4a"];
    self.silentPlayer = [[AVAudioPlayer alloc] initWithContentsOfURL:[NSURL fileURLWithPath:path] error:nil];
    self.silentPlayer.volume = 0.0;
    self.silentPlayer.numberOfLoops = -1;
    [self.silentPlayer prepareToPlay];
    [self.silentPlayer play];
}
- (void)activeFPS:(NSString *)variant openGame:(BOOL)openGame {
    (void)openGame;
    self.pipShouldOpenGame = YES;
    self.pendingGameVariant = variant ?: @"";
    self.pipOpenedGame = NO;
    [self startFPSMetrics];
    AVAudioSession *session = [AVAudioSession sharedInstance];
    [session setCategory:AVAudioSessionCategoryPlayback withOptions:AVAudioSessionCategoryOptionMixWithOthers error:nil];
    [session setActive:YES error:nil]; [self startSilentKeepAlive];
    if (@available(iOS 15.0, *)) {
        if ([AVPictureInPictureController isPictureInPictureSupported]) {
            @try {
                [self setupPiPOverlay];
                [self enqueueOverlayFrame:self.latestFPSMetrics ?: [self fpsMetrics]];
                self.pipStartAttempts = 0;
                [self tryStartPiP];
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [self openGameAfterPiP]; });
                return;
            } @catch (NSException *e) {}
        }
    }
    [self openGameAfterPiP];
}

- (void)tryStartPiP {
    if (!self.pipController || self.pipController.isPictureInPictureActive) return;
    [self enqueueOverlayFrame:self.latestFPSMetrics ?: [self fpsMetrics]];
    if (self.pipController.isPictureInPicturePossible) {
        [self.pipController startPictureInPicture];
        return;
    }
    if (++self.pipStartAttempts < 20) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [self tryStartPiP]; });
    }
}

- (void)openGameAfterPiP {
    if (!self.pipShouldOpenGame || self.pipOpenedGame) return;
    self.pipOpenedGame = YES;
    [self openFreeFireVariant:self.pendingGameVariant ?: @""];
}

- (void)setupPiPOverlay API_AVAILABLE(ios(15.0)) {
    if (self.pipController && self.pipLayer) { self.pipController.canStartPictureInPictureAutomaticallyFromInline = YES; self.pipView.hidden = NO; [self.pipLayer flush]; if (self.pipLayer.controlTimebase) CMTimebaseSetRate(self.pipLayer.controlTimebase, 1.0); return; }
    // Layer must be in a visible view hierarchy on screen.
    self.pipView = [[UIView alloc] initWithFrame:CGRectMake(8, 44, 108, 40)];
    self.pipView.backgroundColor = [UIColor clearColor];
    self.pipLayer = [[AVSampleBufferDisplayLayer alloc] init];
    self.pipLayer.frame = self.pipView.bounds;
    self.pipLayer.backgroundColor = [UIColor clearColor].CGColor;
    self.pipLayer.cornerRadius = 20;
    self.pipLayer.masksToBounds = YES;
    self.pipLayer.videoGravity = AVLayerVideoGravityResizeAspect;
    self.pipLayer.opaque = YES;
    self.pipLayer.backgroundColor = [UIColor colorWithRed:0.05 green:0.03 blue:0.10 alpha:1].CGColor;
    CMTimebaseRef tb = NULL;
    CMTimebaseCreateWithSourceClock(kCFAllocatorDefault, CMClockGetHostTimeClock(), &tb);
    if (tb) {
        CMTimebaseSetTime(tb, CMClockGetTime(CMClockGetHostTimeClock()));
        CMTimebaseSetRate(tb, 1.0);
        self.pipLayer.controlTimebase = tb;
        CFRelease(tb);
    }
    [self.pipView.layer addSublayer:self.pipLayer];
    [self.view addSubview:self.pipView];
    [self.view bringSubviewToFront:self.pipView];
    // Correct iOS 15 API: ContentSource, not controller initializer.
    AVPictureInPictureControllerContentSource *source =
        [[AVPictureInPictureControllerContentSource alloc] initWithSampleBufferDisplayLayer:self.pipLayer playbackDelegate:self];
    self.pipController = [[AVPictureInPictureController alloc] initWithContentSource:source];
    self.pipController.delegate = self;
    self.pipController.canStartPictureInPictureAutomaticallyFromInline = YES;
    if (@available(iOS 14.0, *)) self.pipController.requiresLinearPlayback = YES;
}

- (CVPixelBufferRef)renderOverlayPixelBufferWithMetrics:(NSDictionary *)metrics {
    if (!metrics) metrics = self.latestFPSMetrics ?: [self fpsMetrics];
    self.latestFPSMetrics = metrics;
    const int W = 480, H = 172;
    CVPixelBufferRef pixelBuffer = NULL;
    // IOSurface-backed is REQUIRED: PiP renders out-of-process, a plain
    // heap pixel buffer shows as black in the PiP window.
    NSDictionary *attrs = @{(id)kCVPixelBufferCGImageCompatibilityKey: @YES,
                            (id)kCVPixelBufferCGBitmapContextCompatibilityKey: @YES,
                            (id)kCVPixelBufferIOSurfacePropertiesKey: @{},
                            (id)kCVPixelBufferMetalCompatibilityKey: @YES};
    if (CVPixelBufferCreate(kCFAllocatorDefault, W, H, kCVPixelFormatType_32BGRA,
                            (__bridge CFDictionaryRef)attrs, &pixelBuffer) != kCVReturnSuccess) return NULL;
    CVPixelBufferLockBaseAddress(pixelBuffer, 0);
    void *base = CVPixelBufferGetBaseAddress(pixelBuffer);
    size_t bytesPerRow = CVPixelBufferGetBytesPerRow(pixelBuffer);
    CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx = CGBitmapContextCreate(base, W, H, 8, bytesPerRow, space,
                                             kCGImageAlphaPremultipliedFirst | kCGBitmapByteOrder32Little);
    if (ctx) {
        CGContextSetRGBFillColor(ctx, 0.05, 0.03, 0.10, 1);
        CGContextFillRect(ctx, CGRectMake(0, 0, W, H));
        double fps = [metrics[@"fps"] doubleValue]; // live device FPS from CADisplayLink
        double cpu = [metrics[@"cpuPercent"] doubleValue];
        double ram = [metrics[@"ramPercent"] doubleValue];
        double temp = [metrics[@"temperatureEstimateC"] doubleValue];
        UIColor *green = [UIColor colorWithRed:0.2 green:1 blue:0.45 alpha:1];
        UIColor *yellow = [UIColor colorWithRed:1 green:0.85 blue:0.2 alpha:1];
        UIColor *red = [UIColor colorWithRed:1 green:0.25 blue:0.3 alpha:1];
        UIColor *white = [UIColor whiteColor];
        NSArray<NSString *> *selection = [self currentOverlaySelection];

        // One entry per selected metric: @[value, label, colour].
        NSMutableArray<NSArray *> *entries = [NSMutableArray array];
        for (NSString *key in selection) {
            if ([key isEqualToString:@"fps"]) {
                double cap = [metrics[@"maxFps"] doubleValue]; if (cap < 30) cap = 60;
                UIColor *c = fps >= cap*0.92 ? green : fps >= cap*0.6 ? yellow : red;
                double delta = self.previousOverlayFPS > 0 ? round(fps) - round(self.previousOverlayFPS) : 0;
                NSString *deltaText = delta > 0 ? [NSString stringWithFormat:@"+%d", (int)delta]
                                    : delta < 0 ? [NSString stringWithFormat:@"%d", (int)delta] : @"0";
                [entries addObject:@[[NSString stringWithFormat:@"%d", (int)round(fps)], @"FPS", c, deltaText]];
            } else if ([key isEqualToString:@"cpu"]) {
                UIColor *c = cpu < 60 ? green : cpu < 85 ? yellow : red;
                [entries addObject:@[[NSString stringWithFormat:@"%d%%", (int)round(cpu)], @"CPU", c]];
            } else if ([key isEqualToString:@"ram"]) {
                UIColor *c = ram < 70 ? green : ram < 90 ? yellow : red;
                [entries addObject:@[[NSString stringWithFormat:@"%d%%", (int)round(ram)], @"RAM", c]];
            } else if ([key isEqualToString:@"temp"]) {
                UIColor *c = temp < 40 ? green : temp < 45 ? yellow : red;
                [entries addObject:@[[NSString stringWithFormat:@"%d\u00B0C", (int)round(temp)], @"TEMP", c]];
            }
        }
        if (entries.count == 0) {
            double cap = [metrics[@"maxFps"] doubleValue]; if (cap < 30) cap = 60;
            UIColor *c = fps >= cap*0.92 ? green : fps >= cap*0.6 ? yellow : red;
            [entries addObject:@[[NSString stringWithFormat:@"%d", (int)round(fps)], @"FPS", c, @"0"]];
        }
        self.previousOverlayFPS = fps;


        UIGraphicsPushContext(ctx);
        // Flip: bitmap context origin is bottom-left.
        CGContextTranslateCTM(ctx, 0, H);
        CGContextScaleCTM(ctx, 1, -1);
        // Pill background + purple border (v3 shape)
        CGFloat radius = entries.count == 1 ? H/2.0 : 52;
        UIBezierPath *pill = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(4,4,W-8,H-8) cornerRadius:radius];
        [[UIColor colorWithRed:0.05 green:0.03 blue:0.10 alpha:1] setFill]; [pill fill];
        [[UIColor colorWithRed:0.55 green:0.25 blue:1.0 alpha:1] setStroke]; pill.lineWidth = 5; [pill stroke];
        // Yuta avatar (app icon) in a circle on the left, red dot top-left
        CGFloat avD = entries.count == 1 ? 70 : 62;
        CGRect avRect = CGRectMake(22, (H-avD)/2, avD, avD);
        UIImage *avatar = [UIImage imageNamed:@"AppIcon"];
        if (!avatar) {
            NSString *wwwPath = [[NSBundle mainBundle] pathForResource:@"www" ofType:nil];
            avatar = [UIImage imageWithContentsOfFile:[wwwPath stringByAppendingPathComponent:@"assets/app-icon.jpg"]];
            if (!avatar) avatar = [UIImage imageWithContentsOfFile:[[NSBundle mainBundle] pathForResource:@"AppIcon60x60@2x" ofType:@"png"]];
        }
        CGContextSaveGState(ctx);
        [[UIBezierPath bezierPathWithOvalInRect:avRect] addClip];
        if (avatar) {
            CGContextSaveGState(ctx);
            CGContextTranslateCTM(ctx, 0, H); CGContextScaleCTM(ctx, 1, -1);
            [avatar drawInRect:CGRectMake(avRect.origin.x, H-avRect.origin.y-avD, avD, avD)];
            CGContextRestoreGState(ctx);
        } else {
            [[UIColor colorWithRed:0.45 green:0.2 blue:0.9 alpha:1] setFill];
            [[UIBezierPath bezierPathWithOvalInRect:avRect] fill];
        }
        CGContextRestoreGState(ctx);
        [[UIColor colorWithRed:0.55 green:0.25 blue:1.0 alpha:1] setStroke];
        UIBezierPath *avRing = [UIBezierPath bezierPathWithOvalInRect:avRect]; avRing.lineWidth = 4; [avRing stroke];
        [[UIColor colorWithRed:1 green:0.2 blue:0.25 alpha:1] setFill];
        [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(18,14,18,18)] fill];

        if (entries.count == 1) {
            // FPS only pill: avatar + big value + label + mini bars
            NSArray *entry = entries.firstObject;
            CGFloat x = 22 + avD + 22;
            NSDictionary *numAttrs = @{NSFontAttributeName: [UIFont boldSystemFontOfSize:62],
                                       NSForegroundColorAttributeName: entry[2]};
            CGSize numSize = [(NSString *)entry[0] sizeWithAttributes:numAttrs];
            [(NSString *)entry[0] drawAtPoint:CGPointMake(x, (H-numSize.height)/2) withAttributes:numAttrs];
            x += numSize.width + 14;
            NSDictionary *labelAttrs = @{NSFontAttributeName: [UIFont boldSystemFontOfSize:30],
                                         NSForegroundColorAttributeName: white};
            CGSize labelSize = [(NSString *)entry[1] sizeWithAttributes:labelAttrs];
            [(NSString *)entry[1] drawAtPoint:CGPointMake(x, (H-labelSize.height)/2 + 8) withAttributes:labelAttrs];
            x += labelSize.width + 10;
            if (entry.count > 3) {
                NSString *d = entry[3];
                UIColor *dc = [d hasPrefix:@"+"] ? green : [d hasPrefix:@"-"] ? red : white;
                NSDictionary *dAttrs = @{NSFontAttributeName: [UIFont boldSystemFontOfSize:24],
                                         NSForegroundColorAttributeName: dc};
                CGSize dSize = [d sizeWithAttributes:dAttrs];
                if (x + dSize.width < W - 70) { [d drawAtPoint:CGPointMake(x, (H-dSize.height)/2 + 6) withAttributes:dAttrs]; x += dSize.width + 12; }
            }
            // mini purple bars
            [[UIColor colorWithRed:0.6 green:0.3 blue:1.0 alpha:1] setFill];
            CGFloat barW = 8, gap = 5, baseY = H/2 + 30;
            CGFloat heights[4] = {18, 28, 38, 48};
            for (int i = 0; i < 4 && x + barW < W - 18; i++) {
                UIBezierPath *bar = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(x, baseY-heights[i], barW, heights[i]) cornerRadius:5];
                [bar fill]; x += barW + gap;
            }
        } else {
            // Compact 2x2 grid right of avatar
            CGFloat gridX = 22 + avD + 24;
            CGFloat colW = (W - gridX - 20) / 2;
            CGFloat rowH = (H - 28) / 2;
            for (NSUInteger i = 0; i < entries.count; i++) {
                NSArray *entry = entries[i];
                CGFloat cx = gridX + (i % 2) * colW;
                CGFloat cy = 14 + (i / 2) * rowH;
                NSDictionary *labelAttrs = @{NSFontAttributeName: [UIFont boldSystemFontOfSize:18],
                                             NSForegroundColorAttributeName: [UIColor colorWithRed:0.75 green:0.72 blue:0.85 alpha:1]};
                [(NSString *)entry[1] drawAtPoint:CGPointMake(cx, cy + 20) withAttributes:labelAttrs];
                CGSize labelSize = [(NSString *)entry[1] sizeWithAttributes:labelAttrs];
                NSDictionary *valAttrs = @{NSFontAttributeName: [UIFont boldSystemFontOfSize:28],
                                           NSForegroundColorAttributeName: entry[2]};
                NSString *valText = entry.count > 3 ? [NSString stringWithFormat:@"%@ %@", entry[0], entry[3]] : entry[0];
                [valText drawAtPoint:CGPointMake(cx + labelSize.width + 10, cy + 8) withAttributes:valAttrs];
            }
        }
        UIGraphicsPopContext();
        CGContextRelease(ctx);
    }
    CGColorSpaceRelease(space);
    CVPixelBufferUnlockBaseAddress(pixelBuffer, 0);

    return pixelBuffer;
}

#pragma mark - AVPictureInPictureControllerDelegate

- (void)pictureInPictureControllerDidStartPictureInPicture:(AVPictureInPictureController *)controller {
    [self enqueueOverlayFrame:self.latestFPSMetrics ?: [self fpsMetrics]];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [self openGameAfterPiP]; });
}

- (void)pictureInPictureControllerDidStopPictureInPicture:(AVPictureInPictureController *)controller {
    self.pipView.hidden = YES;
}

- (void)pictureInPictureController:(AVPictureInPictureController *)controller
    failedToStartPictureInPictureWithError:(NSError *)error {
    [self openGameAfterPiP];
}

- (void)pictureInPictureController:(AVPictureInPictureController *)c setPlaying:(BOOL)playing {
    if (self.pipLayer.controlTimebase) CMTimebaseSetRate(self.pipLayer.controlTimebase, playing ? 1.0 : 0.0);
}
- (CMTimeRange)pictureInPictureControllerTimeRangeForPlayback:(AVPictureInPictureController *)c {
    return CMTimeRangeMake(kCMTimeNegativeInfinity, kCMTimePositiveInfinity); // live, no seek bar
}
- (BOOL)pictureInPictureControllerIsPlaybackPaused:(AVPictureInPictureController *)c { return NO; }
- (void)pictureInPictureController:(AVPictureInPictureController *)c didTransitionToRenderSize:(CGSize)s {}
- (void)pictureInPictureController:(AVPictureInPictureController *)c skipByInterval:(CMTime)i completion:(void (^)(void))done { if (done) done(); }

- (BOOL)prefersStatusBarHidden { return YES; }

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

@end
