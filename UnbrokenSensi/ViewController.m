#import "ViewController.h"
#import <WebKit/WebKit.h>
#import <AVFoundation/AVFoundation.h>
#import <Photos/Photos.h>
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

- (BOOL)prefersStatusBarHidden { return YES; }

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

@end
