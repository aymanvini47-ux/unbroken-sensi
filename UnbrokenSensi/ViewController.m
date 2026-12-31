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

@interface ViewController () <WKScriptMessageHandler, WKNavigationDelegate, AVPictureInPictureControllerDelegate>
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
@property (nonatomic, assign) unsigned long long prevCpuUsed;
@property (nonatomic, assign) unsigned long long prevCpuTotal;
@property (nonatomic, strong) AVPlayerLayer *pipLayer;
@property (nonatomic, strong) AVPlayer *pipPlayer;
@property (nonatomic, assign) NSTimeInterval pipLastRefresh;
@property (nonatomic, assign) BOOL pipGenerating;
@property (nonatomic, assign) NSInteger pipStartAttempts;
@property (nonatomic, strong) AVPictureInPictureController *pipController;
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
    [self refreshOverlayInBackgroundIfNeeded:m];
}

// While PiP is active over Free Fire, regenerate the pill video every
// ~6s with fresh CPU/RAM/temp (device FPS = screen refresh rate) and
// swap the player item in place. Audio+PiP background modes keep the
// metrics timer running; if iOS suspends us, the loop simply keeps
// playing the last values.
- (void)refreshOverlayInBackgroundIfNeeded:(NSDictionary *)metrics {
    if (!self.pipController.isPictureInPictureActive || self.pipGenerating) return;
    NSTimeInterval now = [NSDate timeIntervalSinceReferenceDate];
    if (now - self.pipLastRefresh < 6.0) return;
    self.pipLastRefresh = now;
    CVPixelBufferRef frame = NULL;
    @try { frame = [self renderOverlayPixelBufferWithMetrics:metrics]; }
    @catch (NSException *e) { frame = NULL; }
    if (!frame) return;
    self.pipGenerating = YES;
    [self writeOverlayVideoFromFrame:frame completion:^(NSURL *url) {
        self.pipGenerating = NO;
        if (!url || !self.pipPlayer) return;
        AVPlayerItem *item = [AVPlayerItem playerItemWithURL:url];
        [self.pipPlayer replaceCurrentItemWithPlayerItem:item];
        [self.pipPlayer play];
    }];
}

- (void)pipItemEnded:(NSNotification *)note {
    if (note.object != self.pipPlayer.currentItem) return;
    [self.pipPlayer seekToTime:kCMTimeZero];
    [self.pipPlayer play];
}

- (void)activeFPS:(NSString *)variant openGame:(BOOL)openGame {
    // Native is the single opener now: it opens Free Fire only after
    // PiP actually starts (didStart), so the overlay is already alive
    // over the game. The web timer checks document.hidden and will
    // not navigate a second time. openGame param kept for JS compat.
    (void)openGame;
    self.pipShouldOpenGame = YES;
    self.pendingGameVariant = variant ?: @"";
    self.pipOpenedGame = NO;
    [self startFPSMetrics];
    AVAudioSession *session = [AVAudioSession sharedInstance];
    [session setCategory:AVAudioSessionCategoryPlayback
             withOptions:AVAudioSessionCategoryOptionMixWithOthers error:nil];
    [session setActive:YES error:nil];
    if (self.pipGenerating) return;
    if (![AVPictureInPictureController isPictureInPictureSupported]) {
        [self openGameAfterPiP];
        return;
    }
    if (self.pipController.isPictureInPictureActive) {
        [self openGameAfterPiP];
        return;
    }
    // Render the pill frame on the main queue (UIKit text/avatar),
    // then encode a 10s MP4 on a background queue with AVAssetWriter.
    NSDictionary *metrics = self.latestFPSMetrics ?: [self fpsMetrics];
    CVPixelBufferRef frame = NULL;
    @try { frame = [self renderOverlayPixelBufferWithMetrics:metrics]; }
    @catch (NSException *e) { frame = NULL; }
    if (!frame) { [self openGameAfterPiP]; return; }
    self.pipGenerating = YES;
    [self writeOverlayVideoFromFrame:frame completion:^(NSURL *url) {
        self.pipGenerating = NO;
        if (!url) { [self openGameAfterPiP]; return; }
        @try {
            [self setupPiPOverlayWithURL:url];
            self.pipStartAttempts = 0;
            [self tryStartPiP];
        } @catch (NSException *e) {
            [self openGameAfterPiP];
        }
        // Fallback: never trap the user in the app.
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3.0 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{ [self openGameAfterPiP]; });
    }];
}

