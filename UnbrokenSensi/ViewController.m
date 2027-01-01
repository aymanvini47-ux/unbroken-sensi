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
@property (nonatomic, strong) AVPictureInPictureVideoCallViewController *pipCallVC;
@property (nonatomic, strong) UIView *pipContentView;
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
            float maxFps = MIN(144.0f, (float)[UIScreen mainScreen].maximumFramesPerSecond); // FPS display cap: max 144 everywhere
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
        self.currentFPS = MIN(144.0, self.fpsFrameCount / elapsed); // cap displayed FPS at 144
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
    double fps = MIN(144.0, self.currentFPS > 0 ? self.currentFPS : [UIScreen mainScreen].maximumFramesPerSecond); // cap displayed FPS at 144
    NSInteger cappedRefreshRate = MIN(144, [UIScreen mainScreen].maximumFramesPerSecond); // cap max/refresh display at 144
    return @{
        @"fps": @(round(fps)),
        @"maxFps": @(cappedRefreshRate),
        @"refreshRate": @(cappedRefreshRate),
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
    [self applyPiPRotationLock];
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
    self.pipShouldOpenGame = YES; // ACTIVE opens installed Free Fire after PiP starts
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
                // One-tap guarantee: if PiP start lags, still open Free Fire
                // quickly; canStartPictureInPictureAutomaticallyFromInline
                // brings the rectangle up as the app backgrounds.
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.9 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [self openGameAfterPiP]; });
                return;
            } @catch (NSException *e) {}
        }
    }
}


- (void)applyPiPRotationLock {
    // PiP window must not flip to a tall portrait pill when Free Fire
    // rotates to landscape: if iOS gives portrait bounds, counter-rotate
    // the content layer 90 degrees so the pill stays landscape/small.
    if (!self.pipLayer || !self.pipContentView) return;
    if (!(self.pipController && self.pipController.isPictureInPictureActive)) {
        self.pipLayer.transform = CATransform3DIdentity;
        return;
    }
    CGRect b = self.pipContentView.bounds;
    if (b.size.height > b.size.width && b.size.width > 0) {
        self.pipLayer.transform = CATransform3DMakeRotation(M_PI_2, 0, 0, 1);
        self.pipLayer.bounds = CGRectMake(0, 0, b.size.height, b.size.width);
        self.pipLayer.position = CGPointMake(CGRectGetMidX(b), CGRectGetMidY(b));
    } else {
        self.pipLayer.transform = CATransform3DIdentity;
        self.pipLayer.frame = b;
    }
    if (self.pipCallVC) self.pipCallVC.preferredContentSize = CGSizeMake(400, 100);
}

- (void)applyPiPWindowSize {
    // Keep one compact, consistent rectangle across PiP transitions:
    // documented video-call PiP size hint + best-effort private KVC size keys.
    // Every private key is guarded (respondsToSelector + @try) so an
    // unknown/renamed key on any iOS version can never crash.
    CGSize small = CGSizeMake(400, 100); // wide flat 4:1 preferred 400x100 (GlobalRefresh-PiP trick): iOS caps window width, so 4:1 aspect forces a short flat window in Free Fire
    CGSize inlineSize = CGSizeMake(70, 35); // inline == outside: same size, no grow on exit
    if (self.pipView && !(self.pipController && self.pipController.isPictureInPictureActive)) {
        self.pipView.frame = CGRectMake(8, 44, inlineSize.width, inlineSize.height);
        self.pipLayer.frame = self.pipView.bounds;
    }
    if (self.pipCallVC) {
        self.pipCallVC.preferredContentSize = small;
        [self.pipCallVC.view layoutIfNeeded]; self.pipContentView.frame = self.pipCallVC.view.bounds; if (self.pipController && self.pipController.isPictureInPictureActive) self.pipLayer.frame = self.pipContentView.bounds; else if (self.pipView) self.pipLayer.frame = self.pipView.bounds;
        self.pipContentView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    }
    if (!self.pipController) return;
    NSValue *sizeValue = [NSValue valueWithCGSize:small];
    NSArray<NSString *> *sizeKeys = @[@"preferredContentSize", @"contentSize",
        @"windowSize", @"pictureInPictureWindowSize", @"preferredSize",
        @"minimumSize", @"maximumSize", @"minSize", @"maxSize"];
    for (NSString *key in sizeKeys) {
        NSString *setter = [NSString stringWithFormat:@"set%@%@:",
            [[key substringToIndex:1] uppercaseString], [key substringFromIndex:1]];
        if ([self.pipController respondsToSelector:NSSelectorFromString(setter)]) {
            @try { [self.pipController setValue:sizeValue forKey:key]; } @catch (NSException *e) {}
        }
    }
    // Private PiP view controller, if exposed, gets the same size hint.
    for (NSString *key in @[@"viewController", @"pictureInPictureViewController", @"contentViewController"]) {
        @try {
            id vc = [self.pipController valueForKey:key];
            if ([vc respondsToSelector:@selector(setPreferredContentSize:)]) {
                [vc setPreferredContentSize:small];
            }
        } @catch (NSException *e) {}
    }

    // Fixed position: best-effort private KVC to disable drag/resize of the
    // PiP window. Every key guarded (respondsToSelector + @try) so unknown
    // keys on any iOS version can never crash. iOS may still allow moving it;
    // there is no public API to lock PiP position without jailbreak.
    NSArray<NSString *> *dragKeys = @[@"draggable", @"isDraggable", @"allowsDragging",
        @"canMove", @"movable", @"isMovable", @"allowsMovement", @"resizable",
        @"allowsResizing", @"canResize", @"allowsPinchToResize", @"pinchToResizeEnabled"];
    NSMutableArray *dragTargets = [NSMutableArray arrayWithObject:self.pipController];
    for (NSString *key in @[@"viewController", @"pictureInPictureViewController", @"contentViewController", @"hostedWindow", @"window"]) {
        @try { id t = [self.pipController valueForKey:key]; if (t) [dragTargets addObject:t]; } @catch (NSException *e) {}
    }
    for (id target in dragTargets) {
        for (NSString *key in dragKeys) {
            NSString *setter = [NSString stringWithFormat:@"set%@%@:",
                [[key substringToIndex:1] uppercaseString], [key substringFromIndex:1]];
            if ([target respondsToSelector:NSSelectorFromString(setter)]) {
                @try { [target setValue:@NO forKey:key]; } @catch (NSException *e) {}
            }
        }
    }
    [self applyPiPRotationLock];
}

- (void)applyPiPControlsStyle {
    if (!self.pipController) return;
    [self applyPiPWindowSize];
    if (@available(iOS 14.0, *)) self.pipController.requiresLinearPlayback = YES;
    // Private KVC: controlsStyle 1 hides playback/seek/progress,
    // 2 hides all system controls incl. close/restore (iOS 16+).
    // Best-effort for sideloaded app; wrapped so unknown keys never crash.
    @try {
        [self.pipController setValue:@2 forKey:@"controlsStyle"];
        id v = nil;
        @try { v = [self.pipController valueForKey:@"controlsStyle"]; } @catch (NSException *e) {}
        if (!v || [v intValue] != 2) {
            [self.pipController setValue:@1 forKey:@"controlsStyle"];
        }
    } @catch (NSException *e) {
        @try { [self.pipController setValue:@1 forKey:@"controlsStyle"]; } @catch (NSException *e2) {}
    }
}

- (void)tryStartPiP {
    if (!self.pipController) return;
    if (self.pipController.isPictureInPictureActive) {
        // One tap must open the game even if PiP was already running
        // (didStart will not fire again) — no double tap needed.
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [self openGameAfterPiP]; });
        return;
    }
    [self enqueueOverlayFrame:self.latestFPSMetrics ?: [self fpsMetrics]];
    [self applyPiPControlsStyle];
    if (self.pipController.isPictureInPicturePossible) {
        [self.pipController startPictureInPicture];
        return;
    }
    if (++self.pipStartAttempts < 40) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.05 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [self tryStartPiP]; });
    }
}

- (void)openGameAfterPiP {
    if (!self.pipShouldOpenGame || self.pipOpenedGame) return;
    self.pipOpenedGame = YES;
    [self openFreeFireVariant:self.pendingGameVariant ?: @""];
}

- (void)setupPiPOverlay API_AVAILABLE(ios(15.0)) {
    if (self.pipController && self.pipLayer) { self.pipController.canStartPictureInPictureAutomaticallyFromInline = YES; [self applyPiPControlsStyle]; self.pipView.frame = CGRectMake(8, 44, 70, 35); self.pipLayer.frame = self.pipView.bounds; [self applyPiPWindowSize]; self.pipView.hidden = NO; [self.pipLayer flush]; if (self.pipLayer.controlTimebase) CMTimebaseSetRate(self.pipLayer.controlTimebase, 1.0); return; }
    // Layer must be in a visible view hierarchy on screen.
    self.pipView = [[UIView alloc] initWithFrame:CGRectMake(8, 44, 70, 35)];
    self.pipView.backgroundColor = [UIColor colorWithRed:0.05 green:0.04 blue:0.11 alpha:1]; self.pipView.opaque = YES; self.pipView.userInteractionEnabled = NO; // fixed position, cannot move // opaque black corners matching pill
    self.pipLayer = [[AVSampleBufferDisplayLayer alloc] init];
    self.pipLayer.frame = self.pipView.bounds;
    self.pipLayer.backgroundColor = [UIColor colorWithRed:0.05 green:0.04 blue:0.11 alpha:1].CGColor;
    self.pipLayer.cornerRadius = 17.5;
    self.pipLayer.masksToBounds = YES;
    self.pipLayer.videoGravity = AVLayerVideoGravityResizeAspectFill;
    self.pipLayer.opaque = YES; // opaque background like reference
    self.pipLayer.backgroundColor = [UIColor colorWithRed:0.05 green:0.04 blue:0.11 alpha:1].CGColor;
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
    // Video-call PiP content source (iOS 15+): the documented size hint
    // requests a compact 70x35 rectangle instead of the tall playback window,
    // and video-call PiP has no AO VIVO / playback controls.
    self.pipCallVC = [[AVPictureInPictureVideoCallViewController alloc] init];
    self.pipCallVC.preferredContentSize = CGSizeMake(400, 100); // landscape, never portrait
    self.pipCallVC.view.backgroundColor = [UIColor colorWithRed:0.05 green:0.04 blue:0.11 alpha:1]; self.pipCallVC.view.opaque = YES;
    self.pipContentView = [[UIView alloc] initWithFrame:self.pipCallVC.view.bounds];
    self.pipContentView.backgroundColor = [UIColor colorWithRed:0.05 green:0.04 blue:0.11 alpha:1]; self.pipContentView.opaque = YES;
    self.pipContentView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.pipCallVC.view addSubview:self.pipContentView];
    self.pipContentView.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [self.pipContentView.leadingAnchor constraintEqualToAnchor:self.pipCallVC.view.leadingAnchor],
        [self.pipContentView.trailingAnchor constraintEqualToAnchor:self.pipCallVC.view.trailingAnchor],
        [self.pipContentView.topAnchor constraintEqualToAnchor:self.pipCallVC.view.topAnchor],
        [self.pipContentView.bottomAnchor constraintEqualToAnchor:self.pipCallVC.view.bottomAnchor]
    ]];
    AVPictureInPictureControllerContentSource *source =
        [[AVPictureInPictureControllerContentSource alloc] initWithActiveVideoCallSourceView:self.pipView contentViewController:self.pipCallVC];
    self.pipController = [[AVPictureInPictureController alloc] initWithContentSource:source];
    self.pipController.delegate = self;
    self.pipController.canStartPictureInPictureAutomaticallyFromInline = YES;
    [self applyPiPControlsStyle];
}