- (void)tryStartPiP {
    if (!self.pipController || self.pipController.isPictureInPictureActive) return;
    if (self.pipController.isPictureInPicturePossible) {
        [self.pipController startPictureInPicture];
        return;
    }
    if (++self.pipStartAttempts < 20) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{ [self tryStartPiP]; });
    }
}

- (void)openGameAfterPiP {
    if (!self.pipShouldOpenGame) return;
    if (self.pipOpenedGame) return;
    self.pipOpenedGame = YES;
    [self openFreeFireVariant:self.pendingGameVariant ?: @""];
}

- (void)setupPiPOverlayWithURL:(NSURL *)url {
    // Tear down any previous overlay first.
    if (self.pipController.isPictureInPictureActive) {
        [self.pipController stopPictureInPicture];
    }
    [self.pipPlayer pause];
    [self.pipLayer removeFromSuperlayer];
    self.pipPlayer = nil;
    self.pipLayer = nil;
    self.pipController = nil;

    AVPlayerItem *item = [AVPlayerItem playerItemWithURL:url];
    self.pipPlayer = [AVPlayer playerWithPlayerItem:item];
    self.pipPlayer.muted = YES;
    self.pipPlayer.actionAtItemEnd = AVPlayerActionAtItemEndNone;
    [[NSNotificationCenter defaultCenter] removeObserver:self name:AVPlayerItemDidPlayToEndTimeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(pipItemEnded:)
        name:AVPlayerItemDidPlayToEndTimeNotification object:nil];
    self.pipLayer = [AVPlayerLayer playerLayerWithPlayer:self.pipPlayer];
    self.pipLayer.frame = CGRectMake(12, 60, 150, 54);
    self.pipLayer.backgroundColor = [UIColor clearColor].CGColor;
    self.pipLayer.cornerRadius = 27;
    self.pipLayer.masksToBounds = YES;
    self.pipLayer.videoGravity = AVLayerVideoGravityResizeAspectFill;
    [self.view.layer addSublayer:self.pipLayer];
    self.pipController = [[AVPictureInPictureController alloc] initWithPlayerLayer:self.pipLayer];
    self.pipController.delegate = self;
    if (@available(iOS 14.0, *)) {
        self.pipController.canStartPictureInPictureAutomaticallyFromInline = NO;
    }
    self.pipLastRefresh = [NSDate timeIntervalSinceReferenceDate];
    [self.pipPlayer play];
}