- (CVPixelBufferRef)renderOverlayPixelBufferWithMetrics:(NSDictionary *)metrics {
    if (!metrics) metrics = self.latestFPSMetrics ?: [self fpsMetrics];
    self.latestFPSMetrics = metrics;
    const int W = 840, H = 210; // wide flat 4:1 buffer matching preferred 400x100; logical drawing 140x35, pill fills window, no dark surround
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
        memset(base, 0, bytesPerRow * H);
        // opaque black corners matching pill (filled below after flip)
        double fps = MIN(144.0, [metrics[@"fps"] doubleValue]); // live device FPS, capped at 144 for display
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
                double cap = MIN(144.0, [metrics[@"maxFps"] doubleValue]); if (cap < 30) cap = 60; // cap max 144
                UIColor *c = fps >= cap*0.92 ? green : fps >= cap*0.6 ? yellow : red;
                [entries addObject:@[[NSString stringWithFormat:@"%d", (int)round(fps)], @"FPS", c]];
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
            double cap = MIN(144.0, [metrics[@"maxFps"] doubleValue]); if (cap < 30) cap = 60; // cap max 144
            UIColor *c = fps >= cap*0.92 ? green : fps >= cap*0.6 ? yellow : red;
            [entries addObject:@[[NSString stringWithFormat:@"%d", (int)round(fps)], @"FPS", c]];
        }
        self.previousOverlayFPS = fps;


        UIGraphicsPushContext(ctx);
        // Flip: bitmap context origin is bottom-left.
        CGContextTranslateCTM(ctx, 0, H);
        CGContextScaleCTM(ctx, 6, -6); // draw logical 140x35 into 840x210 wide-flat buffer, sharp
        CGContextSetInterpolationQuality(ctx, kCGInterpolationHigh);
        CGContextSetShouldAntialias(ctx, YES);
        CGContextSetAllowsAntialiasing(ctx, YES);
        // Pill fills the whole PiP window edge-to-edge: NO big dark
        // background surround around it (that surround made it look huge).
        [[UIColor colorWithRed:0.05 green:0.04 blue:0.11 alpha:1] setFill];
        UIRectFill(CGRectMake(0, 0, 140, 35));
        CGRect pillRect = CGRectMake(0.75, 0.75, 138.5, 33.5); // wide flat pill fills window, inset only for stroke, no big surround
        CGFloat radius = pillRect.size.height / 2.0; // full pill
        UIBezierPath *pill = [UIBezierPath bezierPathWithRoundedRect:pillRect cornerRadius:radius];
        [[UIColor colorWithRed:0.05 green:0.04 blue:0.11 alpha:1] setFill]; [pill fill]; UIRectFill(pillRect); // opaque background like reference, no transparency
        static UIImage *yutaImg = nil;
        static dispatch_once_t yutaOnce;
        dispatch_once(&yutaOnce, ^{
            NSArray *parts = @[
            @"/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAAwICQsJCAwLCgsODQwOEh4UEhEREiUbHBYeLCcuLisnKyoxN0Y7MTRCNCorPVM+QkhK"
            @"Tk9OLztWXFVMW0ZNTkv/2wBDAQ0ODhIQEiQUFCRLMisyS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tL"
            @"S0tLS0tLS0v/wAARCAEEAQQDASIAAhEBAxEB/8QAHwAAAQUBAQEBAQEAAAAAAAAAAAECAwQFBgcICQoL/8QAtRAAAgEDAwIEAwUF"
            @"BAQAAAF9AQIDAAQRBRIhMUEGE1FhByJxFDKBkaEII0KxwRVS0fAkM2JyggkKFhcYGRolJicoKSo0NTY3ODk6Q0RFRkdISUpTVFVW"
            @"V1hZWmNkZWZnaGlqc3R1dnd4eXqDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8jJytLT1NXW19jZ2uHi"
            @"4+Tl5ufo6erx8vP09fb3+Pn6/8QAHwEAAwEBAQEBAQEBAQAAAAAAAAECAwQFBgcICQoL/8QAtREAAgECBAQDBAcFBAQAAQJ3AAEC"
            @"AxEEBSExBhJBUQdhcRMiMoEIFEKRobHBCSMzUvAVYnLRChYkNOEl8RcYGRomJygpKjU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVm"
            @"Z2hpanN0dXZ3eHl6goOEhYaHiImKkpOUlZaXmJmaoqOkpaanqKmqsrO0tba3uLm6wsPExcbHyMnK0tPU1dbX2Nna4uPk5ebn6Onq"
            @"8vP09fb3+Pn6/9oADAMBAAIRAxEAPwD1WkIB60tFAGJ4puU0zRbq7yA6rtT3Y8CvIYSQOerdT612vxR1EPLa6ah+7++k57nhR/Ou"
            @"IztxzxXfQjaF+5aWg+RgB71ABzSs240qg4zXQOw4YFITxjAxnNMYkUZLA9AQPXFJjK1zluBxmqqlYySSM1azuy35VRlXJ6AckZ7m"
            @"smhEsQmuriOGEZkkYKoHGSafdgRytCrB/LO0t/eI6mo7cENlflI5B71feG61a4eSOAySBRu8tPwycdzRbqIz1iZgWCnaMZOOBS8n"
            @"gmtO/X7Jbrp6Y3K2+cju/p+HT6k1nquT2ppCECZFKI6njTjFPZRV2AgUbDn+lBYE9Pxp7Lk4pAEQMWAZscA1LQhgGT/jTmlkMKwl"
            @"yYgxYJ2DHAJ/QUwNuHTGKXg9azYBFFJK4WFS7k8KBkk1VvgRO25gWJ+Yjpmr00scaQ/ZDNHJ5RWclurEnOMdiMVnz4IUjpSGMjU9"
            @"CCA65Ge9RFakRirqyjBFBwSTilYCPGafCxUkHOKMUY4osB083hO5g8L/ANtyOuN6/ulIJVDxuPockcVz2dr8HBB4NT6dqVxYJPHG"
            @"xMM8bJLET8rgjuPUdRVQbjgnmhXW4InHrVuODdpk0/8AcmRPzVv8KqR1qWgZ9H1CPsHhk/Ur/wCzVZaG6Xp+oXTCSxtppMMBuRTg"
            @"Hrya9iQsUUyAByo3D0PevJNN1DUraMadp8zxtNOOYzyx6Dn0r1iFWjijR5DI6KFZz1Y45NZVrhIfjPaijIorAg6GkYhVLE4AGSaW"
            @"sbxhdtY+G76VDhzHsU+7HH9aiKu0iUeTa1qB1TWrq7Jyskh2eyjgfoKpSHHFNjHJI7U1uTk166VtDaw5BuNWMM2AMnHTFV0O05qR"
            @"XZYwc80MdiWe3khjR3XCyDKn1FUZ24bbgZq5IxaPJPA7Gqbkb1wc8c4qGIQDavAOagW3muphHbRtI5zhQOT3rX0bS7zVb4Q2cKSd"
            @"mZxlUB7/AFrc1TwVc6Cbe5WQ3AJ6r8u1+2fbrUc0b8vUWhyFvEwY7+GzjBFbGkai+lSTugz5sZUDHQ/wmuvm8PS6rZR3U9qVvQVF"
            @"yiEAyoekg/2sdfpVSXwdcxa3b2vll7R3GJR029Tn04pKpBqzJujmP7Fumnt4uGluIvPYH+BOfmY9uOaqS2jLKyc4UnqMfpXsJ8OL"
            @"NLO8rhfPmDSbR96JcbI89hgAmpYvCmkp5xe285p23O0rEkn29KyWIXUVzxdFKnp0qRkHXrXsTeEdCKn/AIlsR/Fv8a5rV/CdpDOU"
            @"tUme4cZS3gU7EHqzHNXGvGWgXPO5EOCelVSOK6XVPDtxZIXndC+ceUjBmH1AziqEGg6ldjNtp9zIvqsZxWl1a9wMlH8pt2wMCCMM"
            @"OKduHUdK3k8F67Om+S0aCJRy0zBQo+nX9KS+8I6lY2T3awvLBGMyt5ZQKPUbsMfyrNyj3Ax7a2F3cxwCQI0nALDjPpVOSdRAscak"
            @"FgDMGwQzAnGO44NWLS4FveQu/SORWz7A1a0/TIb3xFLYTSPGheTaVHXGSKT0AxDyxwMZPQdqXr0rRuLf7N51lOgW5gkI3d2XoR/I"
            @"j6mqJQL1PXpj+tNagMXg8U4AbSCOc8HNKq/Wn7COCOfenYCPBOAScDp7VIqkgCnrCxXfg7QcE9hT1GO1OxSQJHjr1rX0pN1lqYHG"
            @"bcH8pFrNUZ6A9Kv2Vz9nSUYADqFI9s5/oKqxokbfgbTWl1V7qRdyWyfKf9s8D9M16AAa57wQWk0iSZ+DLMcY9AAP8a6GuWq7yZnL"
            @"cM4opKKzJOirifijfiLS4LFT81xJub/dX/65FdtXkXjm9/tHxFOEbMduBEvtjr+uavDx5p+g4K7OeiT5MDqTUqwZIA5zxW0mjR23"
            @"hwajcEiS4lEcKnsvdv0rNDBW4PQ8GvRi09jUrvBtdl/unFOlhEcQJ6VM+0nNQ3sn7juapoCjNc5UKBTI0Z/mxUGAzAA+taWmQyXL"
            @"xwxjLuwUVlvuI9R+G0EEfh1WjiZZDI3mSMPvn29h0/A11bKGGGAI9CKoaDbpaaVBBGMJGMCtCvLm7ybMXuJtGc4GfWiloqRBRRRQ"
            @"AUlLRQAgAGcADNLRRQAVDdRLNbSxuu5HQqwPcEVNSEZBFAHztrmntpmq3Fm2T5bYUn+Jex/KnaJPImt2l0TkidQTnk54rrPiXphL"
            @"R36L/qz5cv0/hP55H4iuJtMreWrk/wDLRSP++q7k+aJR0/j6y2XcF8B80oKOfVh0/T+VcvHGHPzHANej+L7P7VotxtGWhYSL+B5/"
            @"QmvO4wcjjmnSd0LcXyNq53Z5pUjLYNTpGpB3GnhQBgVu49SoroQFSvy5ODSIuegOM9auPAwKng5GRg0LaseAMDqOamxqkNhi3ZO0"
            @"evfipJoMLkA59qtxQhR0qRo8oQw4q7GiR2ngyPZ4dtvcuf8Ax41uYrO8MR+XoVov+yf5mtPFefL4mc73GkUU/FFIRpandrYadc3T"
            @"9IY2f8hXl/hHw7Prt59rnJFoHJlfu7ddo/Ouz8fTsdKg0+NS0moXCQhV6kZyf5CtnRdNi0jTILKHlYlwWPVj3P504T9nDTdgnZGP"
            @"4z0I6lo6i3kEP2JWkVAOGAHT9K8ge6I6H8c19BSoJInQjIZSD+NfPthYNqGtRWBJTdIUYgcqBnP6A1rQqNRaY4PQ0PDlq+sarDah"
            @"wEZsuc87RycepxmrHimyi068+wwuWKrlnLAhs8gj04xx61b8LR20ejWl3beZ9sfUfs0jHjaHjYLj/vrP1rA8S6gLzxBfzRH92Ziq"
            @"f7q8D+VaxqNz8ir6k2m2AmtdSkMTkQxDa5HCtvXqfpmtbwJErarMSP8AUws4PvkD+tS3dgdK8Gw3MlzufVCriPurcnOe428EeuKT"
            @"wFk6hdIOrwgf+PChyvBtBfQ9ZsF2WcQP93NWKbGuxFUfwgCnV5zMQqBruFbtLUyATuhdU7kCnXM8drbyTzMFjjUsxPYCvKrnxBcS"
            @"6z/ai5Vw+Yweyj+H8v51rSpOpcaVz1qiq2nXsWo2UN1AcpKuR7eo/CrNZbCCiiigAooooAKKKKAOM8XweZY6jHjO6Fz+QzXkiJ+9"
            @"08dM4/8ARhr2vXkDSyIRkOhGPqK8gtYd2paVCACTs/8AQya6qXwlI9MnjE8ckT9JAVP415hLCYWIYc7ip+o616k33s1yGr2S/bNU"
            @"gA3bVW6QAc/7X8z+VVSeo4nPIhYZ4FWI8qsisgJdQORjbyD/AEpkEiAgFTtq/FGkm5ixORx9a7EjdIht4SSMnOO1XEgBIOKskwpp"
            @"kA8oife2XHA29hWxo+jb/Knu/uvykI6t9fak2oq7HdJGQLR1AYqQGGRkdRTDGd6jHUgV02s7Z5IjCvyIDHuHQn0H0rHSE/aoxjrI"
            @"v86lSvG491c7SzgFtbiEdEZgPpk4qcCpJIyGb60zpXBucwhBopd1FAGjLaQTXEM8savLBny2P8OeuKnoorEgK8SjA0vxrqrOufJ+"
            @"1EfijY/mK9tryHxBp7TfEyWzjXP2tkz7KyjcfyBrak9yolfyX0HTdSsixWRY7W9hJ9SMHH4t+lc9ommnUtShhbcImdRIw7AnFdt8"
            @"XZLYXVjHFtFykZ8zBx8hPyjH1BqHwvp4tfD1neDDPeX6ZI/hVSQB+eTWyl7t+5fS5hahFeHSLNJX32ttJLDH/sODkg/oRWp8O5I4"
            @"deY3EiRp5XJdsDqDVzVIEjtvEtmudsU8N4n/AAIYP86Z4HKadrCXl0pS0e0O+Z1+RGz3Pbp+tW5Xgx9D0g63panB1G0B95l/xo/t"
            @"vS8gf2jaZPQecv8AjXNal4y8NIAvnzXGOogQ8/icfzrmdQ8TaPMxa28PCRu0lw5P6c/zrnjSb6MhROj8f6jcXNrHZ6fHJNA3zzSx"
            @"KWUjsuRx7/lXn0m9Mb0ZPqCK17bxZewqiRLIsa9EjkZVA9AB2rUi8X3joUkUhW4/ex7x+ua6YKVNWSB6Enw614QXjaXO/wC7n+aH"
            @"PZ+4/H+lek157b3kEzRSzabFIyEENAFU59emc/jWtaeI3icq0rzqc4SVArj23Dj9K56sHKV0iDrKKyG8SabHAs0s4WMkAkfNtPvj"
            @"OPxq1aatp95j7NewSk9lkGfyrFxkugF2iiipAKKy9d8QadoNuJdQnCbvuRqMu/0FcvdeLNR1KHdptqiRuMqjFmc/UgbV+m6qUGx2"
            @"Zs6xLG158jbuxx2NebaRBu8WwxqgYQRhiT/Dhc/zNdBfWutzhBDNZIGUFgyHIb9a5+w8P6jczT3DSgHeY96ylC+DgkHB44roilFN"
            @"XKSO7CNxwax79BD4i0+UjKXCNBIPX/OazI9Buozy903+7fkf+yUahp+oQLFOhuAyuu1pLhZMHoO3vVQir7lJGFfWjWV9NbnpG5Az"
            @"3Hb9KdDJImMGtHWbO++2Ca+QFnGA4AUNge1QQQAkZ5+ldkNVc2ijZhbPhcAjlrk/oBXSIpkjtrWI7N0KmWTuE6YHuawJY/L0y0hG"
            @"P43x9TgfyrordEhnlkVchAsCgd26n+n5VjU0X3iloRSSiTTUZEGYJdgU985FUntmttSSGQBjHKoJA4PIq9JaLe6sLRH2oI/NKqOh"
            @"6D+QqhreqRpqUZDL5kpjOOy9Ac/iDUp9EEWd3JEHB9aqy2zL0q/SHGOelcCbRzXMC5uobaTZLIEYjOCaK4TxHfx6jq88wkIQHYgA"
            @"/hFFejHDJpNs1UT1uiiivNMQrjtTtobHx5Hq8vyQx6bJJK/upA/k1djXEeN0n1/UoPD2nFVlKeZdzHpFFkEKfqQDj2FVDcaPLtZ1"
            @"GfXNYuNQmBBlfIH91R0X8BXeeB9Rtri6u9KgIEVwi3UCdo5ABvQfjUvjfw/aaD4RtI7KIEQXA3u3JcspBY/jiuTsdTFpBpWqBWju"
            @"LCUQgonyypkkhj2YBse4ro0nHQvdHS6hI9t4mvQmQ1xpr8epUE/+y1oeGVu9e0m+a/xJDqEPlfKcHzEGPwJGD+FRePZYotT0XULd"
            @"A6zxyLleN4IGP/QjS+AoZJ9FnsvPaMTBpIWHVHU4JH0Ow0N3hcL6GJpfhnQtTkVPtmo2khGCs8Hy5/38Yro7bwPDE7Rwa5KXUZ2f"
            @"KSB9M1zNvbXzXV5e3NqkgScrcQk8b/4hjsD1Hbn0rQ1tGmtrXWNLaQXFvH5cybSC0Y6HB9M4IqnzN6Mbv3NeXwpcK2PNaQj+J4uD"
            @"+IJ/lUf/AAimodlgx2If/wCtXNXfiBpESaxvb+1uOA0QlLRn3GTx9Oa6C08btZ2axFp764xjdOgTn8KfJVtoJxYlx4e1C1RnaAOo"
            @"6+W24j8OtV4Zo5UEFyoA6LKOqfX1FacXj4R7WvdN2ueC0cg/r/jV66srDX7T7bpbqkv8QIwCfRh2PvUtzj8aJaa3OVvrRoGltZ1A"
            @"Y8EjuPY1B4a8Ky6vqLByyWMLfvJB1b/ZHv8AyrVstHutUvzauJIvJI81yPuD0HrntXf2dpDY2yW9ugSNBgD+tOdVxVluK9iSGJII"
            @"UiiULGihVA7AUSNsQnjPbNPrJ1S958qM9OprkSuxHKtpENrNNqes3C3t8SS0jf6uJewVTRbtc3Tee7NBEf8AVREckerf4VPqESvK"
            @"k1w4MMXKxngM/qfpWfdz6heon9jnPXzJQg2n2Vm6/lXSlc03NDyLljjz2HsEWq5i+yKqf2giBeAsmz/61InhK7u7bzb7X7sKeqLE"
            @"w59Md6Yfh2s8qLDJNDDjLyzkFm+ijp+JoTh1YaCHUirlVvdNc+hJB/Qmq9zqySwPFLPasSRtWIOTkEHuMV0kHgPRbaEBvOO0ZZzJ"
            @"jPvWTe6do1pJ+6jPlf8ATQ7mlx6ei+/erg4Selyo8r2KOrahFqFt+7ik2xSYLMMDPpWXbgBeMc859q3W063uNOmmhiEPBKgE4zn0"
            @"PSsVwWi2p1Bxgd666VrWRrEuXt0qhNi7jGsaIB3PU/zrprMlIt0p+WAEs3q55Y/h0/OuUs7X7Rc29sWKszZJA6e9dDrs0dhockSc"
            @"bwIox3Pr+mazqrVRRMuxkaXqE9zr8dzllUShpSp+7GSBz7cioPGli9j4jU8+VMQ8ftzyPzrZ8Caal3Zak0nSUCAH04yT+o/KtHxt"
            @"pkt74cWcqDeWYEhI9P4v8fwrKVRKrb5EOXvHVVleJr77DpMpVgskv7tMnHJ/+tV+ynS5s4Z42DpIgYMO+RXnvjzWPO1xLFMNDapl"
            @"/wDfPP6DFc1GHNOzIgrsgSxUqC4yfoKKzW1JiflbH1or0rs6Lo9iooqObzcAxbSR1VuAfx7V45yFHX9Xh0TTZLuYbmHyxRjrI56K"
            @"PrVPwlpEun2kt3fHdqV+3nXLehPRB7AcVLForXGppqOqSieaH/j3hUfuoPcZ6t7n8hWzVXsrIZznxChE3hDUOMlFVx+DA143bvML"
            @"G7hBzA5VmGejZ4OPXqPxr3TxPEJ/Dupxnvayf+gk14Erccnn0rak9Bo3r7Ubk6Ppmn3a4ls3DRHPJjcArXWfDK4Q3Vxau/zxGRkU"
            @"9RkgN/JfyrzW5uHkdJGJMigAE+gGB/IVreD9Xex8TWc7vkSzASH/AHjg/wA60krxaK6Hq+q2a2OpyXoAFrfIIrnI4WQfcc/X7p+o"
            @"rlLdy832y0uFV3GwhmISUdhn+Fh6H8Miu/12VYNFvpXVXEcDttYcHA4zXjCas0NxM9qAkU+C6EZAPcD2zU0VzJhHU0tYW1lTzBbN"
            @"FdByJABg59wOPxGPpS2Zsii+bbMz/wB5plxn6ZrKnvTMVYuTj1OD+dN+0SAcsdvtniuxR0saWOmEOnzMEdUUtwo8wEj/AL5X+tNi"
            @"kk0yUSWDSK69jwp+o5zWNZTtFIssZyRg561rvq8TK3mW2WPTaRVcnzLUV1PRtCi8uxRwUKTASjauCNwyRWlWZ4bmWfQ7N0BC7MYP"
            @"bBx/StOvJl8TOV7hXKTE+a2fU11dclMf3z/7xqoAiG5gS4X541l28hHPyk+9CadqFxdboJikQG4Kk+B9MY/H8qkXripJB85CnGOh"
            @"xmtU2i0yx5Ot8AzNHgYJB3Z/Q09JNStwd90JXHUPgD/0GnWYNw6RXEcco5wTkEVoHSLInJt198knNQ5JP3guluc9dapfXCtHtjkO"
            @"RjYOB749vf8AKqEWnSG6M87eZLIeAy7mNdh/ZNorbo4gpxjgnA/CpRDFaxllUZ9T1NaKtFK0UVzpbHH60l1L5VjbqVdxuY+w/pXN"
            @"yREqSWwR6e1d4VPmS3kqDzSNoGeg7CuGZSsrKW+XccnHFddCV1Y0gy7o5itLmK6uWx+5Zx6nsP60ais2pWM2pzECFHWKJPTPJpbW"
            @"EeINWjt4RsjRNvH8KL/n9a29f046d4KSA4DxOryEf3ief51M5pTS6sluz8y38P026AWx9+Zz9eg/pXSOodSrAFSMEHuKwvA2f+EZ"
            @"tcjBJf8A9CNb9efU+NmEtzPkNroOlSy/ct4ELkE/pXjDTSXtxNdTn95O5kb8TXY/EnWxcTx6NbvlUIe4IPfsv9fyrj3ZI0yBjArs"
            @"oQtG73ZrBaFeZyr4BAxRSLavKN/XPeiuvk8jbkZ7/RRRXinGFFFFAFbU4xLpt3G3R4XU/ipr52soZL27htrdS0szrGgHcmvoHxDf"
            @"R6bod9dSn5Y4W/EkYA/MivNvhHoBnvZNZnX91b5jgz3cjk/gP51rB8sWylschrVl9kvLyFCSltOYt3rgkf0qraxCW2uCHVHiAdc9"
            @"Tzggfnn8K67x/aaXpTXdta3UlzfXlwJpVOMRDJOM+uTXGWuzzk8w4QsA/sD1roi7q4z2TWtY+3fDKS/B+ee2VW/3iQrfrmvJYGaQ"
            @"rEis8hwFVBkn8K7/AMGaedW0XUfC97PJCbS5WQ7OrJnOBntkZz713Wi+HdM0OMLYWqI3eQ/M5/E1lGoqd0JOx5tofw+1TUcSXv8A"
            @"oMB5+cZcj/d7fjXbReAdFSy+zlJXc/8ALYyfPn+X6V1FFRKtN9Q5mebah4Cu7JXayf7XGRwPuuPw6GuYlRoWMM4kjkU4KsuMfWvc"
            @"KpajpVlqabby3SXHRiPmH0PWtoYqS0lqWqjW5kfD+bzfDka55ikdD+ef610lZuh6PFosE0FvI7RPIZFDdV4Ax79K0q5ptOTaM5O7"
            @"CuRlH76T/eP8666uYnTMzgf3jVU+o0VwM9qmjUk5bpSxxYOalxitUikT2Bxdx/WtysGy4uov96t6sqm5MtxKzb+cu2xfuirN3PtG"
            @"xTyep9Kz2GAcUQXUEZ+qXAgteTyxwOf1rkbtWR+m1ScitzWm8y8RNxKRLlx+p/oPxrK1eaKbU5EU7YoQI1yMdPvH8816NFWNYnV+"
            @"BrMR2Et4yjzLiQ4IGOBx/PNaXie0N7oN7Coy3lllA9V5H8qsaRClvplrFGwZVjHI6E96tnmvOnNubkZN63MbwchTw3Y56shb8yTU"
            @"/iLWItD0uS7lySPljHq56Cr8EMdvCkUShI0GFUdAK4/4n3ONKtrMY/0iXcxPYLz/ADIpwXtKlu4L3pHnieZNLJdztukmYsxPck0y"
            @"clnCKeBU8zJCgx0I4zVKOTdMp4PPNeolZm/U1oIykYCsAOuCKKQToB0zmiq9ojX2iPa6KKK8Q4Qooprhih2EBscEjIzQBwXj+e41"
            @"3VLTwxppy7ES3TDog7Z+nX8qvX1y2mQW3hfw0oN75YDydRbp3dv9o9akuFTRJpLLR1+1a7qBMks0nO0H+N/RR2FUlvLTw6kmn6bv"
            @"1DVZjuupl5JY/wB5ug+larVWKH3HhjRLHTxbyZubpFdmduTJIy43MfbsK8dYlEMZVcqxye5r1mKC6eQy3cynPSJB8o+p71k+J9Bg"
            @"u7J54IlSeFSw2jG8Dkg1pB23Ah0DVktNa0fVmlUfaoI7W6Xdj1QN+BRSfrXrleJnRhtuo4ok+WOSeIjHKYVh19PmHH616b4K1oa3"
            @"oMErN/pEQ8qYHqGHf8Rg1FWOl0DRv0UUViSFFFFABRRRQAVz8oHnSf7xroK5+5wJ3Hfca1plIZnBpC3ak5pQtajuLuIxjP1FXxqE"
            @"ixgMATjg96pBto9qYzjr1pNJ7i3LBmZzk1HNdRwxvLIQFQEmoDLheOtc14y1EwWkdqjfPMdzf7o/+v8AyqoR5pJDSuRm7+0XEjoe"
            @"uZSR6rkgfnisaNLiRmm8tyEO92xkAE85qCxupy7QwgySS/IAO/Pb8q7HQrN7fS2S5TbJKTvU9hjFdspKCNNixa6udG3ziMiz3Dz4"
            @"F5ERPR0/2TXZ280dxCk0Lh43G5WHQivPLGR7jTFfb51zYM0M0R/5aoOqn6rgj3FSaLqx8M38VvLKZtDvvntZz/yzz2P06EVx1Kal"
            @"tuRJXPQ686+Jci/2tYqzcJCzYPTk/wD1q9EBBAIOQehFeVfEu5H/AAkRi4O23QfTkmow38S4obnL3TSPg44PJ9qW1iKwmRk6sME/"
            @"rUrStsXleeCDVqcxpaLGpAx2rvexq9rlKRxu4Hb1oqBmyaKyuY8x9BUUUV5hI2RxGjO33VBJrj9H8aTawl1b29mpvw+IEByuw/xs"
            @"ewHf9K7GuB06zubL4m3qWMca27xCSZTwAjAcj33f1q42s7jRmQz3k+o3tnZXUkHzZvbuQbZpT6KDyq+ntV6zigsofK0+2eUHkuOA"
            @"x9Sx6/hmum8TeGYdaQTRN5F/EP3cwHX2b1Fc1p2ptPM9hfL5GownDoeA2O4rVe8rotaouwiUrmYIp9FOcU8gE4PIpVGRzww6inAZ"
            @"9z6CkIwpreKO6gic7UltpoBnsAj/AOIqTwvM2miHW1fdBfIizxr0LDhiB/eBBOO4JxSeJ0MdnFcIpLQy9uuGBU/zFT/DTyNR8M3W"
            @"nXS74xPjr0yoIx6HINW/guw6HoEciyxrJGwZGGVI6EU+uKs9Xm8Naz/ZWpZazk5huOg+v+I/Gu0BBGQciueUeUloWiiipERzO0a7"
            @"kjMmOwIz+tNguY58hG+ZfvIwwy/UVNTPLTfv2jfjG7HOKAI7q7itIy8rADsO5rmnvTdXDusTBSfvHgV0VzYQ3GS2Qx75rFuYfs8p"
            @"Q4OOmK2p2GiIOe9LvIOc000hNaDFeUmk3ZFMNIOnWkAk0ixRPLIdqRqWY+wrgNfW5uNSeS6KozRCQID9xewPv/jXaPjUNvObYNx6"
            @"SEf0B/OuJ1u5a41e9EY3s8oiX6Dj+db0tGXEn8Lx41iAkcqpI/EHn+ddw7MycdTwKoWejw2dzHcIfmSBYtoHGQOWrR46+lRUmpO6"
            @"Bu5g2l19i8Y3NqeEu0Vl/wB4L/8ArrQaxglmm0S7+W0vyZbOT/njN/Eo+vX86gvbO2vtYtGDbbmD945XrsHQH8f61Dd3Ml/rF3pr"
            @"yhFjRXtyF+ZZRgjHfvRvqgOy8LW2oWWmCz1Paz27bI5FOd6dj/T8K8w+IEwl8W3uDkJsT8lFexWYmFpCLkqZ9g8wr0LY5x+NeG+J"
            @"gV8Q6kCxY/aX5Pfmpw+s2yY73KU8hBXDY47mnySu4yx7VXuOSv8AOpDIuFLDpjIHGRXUxSZE8oU4P86Kq3Miy3DukexCcquc4Hpm"
            @"ilYg+laKKK8sYVgzWzW/jO3vP+Wd3ZtAf99WDD9Cfyreqhq3yraTY/1VynPoG+X/ANmpoaL1eZeJ7IL4lltrt/s3nt5tldAYwxxl"
            @"WPpnP0z6V6dWV4k0ODXtNe1lwsg5ikxyjev0q6U+WWo4uzON03VZvtB07Uk8m+j4y3ST6e9apPJPNcoj/aGbRNeP2a/tjstrxug9"
            @"FY/3T2Na2k31wkzabqimO9h6E/8ALRfUHvXVOCeqLaJ9bi+1aNeQ9T5RIHuOf6Vn/DZZLWbV7Nv9YIop1HuOR/MVvAB8qejAg/Ss"
            @"PQrhtN8ZyEhZBNaIvXsET/CpSbg0Lodvr2k2+v6X5bjJK74nHUHHGK5/whr0thcjQNYbbKnFtK3Rx2X6+n5V0OiajBLaJCW2SRkx"
            @"7W9iQP0xWX418PpqVt50Y2zJyHHVT61lC3wT2I8jqagdLkk7JkX0zHn+tct4K8Ty3ch0jVTt1CEYVm/5agf1/nXY1nKLg7MRRZNT"
            @"AJWe0Y9gYmH67jUUT6z5hWaGyCdnSRj+mK0jwOBms641iK2kMcsFyGHYR5/UUk2+gxZ49TZcRvBn6kf0rHuLe9jkYTyxA9RtQn9S"
            @"a1P7diP3bW5P1QD+ZqhcXTXEhlZSueinsK1hzLdAURbzDl7uRvYIoH8qlwQACc+/rT2INRyOqIWZgqgZJPQVpuAhFYF5ey6ref2f"
            @"Y5+zIf8ASZh0I/ug1Jc3curSG2tC0dueHkH3nHt7Vp2trFZ26wwIEQDoO59c02uXfcaAlbdAEXCIpwB2AFcb4TsTeX4vZhlUYyfV"
            @"ieP6n8K3PFd+bDTSUGXmzGPbIOTUPh64tbPQIZZJo0wmZPmGQR7URuo6dSuh0BYAcmsO61l7u6+w6TiSX/lpPjKRD19zVUy33iIl"
            @"Yd1ppueXI+eX6e1aEkth4fsQiqETPyovLyH+ppWt6i2JrO3h0a0keWVpHY7pJmHzSN2GP0ArH0V7i88eIAPKdpQWwc7VUAkZ+gwf"
            @"xq/ax3l9KLy6jWADHkQk5Mfqx/2sdPSsjwyyp8Q4o4xtRbiRQB2AVqa2YJnsEsqQxtJK6oijLMxwAK8C1m4W51a9nQ7lkndlPqCT"
            @"itvxv4un1m9ltLdylhC5UBT/AK0j+I+1cpuycdauhTcFd9RLQdK2cnkgdCaY56gHGKngFv8A8vAkPpsI/XNI8KsWaNv3bEhc9eOe"
            @"grcT1KeKKshEx8yqT/v4op2FY+jqKKK8gArM8SMY9Du5QcGJBKD/ALpDf0rTrO8QNH/ZNxFJ/wAvK+Qo9Wf5R+pprcDQUhlDA5BG"
            @"RS1DZxNBaQQu29o41Ut6kDGampAYfibwxZeIbfEw8q4Qfu51HI9j6ivOtY0bxPpsCQTW73cNu2YLmIb2jHoCOQPY17DRWsKsoabl"
            @"KVjxvSPFc0NzHDqbKYy2GcrtZPqO4qfT5oZ9f017eYSmUSKQOucsAPyxXo+q6JYX4JubRHz/ABBQT+Vcne+AbYv52nu6FTkGF8Mp"
            @"+h6V0wrwd+g+YsQ/LcXSEYw4bB7ZUf1BrTtdSliUxS/vYSMFW649jXKumuaVcySTA6lEVCsG+WUAZx9eprWsruO7gEqBlz1Vhyp9"
            @"DiolG+oil4i0kXbi6092ju4DuifoT7Vv+DvFi6yhs71fJ1KEYdTwH9x/hVMsv94fWsXV9Ke4lW+05/Kv4uVZT9/2NOykuWQj0+op"
            @"reKYfvY1b61yGk+OY0gjGs21xan7jTGMlQw65x/OustL61vYxJa3EUyEZBRwa5pQlHcRBPYWscLv5eMKf4jWDWlq97vPkRN8o+8R"
            @"3rGkuY4m2E7pD0ReW/8ArVpBOwElxcxW0LSzOEReprm7k6hr0wREMFmDwG7+5rUkthO32rUCqxx8qrH5EH9TV+ygu9QQfYYhBb/8"
            @"/M64GP8AZXqfqcCt1JQVxla3htdItQGkC54Lt1c+gH9BUepLrB0ye7tLVLWCJC5kuWw7Aei9vxrYsINPspjJbJPql4vDTnBVPoxw"
            @"q/Qc1X+I10RpNvYo2x72YKf90cn9cVkpXkkB5zOdS8S3cUMcbTMi9BwF9WJ6Ct3SvCdrZ4kvStzOOcdUH+NdIbqEWqQ2kSxQY52j"
            @"Bk9CfWsG41G7uZntrBAZs4Z+qwj3Pc+1aOcpaLRDuWNT1VLIpbwJ592/EcKdvr6Co9N0lxP9t1BvPvW+6P4YvZRU+maXFYKzZMtx"
            @"JzJM/wB5j/QVeFZN20Qhy9R9a8ybUZLHXLy8hOJFklCn0Lbhn8M16bH99c9M15Ff83lwexlcgn/eNXT6iuNBwpz1+tPUZUkNnHUY"
            @"qtu/GpI5Wj5ViM8Y9a6UwuWw42DIw3Q0smCm8gqWxjsMdMj8qriTjkfiOOaUyFgBgZzVXC4rD5jRUZzmii4rn0rRRRXkjCs28h+2"
            @"6raxkZitP37e7nKoPw+Y/gK0qYiBWZgOWOSfWmtAH0UUUgCiiigAqGe2jnGSNr9nXhh+NTUUAY91FfRDElvHqMI7AhJR9M8H8xWR"
            @"PpGl6nN+7kntLrsp/dTA+2fvD8xXX1FPbxXMZjnjSRD2YZq1NoDkl0XVLdtkN7BeY/gnQxSfmMg/lUM6PB/x/wBnJb+rsoZP++hk"
            @"fniulm02VQBbyiSMdIpyTj/df7w/Wq66lJZN5N0jrk4AlPX/AHW6H+dXztjMAxWrodzqY2HIEuAR+dZzaJo8LiSOcWx9p1x+RroL"
            @"2LR7iXfdaHbu3q0a5P6UkKaHD/q9DtV/7ZIf6VSmwMtLy1i/d/2tbSDoAxXP5rilgW8lZodK07zGY8zspSIe+Ty1bw1DT7dTIunw"
            @"RBBndtVQv44qnceI76/wumRrBCetzIuc/wC6vf6nimpN7IEEWmWWk+Xc67c/br9j+6iC5GfRIx1+tX4tNudWlW41VnS26x2QOB7F"
            @"8dfpzXOxa1HpNw62sLanqT/6yQje/wBC38I9hV+HxbdLIkd1HAruwUoFZWQnpkHqD6ihxm9R2Z018PJ06XylChE+UAYAxXn/AIkv"
            @"W1rxTawYCx2kRZhnjOM5/wDQa7TxFffZdI3gZMzpGAP9ojP6ZrzrRoI9W1DUbqcMY2baAGxkE9D7YAp0Y6OTEi2xm1TEFmzRWSAK"
            @"8/eTHZfb3rTtLWGzhENvGEQdh1J9TVnYIQI1VQoAwF6AUnvQ3cBpB6Ht2oApaTr7VAhy/eX615XZi3Ouol5t+zfaSJQzYyMmvUN3"
            @"zZrhNT8KXTX140LxszEzRR95FJOQPcenvV02tbiKGt+H7jSkjmZd0EgyGBzsz2J+nesnG0lWHOfWtfTvEN/aQmzkVbq2wQYZRnA7"
            @"4PUVnXUtszsYIGRWHCls7DkfmP8AGtlfqIhDH1pQ1M+vf3oqwJhKO4oqDFFAj6dorNGv6YWdUvEkMbbW8sFsH04HWkOrPPxYWNxO"
            @"T/G6mJB9S3P5A15tmWadFQ2guPJH2sxmUkkiPO0e3PX61NSAKKKKACo5mdE3RpvI6rnBxUlFAFeO8idgjExuf4XGDVioZoBJ1VXX"
            @"urDI/wDrVWltpYULWUjKR1jc5X9aegF+isRtVuY22uqZ7jB4qWLWQR+8j/75p8rA1qZNEs0TRuAVYYIIzVRNVtm6ll+oqwt3A/SR"
            @"aVmBgXPhaSMFtMvTC3aKVd8R/DqPwqilvqMcohu9OkVzwJID5kbfj1H4iuxDq3Rgfxp1VzvqBxd3p6yPGbmJ8xnKq2dufUjoayw8"
            @"2v622jWUxhiiBa6nXrgdVX88V6FdSxxRMZMHjoRmuF+FEGYNVvZFxI8/lknqMcn9W/StIz91sdzcazs9MtRBbRKIU4UDjnpknqT1"
            @"5rz/AMTzLb67buufkVGfnJPzE16PqAslgUSXTKiKXUkZVuuTmvJb+c63q888EeI5ZFiiX9B+mTWtB6tsaZ2Ov6rKlqkQkzFHHJMA"
            @"exxtX9Wqr4Ri8rSA56yyM34Dj+lZXieY4vCvKRmK3B/Nz/Suh0uE2+nW0OMFIxn69TVOyhYC9nNIaZz60uaxuSKTTC1BNMJqRD1w"
            @"frVLV3ggtS9zNtUH93x8wftsI5z+dF5fJa7UCtLcSf6uFPvN/gPes+K2uEuhe6iVlueUggGCinttP8yRVIDkrwLqhklCGG/TPmKF"
            @"wJgOpwOjeorLljaPGcEEZDDuK9NudKjurZELeVcRuZVmQYIkPU/SuI1+WKe4QiBoLkAi5XGFL5+8B7jmt4O+iEY1LUphwgbIPt3F"
            @"N21rYQyinlaKLAfQvh3Sk0TRLWxTBaJPnI/ic8sfzrSHTmlory3qWFFFFABRSZGcZ5paACiiigApsiLIjI4yrDBFOooAw77THiPm"
            @"Q5dByR3FUd4K42L9QOa6qqF3pySMZI1AbuvQGrUu4GHSZqSRdjFSpUg9D1FRGrAN7D+I/nR58q9JXH/AjUbU0mgRDf3V5EfNRnuY"
            @"sZeHPzD3X1+hrC0TX5dBm1KWFGn026l85WVcmJj1Vh1B+vpXTLMixlWgR27MScisq5sYZ5/PjdoLheDLEcE+zDoR9apNbMZz+ta7"
            @"JraCGBPsNi3Ds/Ly+yIDk1a0TTVsR9tuk8iOJT5UTkZUd3Y/3j+laMayW9wc2Vud/SeIbCfqMHH54qt4hS4n0yWKMujyYREVhl2P"
            @"qfTGTVX6IDG02db2ezuJ0Jt3vZGct90yMPk/LH612W4iuf16EWvhtUtwB9naIrj1DDmtzzAyggcEZzSk76hcdmkNNBpc1IhetZmo"
            @"6i8c32KwQTXrDOD92If3mP8ASkvtQle4+w6bhrnH7yU8rAPU+p9BUtjpsFjGBGXLk7nkY/NIT1Jp2tuA2ztItNikuJ5TLOwzNO/V"
            @"vYeg9AKntIXkY3Nyu2RhhEP/ACzX0+p71L5ayMpcZCHIHv61NnAouIVELMFUgepPQVxXjhYTrbGAHaEVSx/iIAyf1rswa4nxSwMv"
            @"m/355B/3yFH9K2or3rgzDCrjnP4U1lFIG5pzsSBntxXYSRHiil8xl4DYFFQB9KUVBeSCG1llOTsUtgHGcVjL4ogWP54m3AfNzwD2"
            @"Ge+ePzryDQ6Ciub/AOEtiKMRbsMMAMt1Gfm/HrirD+JYQrYhdXC5G9lA6ZHOe9AGzJGkgw6hgOeaZ5JX/VyMPZvmFVNF1NtTt2lM"
            @"PlhW25DZ3e49BWjQBTkvlglEc+ASM7l5H/1qtI6yKGRgynuKR4o5PvorfUVD9lSHLwlkP90Hg/hT0As0VWtrxJm2MCkg6q39Ks0g"
            @"CiiigCvd2cd0mGGGHRh1FYF5bSWr7ZOnZh0NdPUc0KTxlJFDKe1UpWA5I4qMmtDUdNe0y6ZeL19PrWaTWiaARjVO4DwyefGNyniV"
            @"AOT6MPcfqKsscU1iVwT35oENSRZYw8bBlPRhWfrchtrWO8Az9llWRh6qflb9DWnaQWb3Obh5YFPVojjJ9x/9apPEXhy2m0yWWG/l"
            @"liZSoi3AAkjjoAT9DQmrgcp4tuVl0a5S0xKvymV15VRkd+menFbGksTpVozSNIWiU7m6nIrFSQXXgNuACtuVIA7qf/rVf8MTed4e"
            @"sm7qhQ/gSKp7Aam6srUtRnluDp+ljdckfvZf4YB7+9S38txI4tLP5ZWGXmI4iX19z6CprO0t9Ot/Lh4QfM7t1Y9yTSWgBplhHp1t"
            @"5SHcSdzuerN6mrdV4JWmzJjbGfuA9T71PmgBw4oLUwn3pM0APDc+1cT4jO7TtNfvI0sn/fTZ/rXXXkghs55P7kbN+Qrh/FE+24tL"
            @"TtbW6KfqRk/0raluJmWDSlsj6VErZ4yKUtgda6biAmim7qKVwPpllDKVYAg8EHvURtbc4zBGccD5BxRRXlFmRqVlbLnEKDHbaKxZ"
            @"oYyeY0PblRRRWkRMu6dqE0EmxFjAbGfkAz+VdLBIZEBOOnaiipkCJD0qjaXkk08iMFwpwMCiikMtywRzD94gPoe4qvBK4u3tydyK"
            @"MgnrRRQBcooopAFFFFACEAggjIPY1y2u20drdKIRtVlyR6UUVUdwMvrmmNRRViG0ooopgcrpRP8AwimpL2VpgPyqx4Pdl8Nhh1Rp"
            @"CKKKp7MDagQJGMZJb5iT1JNVLljNqsVq5/ciPzSo/iOcDPtRRSQGiKM0UUgI3J3U5T8tFFMZU1Y/8Sy594yK8/11y+tXhY5xKR+A"
            @"4FFFbUxMpJ1p2aKK2EAooooEf//Z"
            ];
            NSData *d = [[NSData alloc] initWithBase64EncodedString:[parts componentsJoinedByString:@""] options:0];
            if (d) yutaImg = [UIImage imageWithData:d];
        });
        if (yutaImg) {
            CGContextSaveGState(ctx);
            [pill addClip];
            double phase = [[NSDate date] timeIntervalSince1970];
            CGFloat osc = (CGFloat)(sin(phase * 1.6) * 3.0); // Yuta oscillates left/right
            CGFloat imgW = pillRect.size.width * 1.12, imgH = imgW * 0.5; // aspect-fill whole wide rectangle
            [yutaImg drawInRect:CGRectMake(pillRect.origin.x + (pillRect.size.width - imgW) / 2 + osc, pillRect.origin.y + (pillRect.size.height - imgH) / 2, imgW, imgH)
                      blendMode:kCGBlendModeNormal alpha:0.38];
            [[UIColor colorWithRed:0.05 green:0.04 blue:0.11 alpha:0.45] setFill];
            UIRectFill(pillRect);
            CGContextRestoreGState(ctx);
        }
        [[UIColor colorWithRed:0.55 green:0.25 blue:1.0 alpha:1] setStroke]; pill.lineWidth = 1.5; [pill stroke];
        // Yuta circle avatar left (like reference), no signal bars / no other logo
        CGFloat avatarD = (entries.count == 1) ? 26 : 18;
        CGRect avatarRect = CGRectMake(pillRect.origin.x + 40, // content centred in wide flat pill pillRect.origin.y + (pillRect.size.height - avatarD) / 2, avatarD, avatarD);
        if (yutaImg) {
            CGContextSaveGState(ctx);
            [[UIBezierPath bezierPathWithOvalInRect:avatarRect] addClip];
            double phase2 = [[NSDate date] timeIntervalSince1970];
            CGFloat osc2 = (CGFloat)(sin(phase2 * 1.6) * 1.5);
            CGContextSetInterpolationQuality(ctx, kCGInterpolationHigh); [yutaImg drawInRect:CGRectInset(avatarRect, -2 + osc2, -2) blendMode:kCGBlendModeNormal alpha:1.0];
            CGContextRestoreGState(ctx);
        }
        [[UIColor colorWithRed:0.65 green:0.3 blue:1.0 alpha:1] setStroke];
        UIBezierPath *avatarRing = [UIBezierPath bezierPathWithOvalInRect:avatarRect];
        avatarRing.lineWidth = 1.5; [avatarRing stroke];
        [[UIColor colorWithRed:1 green:0.15 blue:0.25 alpha:1] setFill];
        [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(pillRect.origin.x + 38, pillRect.origin.y + 2, 5, 5)] fill]; // red dot


        if (entries.count == 1) {
            // Only FPS counter over moving Yuta background: no bars, no delta
            NSArray *entry = entries.firstObject;
            NSDictionary *numAttrs = @{NSFontAttributeName:  [UIFont boldSystemFontOfSize:14],
                                       NSForegroundColorAttributeName: entry[2], NSStrokeColorAttributeName: [UIColor blackColor], NSStrokeWidthAttributeName: @-2};
            NSDictionary *labelAttrs = @{NSFontAttributeName:  [UIFont boldSystemFontOfSize:8],
                                         NSForegroundColorAttributeName: white};
            CGSize numSize = [(NSString *)entry[0] sizeWithAttributes:numAttrs];
            CGSize labelSize = [(NSString *)entry[1] sizeWithAttributes:labelAttrs];
            CGFloat totalW = numSize.width + 2 + labelSize.width; // FPS label close to number
            CGFloat availX = pillRect.origin.x + 68; CGFloat availW = pillRect.size.width - 68 - 38; // centred group CGFloat startX = availX + MAX(0, (availW - totalW) / 2); if (startX + totalW > pillRect.origin.x + pillRect.size.width - 2) startX = pillRect.origin.x + pillRect.size.width - 2 - totalW; // centred, FPS fully visible
            [(NSString *)entry[0] drawAtPoint:CGPointMake(startX, pillRect.origin.y+(pillRect.size.height-numSize.height)/2) withAttributes:numAttrs];
            [(NSString *)entry[1] drawAtPoint:CGPointMake(startX+numSize.width+2, pillRect.origin.y+(pillRect.size.height-labelSize.height)/2+2) withAttributes:labelAttrs];
        } else {
            // Compact 2x2 grid: label stacked OVER value in each cell.
            // (Old side-by-side label+value overflowed its 20pt column
            // into the next cell -> FPS/CPU/RAM/TEMP overlap glitch.)
            CGFloat gridX = pillRect.origin.x + 59; // centred grid in wide flat pill
            CGFloat gridW = pillRect.origin.x + pillRect.size.width - 37 - gridX;
            CGFloat colW = gridW / 2.0;
            NSUInteger rows = (entries.count + 1) / 2;
            CGFloat rowH = pillRect.size.height / MAX(1, (CGFloat)rows);
            for (NSUInteger i = 0; i < entries.count; i++) {
                NSArray *entry = entries[i];
                CGFloat cx = gridX + (i % 2) * colW;
                CGFloat cy = pillRect.origin.y + (i / 2) * rowH;
                NSDictionary *labelAttrs = @{NSFontAttributeName:  [UIFont boldSystemFontOfSize:5],
                                             NSForegroundColorAttributeName: [UIColor colorWithRed:0.75 green:0.72 blue:0.85 alpha:1]};
                NSDictionary *valAttrs = @{NSFontAttributeName:  [UIFont boldSystemFontOfSize:7.5],
                                           NSForegroundColorAttributeName: entry[2],
                                           NSStrokeColorAttributeName: [UIColor blackColor], NSStrokeWidthAttributeName: @-2};
                // Centre each line inside its own cell, clamped to cell width
                CGSize labelSize = [(NSString *)entry[1] sizeWithAttributes:labelAttrs];
                CGSize valSize = [(NSString *)entry[0] sizeWithAttributes:valAttrs];
                CGFloat lx = cx + MAX(0, (colW - labelSize.width) / 2);
                CGFloat vx = cx + MAX(0, (colW - valSize.width) / 2);
                CGFloat blockH = labelSize.height + valSize.height - 2;
                CGFloat topY = cy + MAX(0, (rowH - blockH) / 2);
                [(NSString *)entry[1] drawAtPoint:CGPointMake(lx, topY) withAttributes:labelAttrs];
                [(NSString *)entry[0] drawAtPoint:CGPointMake(vx, topY + labelSize.height - 2) withAttributes:valAttrs];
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

- (void)pictureInPictureControllerWillStartPictureInPicture:(AVPictureInPictureController *)controller {
    [self applyPiPControlsStyle];
    // Move the live layer into the PiP window content view.
    if (self.pipContentView) { [self.pipCallVC.view layoutIfNeeded]; [self.pipContentView layoutIfNeeded]; }
    if (self.pipContentView && self.pipLayer.superlayer != self.pipContentView.layer) {
        [self.pipLayer removeFromSuperlayer];
        self.pipLayer.frame = self.pipContentView.bounds;
        [self.pipContentView.layer addSublayer:self.pipLayer];
    }
    [self enqueueOverlayFrame:self.latestFPSMetrics ?: [self fpsMetrics]];
}
- (void)pictureInPictureControllerDidStartPictureInPicture:(AVPictureInPictureController *)controller {
    self.pipView.hidden = YES; // hide inline view: no ghost double UI
    [self applyPiPControlsStyle];
    if (self.pipContentView) { [self.pipCallVC.view layoutIfNeeded]; [self.pipContentView layoutIfNeeded]; self.pipLayer.frame = self.pipContentView.bounds; }
    [self enqueueOverlayFrame:self.latestFPSMetrics ?: [self fpsMetrics]];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [self openGameAfterPiP]; }); // open fast: 0.2s after PiP starts
}