// Encode the rendered pill frame as a 10 second, 5 fps H.264 MP4
// (480x172). AVPlayerLayer PiP plays this reliably on iPhone 7 Plus,
// unlike the sample-buffer layer which showed a black square.
- (void)writeOverlayVideoFromFrame:(CVPixelBufferRef)frame
                        completion:(void (^)(NSURL *url))completion {
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSURL *outURL = nil;
        @try {
            NSString *path = [NSTemporaryDirectory() stringByAppendingPathComponent:@"fps-overlay.mp4"];
            [[NSFileManager defaultManager] removeItemAtPath:path error:nil];
            NSURL *url = [NSURL fileURLWithPath:path];
            NSError *err = nil;
            AVAssetWriter *writer = [AVAssetWriter assetWriterWithURL:url
                                                               fileType:AVFileTypeMPEG4
                                                                  error:&err];
            if (!writer) { CFRelease(frame); dispatch_async(dispatch_get_main_queue(), ^{ completion(nil); }); return; }
            NSDictionary *settings = @{
                AVVideoCodecKey: AVVideoCodecTypeH264,
                AVVideoWidthKey: @480,
                AVVideoHeightKey: @172,
                AVVideoCompressionPropertiesKey: @{
                    AVVideoAverageBitRateKey: @900000,
                    AVVideoMaxKeyFrameIntervalKey: @5,
                    AVVideoProfileLevelKey: AVVideoProfileLevelH264MainAutoLevel
                }
            };
            AVAssetWriterInput *input = [AVAssetWriterInput assetWriterInputWithMediaType:AVMediaTypeVideo
                                                                             outputSettings:settings];
            input.expectsMediaDataInRealTime = NO;
            NSDictionary *attrs = @{
                (id)kCVPixelBufferPixelFormatTypeKey: @(kCVPixelFormatType_32BGRA),
                (id)kCVPixelBufferWidthKey: @480,
                (id)kCVPixelBufferHeightKey: @172
            };
            AVAssetWriterInputPixelBufferAdaptor *adaptor =
                [AVAssetWriterInputPixelBufferAdaptor assetWriterInputPixelBufferAdaptorWithAssetWriterInput:input
                                                                                   sourcePixelBufferAttributes:attrs];
            if (![writer canAddInput:input]) { CFRelease(frame); dispatch_async(dispatch_get_main_queue(), ^{ completion(nil); }); return; }
            [writer addInput:input];
            if (![writer startWriting]) { CFRelease(frame); dispatch_async(dispatch_get_main_queue(), ^{ completion(nil); }); return; }
            [writer startSessionAtSourceTime:kCMTimeZero];
            const int totalFrames = 50; // 10s at 5fps (fast encode on iPhone 7 Plus)
            BOOL ok = YES;
            for (int i = 0; i < totalFrames && ok; i++) {
                int spins = 0;
                while (!input.isReadyForMoreMediaData) {
                    if (++spins > 500) { ok = NO; break; }
                    [NSThread sleepForTimeInterval:0.005];
                }
                if (!ok) break;
                CVPixelBufferRef copy = NULL;
                if (adaptor.pixelBufferPool) {
                    CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, adaptor.pixelBufferPool, &copy);
                }
                if (!copy) {
                    NSDictionary *cattrs = @{(id)kCVPixelBufferCGImageCompatibilityKey: @YES,
                                             (id)kCVPixelBufferCGBitmapContextCompatibilityKey: @YES};
                    CVPixelBufferCreate(kCFAllocatorDefault, 480, 172, kCVPixelFormatType_32BGRA,
                                        (__bridge CFDictionaryRef)cattrs, &copy);
                }
                if (!copy) { ok = NO; break; }
                CVPixelBufferLockBaseAddress(frame, kCVPixelBufferLock_ReadOnly);
                CVPixelBufferLockBaseAddress(copy, 0);
                uint8_t *src = CVPixelBufferGetBaseAddress(frame);
                uint8_t *dst = CVPixelBufferGetBaseAddress(copy);
                size_t srcRow = CVPixelBufferGetBytesPerRow(frame);
                size_t dstRow = CVPixelBufferGetBytesPerRow(copy);
                size_t rowBytes = MIN(srcRow, dstRow);
                for (int y = 0; y < 172; y++) memcpy(dst + y * dstRow, src + y * srcRow, rowBytes);
                CVPixelBufferUnlockBaseAddress(copy, 0);
                CVPixelBufferUnlockBaseAddress(frame, kCVPixelBufferLock_ReadOnly);
                ok = [adaptor appendPixelBuffer:copy withPresentationTime:CMTimeMake(i, 5)];
                CVPixelBufferRelease(copy);
            }
            CFRelease(frame);
            [input markAsFinished];
            dispatch_semaphore_t sem = dispatch_semaphore_create(0);
            [writer finishWritingWithCompletionHandler:^{ dispatch_semaphore_signal(sem); }];
            dispatch_semaphore_wait(sem, dispatch_time(DISPATCH_TIME_NOW, 10 * NSEC_PER_SEC));
            if (ok && writer.status == AVAssetWriterStatusCompleted) outURL = url;
        } @catch (NSException *e) {
            outURL = nil;
        }
        dispatch_async(dispatch_get_main_queue(), ^{ completion(outURL); });
    });
}