- (void)pictureInPictureController:(AVPictureInPictureController *)controller
    restoreUserInterfaceForPictureInPictureStopWithCompletionHandler:(void (^)(BOOL restored))completionHandler {
    // Tap on square must NOT bring user back into app
    if (completionHandler) completionHandler(NO);
}

- (void)pictureInPictureControllerDidStopPictureInPicture:(AVPictureInPictureController *)controller {
    [self applyPiPWindowSize]; // same 70x35 window back inline, pill fills window
    if (self.pipView) { self.pipView.frame = CGRectMake(8, 44, 70, 35); }
    // Move the live layer back inline, same small rectangle size.
    if (self.pipView && self.pipLayer.superlayer != self.pipView.layer) {
        [self.pipLayer removeFromSuperlayer];
        self.pipLayer.frame = self.pipView.bounds;
        [self.pipView.layer addSublayer:self.pipLayer];
    }
    self.pipView.hidden = YES;
}

- (void)pictureInPictureController:(AVPictureInPictureController *)controller
    failedToStartPictureInPictureWithError:(NSError *)error {
}

- (void)pictureInPictureController:(AVPictureInPictureController *)c setPlaying:(BOOL)playing {
    if (self.pipLayer.controlTimebase) CMTimebaseSetRate(self.pipLayer.controlTimebase, 1.0); // always live, ignore pause taps
}
- (CMTimeRange)pictureInPictureControllerTimeRangeForPlayback:(AVPictureInPictureController *)c {
    return CMTimeRangeMake(kCMTimeZero, CMTimeMake(86400, 1)); // finite: no LIVE badge
}
- (BOOL)pictureInPictureControllerIsPlaybackPaused:(AVPictureInPictureController *)c { return NO; }
- (void)pictureInPictureController:(AVPictureInPictureController *)c didTransitionToRenderSize:(CGSize)s {
    [self applyPiPControlsStyle]; // reapply 70x35 window / 73x32 pill on every size transition
    if (self.pipContentView) { [self.pipContentView layoutIfNeeded]; self.pipLayer.frame = self.pipContentView.bounds; }
}
- (void)pictureInPictureController:(AVPictureInPictureController *)c skipByInterval:(CMTime)i completion:(void (^)(void))done { if (done) done(); }

- (BOOL)prefersStatusBarHidden { return YES; }
- (BOOL)shouldAutorotate { return NO; } // lock orientation: PiP must not flip
- (UIInterfaceOrientationMask)supportedInterfaceOrientations { return UIInterfaceOrientationMaskPortrait; }

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

@end