- (CVPixelBufferRef)renderOverlayPixelBufferWithMetrics:(NSDictionary *)metrics {
    if (!metrics) metrics = self.latestFPSMetrics ?: [self fpsMetrics];
    self.latestFPSMetrics = metrics;
    const int W = 480, H = 172;
    CVPixelBufferRef pixelBuffer = NULL;
    NSDictionary *attrs = @{(id)kCVPixelBufferCGImageCompatibilityKey: @YES,
                            (id)kCVPixelBufferCGBitmapContextCompatibilityKey: @YES};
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
        double fps = [metrics[@"maxFps"] doubleValue] > 0 ? [metrics[@"maxFps"] doubleValue] : [metrics[@"fps"] doubleValue]; // device FPS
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
                UIColor *c = fps >= 50 ? green : fps >= 30 ? yellow : red;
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
            UIColor *c = fps >= 50 ? green : fps >= 30 ? yellow : red;
            [entries addObject:@[[NSString stringWithFormat:@"%d", (int)round(fps)], @"FPS", c]];
        }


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
        CGFloat avD = entries.count == 1 ? 104 : 92;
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
            NSDictionary *numAttrs = @{NSFontAttributeName: [UIFont boldSystemFontOfSize:92],
                                       NSForegroundColorAttributeName: entry[2]};
            CGSize numSize = [(NSString *)entry[0] sizeWithAttributes:numAttrs];
            [(NSString *)entry[0] drawAtPoint:CGPointMake(x, (H-numSize.height)/2) withAttributes:numAttrs];
            x += numSize.width + 14;
            NSDictionary *labelAttrs = @{NSFontAttributeName: [UIFont boldSystemFontOfSize:42],
                                         NSForegroundColorAttributeName: white};
            CGSize labelSize = [(NSString *)entry[1] sizeWithAttributes:labelAttrs];
            [(NSString *)entry[1] drawAtPoint:CGPointMake(x, (H-labelSize.height)/2 + 8) withAttributes:labelAttrs];
            x += labelSize.width + 16;
            // mini purple bars
            [[UIColor colorWithRed:0.6 green:0.3 blue:1.0 alpha:1] setFill];
            CGFloat barW = 11, gap = 7, baseY = H/2 + 30;
            CGFloat heights[4] = {26, 40, 54, 68};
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
                NSDictionary *labelAttrs = @{NSFontAttributeName: [UIFont boldSystemFontOfSize:22],
                                             NSForegroundColorAttributeName: [UIColor colorWithRed:0.75 green:0.72 blue:0.85 alpha:1]};
                [(NSString *)entry[1] drawAtPoint:CGPointMake(cx, cy + 20) withAttributes:labelAttrs];
                CGSize labelSize = [(NSString *)entry[1] sizeWithAttributes:labelAttrs];
                NSDictionary *valAttrs = @{NSFontAttributeName: [UIFont boldSystemFontOfSize:36],
                                           NSForegroundColorAttributeName: entry[2]};
                [(NSString *)entry[0] drawAtPoint:CGPointMake(cx + labelSize.width + 10, cy + 8) withAttributes:valAttrs];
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
    [self openGameAfterPiP];
}

- (void)pictureInPictureControllerDidStopPictureInPicture:(AVPictureInPictureController *)controller {
    self.pipLayer.hidden = YES;
}

- (void)pictureInPictureController:(AVPictureInPictureController *)controller
    failedToStartPictureInPictureWithError:(NSError *)error {
    [self openGameAfterPiP];
}

- (BOOL)prefersStatusBarHidden { return YES; }

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

@end
