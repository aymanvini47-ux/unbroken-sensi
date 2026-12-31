// KKPhotoUI v1.0 - Clean-room albums interface dylib (dark / green).
// Rebuilt from the extracted KKPhoto.app feature set (Localizable.strings +
// class names) after the original source was lost. This is NOT the original
// Frameworks/KKPhoto.dylib (an obfuscated license/premium-check tweak) and
// contains no license/premium bypass, no original Assets.car/fonts/branding,
// and no third-party splash. Batch/move/merge are simply included.
// iOS 15-27, arm64. Safe-start: no UIKit in the constructor; the floating
// button is installed only after the host app becomes active.
// Host MUST declare NSPhotoLibraryUsageDescription (+ Add) in Info.plist.

typedef long NSInteger;
typedef unsigned long NSUInteger;
typedef double CGFloat;
typedef signed char BOOL;
typedef unsigned int uint32_t;
#define YES ((BOOL)1)
#define NO ((BOOL)0)
#ifndef nil
#define nil ((id)0)
#endif
#define KKP_LONG_MAX 9223372036854775807L

typedef struct { CGFloat x, y; } CGPoint;
typedef struct { CGFloat width, height; } CGSize;
typedef struct { CGPoint origin; CGSize size; } CGRect;
typedef struct { CGFloat top, left, bottom, right; } UIEdgeInsets;
typedef struct { NSUInteger location, length; } NSRange;
typedef struct CGColor *CGColorRef;
static inline CGRect KKPRect(CGFloat x, CGFloat y, CGFloat w, CGFloat h) {
    CGRect r; r.origin.x = x; r.origin.y = y; r.size.width = w; r.size.height = h; return r;
}
static inline CGSize KKPSize(CGFloat w, CGFloat h) { CGSize s; s.width = w; s.height = h; return s; }

extern void NSLog(id format, ...);
extern id NSClassFromString(id name);
typedef void *dispatch_queue_t;
typedef long dispatch_time_t;
extern char _dispatch_main_q;
#define dispatch_get_main_queue() ((dispatch_queue_t)&_dispatch_main_q)
extern dispatch_queue_t dispatch_get_global_queue(long priority, unsigned long flags);
extern void dispatch_async(dispatch_queue_t q, void (^block)(void));
extern dispatch_time_t dispatch_time(dispatch_time_t when, long long delta);
extern void dispatch_after(dispatch_time_t when, dispatch_queue_t q, void (^block)(void));

// ---------------- Foundation (minimal declarations, no SDK needed) ----------------
@class NSString, NSArray, NSMutableArray, NSDictionary, NSError, NSURL, NSIndexPath, UIColor, UIImage, UIView, UIViewController;

@interface NSObject
+ (id)alloc;
+ (id)new;
- (id)init;
- (id)copy;
- (id)mutableCopy;
- (id)description;
- (BOOL)isEqual:(id)o;
- (NSUInteger)hash;
- (id)class;
- (BOOL)respondsToSelector:(SEL)s;
- (BOOL)isKindOfClass:(id)cls;
- (id)performSelector:(SEL)s;
@end

@interface NSString : NSObject
+ (id)stringWithFormat:(id)fmt, ...;
+ (id)stringWithUTF8String:(const char *)s;
- (const char *)UTF8String;
- (NSUInteger)length;
- (BOOL)isEqualToString:(id)s;
- (BOOL)hasSuffix:(id)s;
@end

@interface NSNumber : NSObject
+ (id)numberWithInteger:(NSInteger)v;
+ (id)numberWithBool:(BOOL)v;
- (NSInteger)integerValue;
- (BOOL)boolValue;
- (double)doubleValue;
@end

typedef struct { unsigned long state; __unsafe_unretained id *itemsPtr; unsigned long *mutationsPtr; unsigned long extra[5]; } NSFastEnumerationState;
@protocol NSFastEnumeration
- (NSUInteger)countByEnumeratingWithState:(NSFastEnumerationState *)state objects:(__unsafe_unretained id *)buffer count:(NSUInteger)len;
@end
@interface NSArray : NSObject <NSFastEnumeration>
+ (id)array;
+ (id)arrayWithObject:(id)o;
+ (id)arrayWithObjects:(id)first, ...;
- (NSUInteger)count;
- (id)objectAtIndex:(NSUInteger)i;
- (id)firstObject;
- (id)lastObject;
- (BOOL)containsObject:(id)o;
@end

@interface NSMutableArray : NSArray
+ (id)array;
- (void)addObject:(id)o;
- (void)removeObject:(id)o;
- (void)removeAllObjects;
- (void)replaceObjectAtIndex:(NSUInteger)i withObject:(id)o;
@end

@interface NSDictionary : NSObject
- (id)objectForKey:(id)k;
@end

@interface NSException : NSObject
- (id)name;
- (id)reason;
@end
@interface NSError : NSObject
- (id)localizedDescription;
@end

@interface NSURL : NSObject
+ (id)URLWithString:(id)s;
@end

@interface NSIndexPath : NSObject
@property (nonatomic, readonly) NSInteger item;
@property (nonatomic, readonly) NSInteger section;
+ (id)indexPathForItem:(NSInteger)item inSection:(NSInteger)section;
@end

@interface NSPredicate : NSObject
+ (id)predicateWithFormat:(id)fmt, ...;
@end

@interface NSSortDescriptor : NSObject
+ (id)sortDescriptorWithKey:(id)key ascending:(BOOL)asc;
@end

@interface NSBundle : NSObject
+ (id)mainBundle;
- (id)infoDictionary;
- (id)bundlePath;
@end
@interface NSNotificationCenter : NSObject
+ (id)defaultCenter;
- (id)addObserverForName:(id)name object:(id)obj queue:(id)queue usingBlock:(void (^)(id note))block;
@end

// ---------------- UIKit (minimal declarations) ----------------
@interface CALayer : NSObject
@property (nonatomic) CGFloat cornerRadius;
@property (nonatomic) BOOL masksToBounds;
@property (nonatomic) CGFloat borderWidth;
@property (nonatomic) CGColorRef borderColor;
@end

@interface UIColor : NSObject
+ (id)blackColor;
+ (id)whiteColor;
+ (id)clearColor;
+ (id)colorWithRed:(CGFloat)r green:(CGFloat)g blue:(CGFloat)b alpha:(CGFloat)a;
- (CGColorRef)CGColor;
@end

@interface UIFont : NSObject
+ (id)systemFontOfSize:(CGFloat)s;
+ (id)systemFontOfSize:(CGFloat)s weight:(CGFloat)w;
+ (id)boldSystemFontOfSize:(CGFloat)s;
@end

@interface UIImageSymbolConfiguration : NSObject
+ (id)configurationWithPointSize:(CGFloat)size weight:(CGFloat)weight;
@end
@interface UIImage : NSObject
+ (id)systemImageNamed:(id)name;
- (id)imageWithRenderingMode:(NSInteger)mode;
@end

@interface UIGestureRecognizer : NSObject
- (id)initWithTarget:(id)t action:(SEL)a;
@property (nonatomic, strong) UIView *view;
@end
@interface UIPanGestureRecognizer : UIGestureRecognizer
- (CGPoint)translationInView:(id)v;
- (void)setTranslation:(CGPoint)p inView:(id)v;
@end
@interface UITapGestureRecognizer : UIGestureRecognizer
@end

@interface UIView : NSObject
- (id)initWithFrame:(CGRect)f;
@property (nonatomic) CGRect frame;
@property (nonatomic) CGRect bounds;
@property (nonatomic) CGPoint center;
@property (nonatomic, strong) UIColor *backgroundColor;
@property (nonatomic) CGFloat alpha;
@property (nonatomic, getter=isHidden) BOOL hidden;
@property (nonatomic) BOOL clipsToBounds;
@property (nonatomic, getter=isUserInteractionEnabled) BOOL userInteractionEnabled;
@property (nonatomic) NSInteger tag;
@property (nonatomic, readonly) CALayer *layer;
@property (nonatomic, readonly) UIView *superview;
@property (nonatomic, readonly) NSArray *subviews;
@property (nonatomic, strong) UIColor *tintColor;
- (void)addSubview:(id)v;
- (void)removeFromSuperview;
- (void)addGestureRecognizer:(id)g;
- (void)bringSubviewToFront:(id)v;
- (void)setNeedsLayout;
- (void)layoutSubviews;
- (void)layoutIfNeeded;
- (id)hitTest:(CGPoint)point withEvent:(id)event;
@property (nonatomic, readonly) id window;
+ (void)animateWithDuration:(double)d animations:(void (^)(void))animations;
@end

@interface UILabel : UIView
@property (nonatomic, strong) NSString *text;
@property (nonatomic, strong) UIColor *textColor;
@property (nonatomic, strong) UIFont *font;
@property (nonatomic) NSInteger textAlignment; // 0 left, 1 center, 2 right
@property (nonatomic) NSInteger numberOfLines;
@end

@interface UIImageView : UIView
@property (nonatomic, strong) UIImage *image;
@property (nonatomic, strong) id preferredSymbolConfiguration;
@property (nonatomic) NSInteger contentMode; // 2 = aspect fill, 1 = aspect fit
- (id)initWithImage:(id)img;
@end

@interface UIButton : UIView
+ (id)buttonWithType:(NSInteger)t;
- (void)setTitle:(id)title forState:(NSUInteger)state;
- (void)setTitleColor:(id)color forState:(NSUInteger)state;
- (void)setImage:(id)img forState:(NSUInteger)state;
- (void)setPreferredSymbolConfiguration:(id)cfg forImageInState:(NSUInteger)state;
@property (nonatomic, readonly) UILabel *titleLabel;
@property (nonatomic, readonly) UIImageView *imageView;
- (void)addTarget:(id)t action:(SEL)a forControlEvents:(NSUInteger)e;
@end

@interface UIScrollView : UIView
@property (nonatomic) CGSize contentSize;
@property (nonatomic) CGPoint contentOffset;
@property (nonatomic) BOOL showsVerticalScrollIndicator;
@property (nonatomic) UIEdgeInsets contentInset;
@end

@interface UITextField : UIView
@property (nonatomic, strong) NSString *text;
@property (nonatomic, strong) NSString *placeholder;
@property (nonatomic, strong) UIColor *textColor;
@property (nonatomic, strong) UIFont *font;
@property (nonatomic) NSInteger borderStyle;
@property (nonatomic, strong) UIView *leftView;
@property (nonatomic) NSInteger leftViewMode;
- (BOOL)becomeFirstResponder;
- (BOOL)resignFirstResponder;
@end

@interface UIViewController : NSObject
@property (nonatomic, strong) UIView *view;
@property (nonatomic, strong) NSString *title;
@property (nonatomic, readonly) UIViewController *presentedViewController;
@property (nonatomic, readonly) UIViewController *presentingViewController;
@property (nonatomic, readonly) id navigationController;
@property (nonatomic) NSInteger modalPresentationStyle; // 0 full screen
@property (nonatomic, readonly) id popoverPresentationController;
- (void)viewDidLoad;
- (void)viewWillAppear:(BOOL)animated;
- (void)viewDidLayoutSubviews;
- (void)presentViewController:(id)vc animated:(BOOL)a completion:(void (^)(void))c;
- (void)dismissViewControllerAnimated:(BOOL)a completion:(void (^)(void))c;
@end

@interface UINavigationController : UIViewController
- (id)initWithRootViewController:(id)vc;
@property (nonatomic, readonly) id navigationBar;
@property (nonatomic, readonly) NSArray *viewControllers;
- (void)pushViewController:(id)vc animated:(BOOL)a;
- (id)popViewControllerAnimated:(BOOL)a;
- (void)setNavigationBarHidden:(BOOL)hidden animated:(BOOL)a;
@end
@interface UINavigationBar : UIView
@property (nonatomic, getter=isHidden) BOOL hidden;
@end

@protocol UICollectionViewDataSource
- (NSInteger)collectionView:(id)cv numberOfItemsInSection:(NSInteger)s;
- (id)collectionView:(id)cv cellForItemAtIndexPath:(id)ip;
@end
@protocol UICollectionViewDelegate
- (void)collectionView:(id)cv didSelectItemAtIndexPath:(id)ip;
@end

@interface UICollectionViewLayout : NSObject
@end
@interface UICollectionViewFlowLayout : UICollectionViewLayout
@property (nonatomic) CGSize itemSize;
@property (nonatomic) CGFloat minimumInteritemSpacing;
@property (nonatomic) CGFloat minimumLineSpacing;
@property (nonatomic) UIEdgeInsets sectionInset;
@end

@interface UICollectionViewCell : UIView
@property (nonatomic, readonly) UIView *contentView;
@end

@interface UICollectionView : UIScrollView
- (id)initWithFrame:(CGRect)f collectionViewLayout:(id)layout;
@property (nonatomic, assign) id dataSource;
@property (nonatomic, assign) id delegate;
- (void)registerClass:(id)cls forCellWithReuseIdentifier:(id)rid;
- (id)dequeueReusableCellWithReuseIdentifier:(id)rid forIndexPath:(id)ip;
- (void)reloadData;
@end

@interface UIAlertAction : NSObject
+ (id)actionWithTitle:(id)t style:(NSInteger)s handler:(void (^)(id action))h;
@end
@interface UIPopoverPresentationController : NSObject
@property (nonatomic, strong) UIView *sourceView;
@property (nonatomic) CGRect sourceRect;
@end
@interface UIAlertController : UIViewController
+ (id)alertControllerWithTitle:(id)t message:(id)m preferredStyle:(NSInteger)s;
- (void)addAction:(id)a;
@end

@interface UIWindow : UIView
@property (nonatomic, strong) UIViewController *rootViewController;
@property (nonatomic, readonly) BOOL isKeyWindow;
@property (nonatomic) CGFloat windowLevel;
@property (nonatomic, strong) id windowScene;
- (id)initWithWindowScene:(id)scene;
- (void)makeKeyAndVisible;
@end
@interface UIWindowScene : NSObject
@property (nonatomic, readonly) NSArray *windows;
@property (nonatomic, readonly) NSInteger activationState; // 0 = foreground active
@end
@interface UIApplication : NSObject
+ (id)sharedApplication;
@property (nonatomic, readonly) NSArray *connectedScenes;
@property (nonatomic, readonly) NSArray *windows;
@property (nonatomic, readonly) NSInteger applicationState; // 0 = active
- (void)openURL:(id)url options:(id)options completionHandler:(void (^)(BOOL success))done;
@end
@interface UIScreen : NSObject
+ (id)mainScreen;
@property (nonatomic, readonly) CGRect bounds;
@property (nonatomic, readonly) CGFloat scale;
@end

// ---------------- PhotoKit (minimal declarations) ----------------
@interface PHObject : NSObject
@property (nonatomic, readonly) NSString *localIdentifier;
@end
@interface PHFetchOptions : NSObject
@property (nonatomic, strong) id predicate;
@property (nonatomic, strong) NSArray *sortDescriptors;
@property (nonatomic) NSUInteger fetchLimit;
@end
@interface PHFetchResult : NSObject
@property (nonatomic, readonly) NSUInteger count;
@property (nonatomic, readonly) id firstObject;
- (id)objectAtIndex:(NSUInteger)i;
@end
@interface PHAsset : PHObject
@property (nonatomic, readonly) NSInteger mediaType; // 1 image, 2 video
@property (nonatomic, readonly) double duration;
@property (nonatomic, readonly) BOOL isFavorite;
+ (id)fetchAssetsWithOptions:(id)options;
+ (id)fetchAssetsInAssetCollection:(id)collection options:(id)options;
@end
@interface PHCollection : PHObject
@property (nonatomic, readonly) NSString *localizedTitle;
@end
@interface PHAssetCollection : PHCollection
+ (id)fetchAssetCollectionsWithType:(NSInteger)type subtype:(NSInteger)subtype options:(id)options;
@end
@interface PHCollectionList : PHCollection
+ (id)fetchCollectionListsWithType:(NSInteger)type subtype:(NSInteger)subtype options:(id)options;
+ (id)fetchCollectionsInCollectionList:(id)list options:(id)options;
@end
@interface PHPhotoLibrary : NSObject
+ (id)sharedPhotoLibrary;
+ (NSInteger)authorizationStatusForAccessLevel:(NSInteger)level;
+ (void)requestAuthorizationForAccessLevel:(NSInteger)level handler:(void (^)(NSInteger status))h;
- (void)performChanges:(void (^)(void))changes completionHandler:(void (^)(BOOL success, NSError *error))done;
@end
@interface PHAssetCollectionChangeRequest : NSObject
+ (id)creationRequestForAssetCollectionWithTitle:(id)title;
+ (void)deleteAssetCollections:(id)collections;
@end
@interface PHCollectionListChangeRequest : NSObject
+ (id)creationRequestForCollectionListWithTitle:(id)title;
@end
@interface PHImageManager : NSObject
+ (id)defaultManager;
- (int)requestImageForAsset:(id)asset targetSize:(CGSize)size contentMode:(NSInteger)mode options:(id)options resultHandler:(void (^)(UIImage *result, NSDictionary *info))h;
@end


// ---------------- Extra declarations for KKPhotoUI features ----------------
extern id objc_msgSend(id self, SEL op, ...);
extern void *dlopen(const char *path, int mode);
@interface NSDate : NSObject
@end
@interface NSDateFormatter : NSObject
@property (nonatomic, strong) NSString *dateFormat;
- (id)stringFromDate:(id)date;
@end
@interface NSUserDefaults : NSObject
+ (id)standardUserDefaults;
- (BOOL)boolForKey:(id)k;
- (void)setBool:(BOOL)v forKey:(id)k;
@end
@interface NSMutableDictionary : NSDictionary
+ (id)dictionary;
- (void)setObject:(id)o forKey:(id)k;
@end
@interface NSString (KKPExtra)
- (id)lowercaseString;
- (BOOL)containsString:(id)s;
@end
@interface NSArray (KKPExtra)
- (BOOL)containsObject:(id)o;
@end
@interface UIActivityViewController : UIViewController
- (id)initWithActivityItems:(id)items applicationActivities:(id)acts;
@end
@interface PHAsset (KKPExtra)
@property (nonatomic, readonly) id creationDate;
@property (nonatomic, readonly) NSUInteger pixelWidth;
@property (nonatomic, readonly) NSUInteger pixelHeight;
@property (nonatomic, readonly) NSUInteger mediaSubtypes;
- (id)valueForKey:(id)k;
@end
@interface PHAssetChangeRequest : NSObject
+ (id)changeRequestForAsset:(id)asset;
+ (void)deleteAssets:(id)assets;
@property (nonatomic) BOOL favorite;
@end
@interface PHAssetCollectionChangeRequest (KKPExtra)
+ (id)changeRequestForAssetCollection:(id)col;
@property (nonatomic, strong) NSString *title;
- (void)addAssets:(id)assets;
- (void)removeAssets:(id)assets;
@end
@interface PHCollectionListChangeRequest (KKPExtra)
+ (id)changeRequestForCollectionList:(id)list;
+ (void)deleteCollectionLists:(id)lists;
@property (nonatomic, strong) NSString *title;
- (void)addChildCollections:(id)cols;
- (void)removeChildCollections:(id)cols;
@end
@interface PHImageManager (KKPExtra)
- (int)requestAVAssetForVideo:(id)asset options:(id)options resultHandler:(void (^)(id avAsset, id audioMix, NSDictionary *info))h;
@end
@interface UIViewController (KKPExtra)
- (void)viewWillDisappear:(BOOL)a;
@end

// ---------------- Helpers ----------------
static UIColor *KKPColor(CGFloat r, CGFloat g, CGFloat b) {
    return [UIColor colorWithRed:r/255.0 green:g/255.0 blue:b/255.0 alpha:1.0];
}
static UIColor *KKPCard(void)   { return KKPColor(28, 28, 30); }
static UIColor *KKPGreen(void)  { return KKPColor(198, 241, 109); }
static UIColor *KKPCount(void)  { return KKPColor(168, 224, 99); }
static UIColor *KKPMuted(void)  { return KKPColor(142, 142, 147); }
static UIColor *KKPOrange(void) { return KKPColor(255, 159, 104); }

static UILabel *KKPLabel(NSString *text, CGFloat size, CGFloat weight, UIColor *color, CGRect frame) {
    UILabel *l = [[UILabel alloc] initWithFrame:frame];
    l.text = text;
    l.font = [UIFont systemFontOfSize:size weight:weight];
    l.textColor = color;
    l.numberOfLines = 1;
    return l;
}
static UIView *KKPCardView(CGRect frame) {
    UIView *v = [[UIView alloc] initWithFrame:frame];
    v.backgroundColor = KKPCard();
    v.layer.cornerRadius = 24;
    v.clipsToBounds = YES;
    return v;
}
static UIImageView *KKPIcon(NSString *name, UIColor *tint, CGRect frame) {
    UIImageView *iv = [[UIImageView alloc] initWithFrame:frame];
    UIImage *img = [UIImage systemImageNamed:name];
    iv.image = [img imageWithRenderingMode:2];
    iv.tintColor = tint;
    iv.preferredSymbolConfiguration =
        [UIImageSymbolConfiguration configurationWithPointSize:frame.size.height * 0.8 weight:0.3];
    iv.contentMode = 1;
    return iv;
}
static UIButton *KKPButton(CGRect frame, id target, SEL action) {
    UIButton *b = [UIButton buttonWithType:0];
    b.frame = frame;
    [b addTarget:target action:action forControlEvents:64]; // touchUpInside
    return b;
}
static NSString *KKPCountText(NSUInteger n) {
    return [NSString stringWithFormat:@"%lu", (unsigned long)n];
}


// ---------------- Shared UI helpers ----------------
static void KKPAlert(UIViewController *vc, NSString *title, NSString *msg) {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:title message:msg preferredStyle:1];
    [a addAction:[UIAlertAction actionWithTitle:@"OK" style:0 handler:nil]];
    [vc presentViewController:a animated:YES completion:nil];
}
static void KKPError(UIViewController *vc, NSError *error) {
    if (error) KKPAlert(vc, @"Error", [error localizedDescription]);
}
static void KKPPresentSheet(UIViewController *vc, UIAlertController *sheet) {
    id pop = [sheet popoverPresentationController];
    if (pop) { [pop setSourceView:[vc view]]; [pop setSourceRect:KKPRect([vc view].bounds.size.width - 80, 60, 44, 44)]; }
    [vc presentViewController:sheet animated:YES completion:nil];
}
static NSString *KKPDurationText(double d) {
    int s = (int)d; return [NSString stringWithFormat:@"%d:%02d", s / 60, s % 60];
}
static NSString *KKPFilename(PHAsset *asset) {
    @try { id v = [asset valueForKey:@"filename"]; if (v) return v; } @catch (NSException *e) {}
    return nil;
}
static NSString *KKPBadgeText(PHAsset *asset) {
    if ([asset mediaType] == 2) return KKPDurationText([asset duration]);
    if (([asset mediaSubtypes] & 8) != 0) return @"LIVE";
    NSString *fn = KKPFilename(asset);
    if (fn && [[fn lowercaseString] hasSuffix:@".gif"]) return @"GIF";
    return @"";
}
static UIButton *KKPHeaderButton(UIViewController *vc, NSString *icon, CGFloat x, SEL action) {
    UIButton *b = KKPButton(KKPRect(x, 50, 44, 44), vc, action);
    [b setImage:[[UIImage systemImageNamed:icon] imageWithRenderingMode:2] forState:0];
    b.tintColor = [UIColor whiteColor];
    return b;
}
static void KKPShareItems(UIViewController *vc, NSArray *items) {
    if (!items || [items count] == 0) return;
    UIActivityViewController *share = [[UIActivityViewController alloc] initWithActivityItems:items applicationActivities:nil];
    id pop = [share popoverPresentationController];
    if (pop) { [pop setSourceView:[vc view]]; [pop setSourceRect:KKPRect([vc view].bounds.size.width/2, 200, 44, 44)]; }
    [vc presentViewController:share animated:YES completion:nil];
}
// Text-input popup (rename / new album / new folder), clean-room version.
@interface KKPTextInput : NSObject
@property (nonatomic, strong) UIView *dim;
@property (nonatomic, strong) UITextField *field;
@property (nonatomic, copy) void (^onSave)(NSString *name);
- (void)showIn:(UIViewController *)vc title:(NSString *)title placeholder:(NSString *)ph initial:(NSString *)initial;
@end
@implementation KKPTextInput
- (void)showIn:(UIViewController *)vc title:(NSString *)title placeholder:(NSString *)ph initial:(NSString *)initial {
    CGFloat w = [vc view].bounds.size.width, h = [vc view].bounds.size.height;
    UIView *dim = [[UIView alloc] initWithFrame:[vc view].bounds];
    dim.backgroundColor = [UIColor colorWithRed:0 green:0 blue:0 alpha:0.55];
    [dim addSubview:KKPButton(dim.bounds, self, @selector(dismiss))];
    CGFloat sheetY = h - 770; if (sheetY < 70) sheetY = 70;
    UIView *sheet = [[UIView alloc] initWithFrame:KKPRect(0, sheetY, w, 430)];
    sheet.backgroundColor = KKPColor(24, 24, 27); sheet.layer.cornerRadius = 28;
    [dim addSubview:sheet];
    [sheet addSubview:KKPLabel(title, 28, 0.4, [UIColor whiteColor], KKPRect(22, 22, w - 100, 38))];
    UIButton *x = KKPButton(KKPRect(w - 62, 20, 44, 44), self, @selector(dismiss));
    [x setImage:[[UIImage systemImageNamed:@"xmark"] imageWithRenderingMode:2] forState:0];
    x.tintColor = KKPMuted(); [sheet addSubview:x];
    _field = [[UITextField alloc] initWithFrame:KKPRect(20, 84, w - 40, 66)];
    _field.backgroundColor = [UIColor blackColor]; _field.layer.cornerRadius = 18;
    _field.textColor = [UIColor whiteColor]; _field.font = [UIFont systemFontOfSize:19 weight:0];
    _field.placeholder = ph; _field.text = initial ? initial : @"";
    _field.leftView = [[UIView alloc] initWithFrame:KKPRect(0, 0, 18, 10)]; _field.leftViewMode = 3;
    [sheet addSubview:_field];
    UIButton *save = KKPButton(KKPRect(w/2 - 95, 176, 190, 58), self, @selector(save));
    save.backgroundColor = KKPGreen(); save.layer.cornerRadius = 29;
    [save setTitle:@"Save" forState:0]; [save setTitleColor:[UIColor blackColor] forState:0];
    save.titleLabel.font = [UIFont systemFontOfSize:19 weight:0.3];
    [sheet addSubview:save];
    self.dim = dim; [[vc view] addSubview:dim]; [_field becomeFirstResponder];
}
- (void)dismiss { [_field resignFirstResponder]; [self.dim removeFromSuperview]; self.dim = nil; }
- (void)save { NSString *n = _field.text; if (!n || [n length] == 0) return; [self dismiss]; if (self.onSave) self.onSave(n); }
@end
static KKPTextInput *KKPSharedInput(void) { static KKPTextInput *i = nil; if (!i) i = [[KKPTextInput alloc] init]; return i; }

// ---------------- Album model + data helpers ----------------
@interface KKPAlbumItem : NSObject
@property (nonatomic, strong) PHAssetCollection *collection;
@property (nonatomic, strong) NSString *title;
@property (nonatomic) NSUInteger count;
@property (nonatomic, strong) PHAsset *cover;
@end
@implementation KKPAlbumItem
@end
static PHFetchOptions *KKPOptions(BOOL favoritesOnly) {
    PHFetchOptions *o = [[PHFetchOptions alloc] init];
    o.sortDescriptors = [NSArray arrayWithObject:[NSSortDescriptor sortDescriptorWithKey:@"creationDate" ascending:NO]];
    if (favoritesOnly) o.predicate = [NSPredicate predicateWithFormat:@"favorite == YES"];
    return o;
}
static NSMutableArray *KKPFetchAlbums(void) {
    NSMutableArray *albums = [NSMutableArray array];
    PHFetchResult *cols = [PHAssetCollection fetchAssetCollectionsWithType:1 subtype:KKP_LONG_MAX options:nil];
    for (NSUInteger i = 0; i < [cols count]; i++) {
        PHAssetCollection *col = [cols objectAtIndex:i];
        PHFetchResult *assets = [PHAsset fetchAssetsInAssetCollection:col options:KKPOptions(NO)];
        KKPAlbumItem *item = [[KKPAlbumItem alloc] init];
        item.collection = col;
        item.title = [col localizedTitle] ? [col localizedTitle] : @"Album";
        item.count = [assets count]; item.cover = [assets firstObject];
        [albums addObject:item];
    }
    return albums;
}
static NSMutableArray *KKPFetchFolders(void) {
    NSMutableArray *folders = [NSMutableArray array];
    PHFetchResult *fl = [PHCollectionList fetchCollectionListsWithType:2 subtype:KKP_LONG_MAX options:nil];
    for (NSUInteger i = 0; i < [fl count]; i++) [folders addObject:[fl objectAtIndex:i]];
    return folders;
}
static void KKPLoadCover(PHAsset *asset, UIImageView *iv, CGFloat side) {
    if (!asset || !iv) return;
    CGFloat scale = [[UIScreen mainScreen] scale];
    [[PHImageManager defaultManager] requestImageForAsset:asset targetSize:KKPSize(side*scale, side*scale)
        contentMode:1 options:nil resultHandler:^(UIImage *result, NSDictionary *info) {
            if (result) dispatch_async(dispatch_get_main_queue(), ^{ iv.image = result; });
        }];
}
static void KKPPerform(UIViewController *vc, void (^changes)(void), void (^done)(void)) {
    [[PHPhotoLibrary sharedPhotoLibrary] performChanges:changes completionHandler:^(BOOL ok, NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (ok) { if (done) done(); } else KKPError(vc, error);
        });
    }];
}

// ---------------- Photo cell ----------------
@interface KKPPhotoCell : UICollectionViewCell
@property (nonatomic, strong) UIImageView *imageView;
@property (nonatomic, strong) UILabel *badgeLabel;
@property (nonatomic, strong) UIImageView *checkView;
@end
@implementation KKPPhotoCell
- (id)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = KKPCard();
        _imageView = [[UIImageView alloc] initWithFrame:self.contentView.bounds];
        _imageView.contentMode = 2; _imageView.clipsToBounds = YES;
        [self.contentView addSubview:_imageView];
        _badgeLabel = KKPLabel(@"", 12, 0.3, [UIColor whiteColor], KKPRect(0, 0, 60, 18));
        _badgeLabel.textAlignment = 2; [self.contentView addSubview:_badgeLabel];
        _checkView = KKPIcon(@"checkmark.circle.fill", KKPGreen(), KKPRect(0, 0, 28, 28));
        _checkView.hidden = YES; [self.contentView addSubview:_checkView];
    }
    return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    _imageView.frame = self.contentView.bounds;
    CGRect b = self.contentView.bounds;
    _badgeLabel.frame = KKPRect(b.size.width - 66, b.size.height - 22, 60, 18);
    _checkView.frame = KKPRect(b.size.width - 34, 6, 28, 28);
}
@end
static void KKPConfigureCell(KKPPhotoCell *cell, PHAsset *asset, NSInteger idx, BOOL selected) {
    cell.tag = idx; cell.imageView.image = nil;
    cell.badgeLabel.text = KKPBadgeText(asset);
    cell.checkView.hidden = !selected;
    CGFloat side = cell.bounds.size.width; if (side < 100) side = 120;
    CGFloat scale = [[UIScreen mainScreen] scale];
    [[PHImageManager defaultManager] requestImageForAsset:asset targetSize:KKPSize(side*scale, side*scale)
        contentMode:1 options:nil resultHandler:^(UIImage *result, NSDictionary *info) {
            if (result && cell.tag == idx)
                dispatch_async(dispatch_get_main_queue(), ^{ if (cell.tag == idx) cell.imageView.image = result; });
        }];
}

// ---------------- Asset detail ----------------
@interface KKPAssetDetailViewController : UIViewController
@property (nonatomic, strong) PHFetchResult *assets;
@property (nonatomic) NSInteger index;
@property (nonatomic, strong) UIImageView *imageView;
@property (nonatomic, strong) UIButton *favButton;
@property (nonatomic, strong) UIButton *playButton;
@property (nonatomic, copy) void (^onChanged)(void);
- (PHAsset *)asset;
@end
@implementation KKPAssetDetailViewController
- (PHAsset *)asset {
    if (!self.assets || self.index < 0 || self.index >= (NSInteger)[self.assets count]) return nil;
    return [self.assets objectAtIndex:(NSUInteger)self.index];
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor blackColor];
    CGFloat w = self.view.bounds.size.width, h = self.view.bounds.size.height;
    _imageView = [[UIImageView alloc] initWithFrame:self.view.bounds];
    _imageView.contentMode = 1; [self.view addSubview:_imageView];
    [self.view addSubview:KKPHeaderButton(self, @"xmark.circle.fill", 16, @selector(closeTapped))];
    _playButton = KKPButton(KKPRect(w/2 - 40, h/2 - 40, 80, 80), self, @selector(playTapped));
    [_playButton setImage:[[UIImage systemImageNamed:@"play.circle.fill"] imageWithRenderingMode:2] forState:0];
    [_playButton setPreferredSymbolConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:72 weight:0.3] forImageInState:0];
    _playButton.tintColor = [UIColor whiteColor]; [self.view addSubview:_playButton];
    // prev / next
    UIButton *prev = KKPButton(KKPRect(8, h/2 - 30, 48, 60), self, @selector(prevTapped));
    [prev setImage:[[UIImage systemImageNamed:@"chevron.left"] imageWithRenderingMode:2] forState:0];
    prev.tintColor = [UIColor whiteColor]; [self.view addSubview:prev];
    UIButton *next = KKPButton(KKPRect(w - 56, h/2 - 30, 48, 60), self, @selector(nextTapped));
    [next setImage:[[UIImage systemImageNamed:@"chevron.right"] imageWithRenderingMode:2] forState:0];
    next.tintColor = [UIColor whiteColor]; [self.view addSubview:next];
    // bottom bar: favorite / share / info / delete
    UIView *bar = [[UIView alloc] initWithFrame:KKPRect(0, h - 104, w, 104)];
    bar.backgroundColor = KKPColor(18, 18, 20); [self.view addSubview:bar];
    NSArray *icons = [NSArray arrayWithObjects:@"heart", @"square.and.arrow.up", @"info.circle", @"trash", nil];
    SEL actions[4] = { @selector(favTapped), @selector(shareTapped), @selector(infoTapped), @selector(deleteTapped) };
    for (int i = 0; i < 4; i++) {
        UIButton *b = KKPButton(KKPRect(w * i / 4.0, 14, w / 4.0, 56), self, actions[i]);
        [b setImage:[[UIImage systemImageNamed:[icons objectAtIndex:i]] imageWithRenderingMode:2] forState:0];
        [b setPreferredSymbolConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:28 weight:0.3] forImageInState:0];
        b.tintColor = [UIColor whiteColor]; [bar addSubview:b];
        if (i == 0) _favButton = b;
    }
    [self refresh];
}
- (void)refresh {
    PHAsset *a = [self asset]; if (!a) return;
    self.playButton.hidden = ([a mediaType] != 2);
    [_favButton setImage:[[UIImage systemImageNamed:[a isFavorite] ? @"heart.fill" : @"heart"] imageWithRenderingMode:2] forState:0];
    _favButton.tintColor = [a isFavorite] ? KKPOrange() : [UIColor whiteColor];
    CGSize target = KKPSize(self.view.bounds.size.width * 2, self.view.bounds.size.height * 2);
    [[PHImageManager defaultManager] requestImageForAsset:a targetSize:target contentMode:0 options:nil
        resultHandler:^(UIImage *result, NSDictionary *info) {
            if (result) dispatch_async(dispatch_get_main_queue(), ^{ self.imageView.image = result; });
        }];
}
- (void)closeTapped { [self dismissViewControllerAnimated:YES completion:nil]; }
- (void)prevTapped { if (self.index > 0) { self.index--; [self refresh]; } }
- (void)nextTapped { if (self.index + 1 < (NSInteger)[self.assets count]) { self.index++; [self refresh]; } }
- (void)favTapped {
    PHAsset *a = [self asset]; BOOL target = ![a isFavorite];
    KKPPerform(self, ^{ [[PHAssetChangeRequest changeRequestForAsset:a] setFavorite:target]; },
               ^{ [self refresh]; if (self.onChanged) self.onChanged(); });
}
- (void)shareTapped {
    PHAsset *a = [self asset];
    if ([a mediaType] == 2) {
        [[PHImageManager defaultManager] requestAVAssetForVideo:a options:nil
            resultHandler:^(id avAsset, id audioMix, NSDictionary *info) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    id url = nil; @try { url = [avAsset valueForKey:@"URL"]; } @catch (NSException *e) {}
                    if (url) KKPShareItems(self, [NSArray arrayWithObject:url]);
                    else KKPAlert(self, @"Share", @"This video cannot be shared directly.");
                });
            }];
        return;
    }
    CGSize target = KKPSize(self.view.bounds.size.width * 2, self.view.bounds.size.height * 2);
    [[PHImageManager defaultManager] requestImageForAsset:a targetSize:target contentMode:0 options:nil
        resultHandler:^(UIImage *result, NSDictionary *info) {
            dispatch_async(dispatch_get_main_queue(), ^{
                if (result) KKPShareItems(self, [NSArray arrayWithObject:result]);
            });
        }];
}
- (void)infoTapped {
    PHAsset *a = [self asset];
    NSDateFormatter *fmt = [[NSDateFormatter alloc] init]; fmt.dateFormat = @"yyyy-MM-dd HH:mm";
    NSString *type = [a mediaType] == 2 ? @"Video" : (([a mediaSubtypes] & 8) ? @"Live Photo" : @"Photo");
    NSString *fn = KKPFilename(a);
    NSString *msg = [NSString stringWithFormat:@"Type: %@\nDate: %@\nDimensions: %lu x %lu%@%@%@",
        type, [a creationDate] ? [fmt stringFromDate:[a creationDate]] : @"-",
        (unsigned long)[a pixelWidth], (unsigned long)[a pixelHeight],
        [a mediaType] == 2 ? [NSString stringWithFormat:@"\nDuration: %@", KKPDurationText([a duration])] : @"",
        fn ? [NSString stringWithFormat:@"\nFile: %@", fn] : @"",
        [a isFavorite] ? @"\nFavorite: Yes" : @""];
    KKPAlert(self, @"Info", msg);
}
- (void)deleteTapped {
    PHAsset *a = [self asset];
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"Delete this item?"
        message:nil preferredStyle:0];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Delete" style:2 handler:^(id act) {
        KKPPerform(self, ^{ [PHAssetChangeRequest deleteAssets:[NSArray arrayWithObject:a]]; }, ^{
            if (self.onChanged) self.onChanged();
            [self dismissViewControllerAnimated:YES completion:nil];
        });
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Cancel" style:1 handler:nil]];
    KKPPresentSheet(self, sheet);
}
- (void)playTapped {
    PHAsset *a = [self asset]; if (!a || [a mediaType] != 2) return;
    // AVKit/AVFoundation are loaded dynamically so the dylib only links
    // system frameworks that are always present in the host.
    dlopen("/System/Library/Frameworks/AVFoundation.framework/AVFoundation", 1);
    dlopen("/System/Library/Frameworks/AVKit.framework/AVKit", 1);
    [[PHImageManager defaultManager] requestAVAssetForVideo:a options:nil
        resultHandler:^(id avAsset, id audioMix, NSDictionary *info) {
            dispatch_async(dispatch_get_main_queue(), ^{
                @try {
                    id itemCls = NSClassFromString(@"AVPlayerItem");
                    id playerCls = NSClassFromString(@"AVPlayer");
                    id vcCls = NSClassFromString(@"AVPlayerViewController");
                    if (!avAsset || !itemCls || !playerCls || !vcCls) {
                        KKPAlert(self, @"Video", @"Video playback is not available in this app."); return;
                    }
                    id item = objc_msgSend(itemCls, @selector(playerItemWithAsset:), avAsset);
                    id player = objc_msgSend(playerCls, @selector(playerWithPlayerItem:), item);
                    id vc = [[vcCls alloc] init];
                    objc_msgSend(vc, @selector(setPlayer:), player);
                    [self presentViewController:vc animated:YES completion:^{
                        objc_msgSend(player, @selector(play));
                    }];
                } @catch (NSException *e) { KKPAlert(self, @"Video", [e reason]); }
            });
        }];
}
@end

// ---------------- Generic list picker (album / folder) ----------------
@interface KKPPickerViewController : UIViewController
@property (nonatomic, strong) NSString *pickerTitle;
@property (nonatomic, strong) NSMutableArray *rows; // NSString titles
@property (nonatomic, copy) void (^onPick)(NSInteger index);
@property (nonatomic, strong) UIScrollView *scrollView;
@end
@implementation KKPPickerViewController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor blackColor];
    CGFloat w = self.view.bounds.size.width, h = self.view.bounds.size.height;
    [self.view addSubview:KKPHeaderButton(self, @"chevron.left", 12, @selector(backTapped))];
    [self.view addSubview:KKPLabel(self.pickerTitle, 26, 0.4, [UIColor whiteColor], KKPRect(58, 52, w - 74, 40))];
    _scrollView = [[UIScrollView alloc] initWithFrame:KKPRect(0, 104, w, h - 104)];
    _scrollView.showsVerticalScrollIndicator = NO; [self.view addSubview:_scrollView];
    CGFloat y = 8;
    for (NSUInteger i = 0; i < [self.rows count]; i++) {
        UIView *card = KKPCardView(KKPRect(16, y, w - 32, 62));
        [card addSubview:KKPLabel([self.rows objectAtIndex:i], 19, 0.23, [UIColor whiteColor], KKPRect(20, 17, w - 110, 30))];
        [card addSubview:KKPIcon(@"chevron.right", KKPMuted(), KKPRect(w - 32 - 38, 20, 20, 24))];
        UIButton *tap = KKPButton(card.bounds, self, @selector(rowTapped:)); tap.tag = (NSInteger)i;
        [card addSubview:tap]; [_scrollView addSubview:card]; y += 74;
    }
    if ([self.rows count] == 0) {
        UILabel *e = KKPLabel(@"Nothing here yet", 17, 0, KKPMuted(), KKPRect(0, 40, w, 26));
        e.textAlignment = 1; [_scrollView addSubview:e]; y = 90;
    }
    _scrollView.contentSize = KKPSize(w, y + 16);
}
- (void)backTapped { [[self navigationController] popViewControllerAnimated:YES]; }
- (void)rowTapped:(UIButton *)sender {
    [[self navigationController] popViewControllerAnimated:YES];
    if (self.onPick) self.onPick(sender.tag);
}
@end
static void KKPPickAlbum(UIViewController *from, NSString *title, PHAssetCollection *exclude,
                         void (^onPick)(KKPAlbumItem *item)) {
    NSMutableArray *albums = KKPFetchAlbums();
    NSMutableArray *rows = [NSMutableArray array]; NSMutableArray *kept = [NSMutableArray array];
    for (NSUInteger i = 0; i < [albums count]; i++) {
        KKPAlbumItem *it = [albums objectAtIndex:i];
        if (exclude && [[it.collection localIdentifier] isEqualToString:[exclude localIdentifier]]) continue;
        [kept addObject:it];
        [rows addObject:[NSString stringWithFormat:@"%@  (%lu)", it.title, (unsigned long)it.count]];
    }
    KKPPickerViewController *vc = [[KKPPickerViewController alloc] init];
    vc.pickerTitle = title; vc.rows = rows;
    vc.onPick = ^(NSInteger idx) { onPick([kept objectAtIndex:(NSUInteger)idx]); };
    [[from navigationController] pushViewController:vc animated:YES];
}
static void KKPPickFolder(UIViewController *from, NSString *title, void (^onPick)(PHCollectionList *folder)) {
    NSMutableArray *folders = KKPFetchFolders();
    NSMutableArray *rows = [NSMutableArray array];
    for (NSUInteger i = 0; i < [folders count]; i++) {
        PHCollectionList *f = [folders objectAtIndex:i];
        [rows addObject:[f localizedTitle] ? [f localizedTitle] : @"Folder"];
    }
    KKPPickerViewController *vc = [[KKPPickerViewController alloc] init];
    vc.pickerTitle = title; vc.rows = rows;
    vc.onPick = ^(NSInteger idx) { onPick([folders objectAtIndex:(NSUInteger)idx]); };
    [[from navigationController] pushViewController:vc animated:YES];
}

// ---------------- Add Photos picker (multi-select from all assets) ----------------
@interface KKPAddPhotosViewController : UIViewController <UICollectionViewDataSource, UICollectionViewDelegate>
@property (nonatomic, strong) PHFetchResult *assets;
@property (nonatomic, strong) NSMutableArray *selected;
@property (nonatomic, strong) UICollectionView *collectionView;
@property (nonatomic, strong) UILabel *countLabel;
@property (nonatomic, copy) void (^onAdd)(NSArray *assets);
@end
@implementation KKPAddPhotosViewController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor blackColor];
    CGFloat w = self.view.bounds.size.width, h = self.view.bounds.size.height;
    self.assets = [PHAsset fetchAssetsWithOptions:KKPOptions(NO)];
    self.selected = [NSMutableArray array];
    for (NSUInteger i = 0; i < [self.assets count]; i++) [self.selected addObject:[NSNumber numberWithBool:NO]];
    [self.view addSubview:KKPHeaderButton(self, @"chevron.left", 12, @selector(backTapped))];
    [self.view addSubview:KKPLabel(@"Add Photos", 28, 0.4, [UIColor whiteColor], KKPRect(58, 52, w - 190, 40))];
    UIButton *add = KKPButton(KKPRect(w - 116, 50, 100, 44), self, @selector(addTapped));
    add.backgroundColor = KKPGreen(); add.layer.cornerRadius = 22;
    [add setTitle:@"Add" forState:0]; [add setTitleColor:[UIColor blackColor] forState:0];
    add.titleLabel.font = [UIFont systemFontOfSize:18 weight:0.3]; [self.view addSubview:add];
    UICollectionViewFlowLayout *layout = [[UICollectionViewFlowLayout alloc] init];
    CGFloat side = (w - 4) / 3.0;
    layout.itemSize = KKPSize(side, side); layout.minimumInteritemSpacing = 2; layout.minimumLineSpacing = 2;
    _collectionView = [[UICollectionView alloc] initWithFrame:KKPRect(0, 104, w, h - 104 - 44) collectionViewLayout:layout];
    _collectionView.backgroundColor = [UIColor blackColor];
    _collectionView.dataSource = self; _collectionView.delegate = self;
    [_collectionView registerClass:[KKPPhotoCell class] forCellWithReuseIdentifier:@"cell"];
    [self.view addSubview:_collectionView];
    _countLabel = KKPLabel(@"0 selected", 16, 0, KKPMuted(), KKPRect(0, h - 40, w, 24));
    _countLabel.textAlignment = 1; [self.view addSubview:_countLabel];
}
- (void)backTapped { [[self navigationController] popViewControllerAnimated:YES]; }
- (NSInteger)collectionView:(id)cv numberOfItemsInSection:(NSInteger)s { return (NSInteger)[self.assets count]; }
- (id)collectionView:(id)cv cellForItemAtIndexPath:(id)ip {
    KKPPhotoCell *cell = [cv dequeueReusableCellWithReuseIdentifier:@"cell" forIndexPath:ip];
    NSInteger idx = [ip item];
    KKPConfigureCell(cell, [self.assets objectAtIndex:(NSUInteger)idx], idx,
                     [[self.selected objectAtIndex:(NSUInteger)idx] boolValue]);
    return cell;
}
- (void)collectionView:(id)cv didSelectItemAtIndexPath:(id)ip {
    NSInteger idx = [ip item];
    BOOL cur = [[self.selected objectAtIndex:(NSUInteger)idx] boolValue];
    [self.selected replaceObjectAtIndex:(NSUInteger)idx withObject:[NSNumber numberWithBool:!cur]];
    NSUInteger n = 0;
    for (NSUInteger i = 0; i < [self.selected count]; i++) if ([[self.selected objectAtIndex:i] boolValue]) n++;
    self.countLabel.text = [NSString stringWithFormat:@"%lu selected", (unsigned long)n];
    [self.collectionView reloadData];
}
- (void)addTapped {
    NSMutableArray *picked = [NSMutableArray array];
    for (NSUInteger i = 0; i < [self.selected count]; i++)
        if ([[self.selected objectAtIndex:i] boolValue]) [picked addObject:[self.assets objectAtIndex:i]];
    [[self navigationController] popViewControllerAnimated:YES];
    if ([picked count] > 0 && self.onAdd) self.onAdd(picked);
}
@end

// ---------------- Album / Recents / Favorites grid ----------------
@interface KKPGridViewController : UIViewController <UICollectionViewDataSource, UICollectionViewDelegate>
@property (nonatomic, strong) NSString *gridTitle;
@property (nonatomic, strong) PHAssetCollection *collection; // nil = Recents/Favorites
@property (nonatomic) BOOL favoritesOnly;
@property (nonatomic, strong) PHFetchResult *assets;
@property (nonatomic, strong) UICollectionView *collectionView;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UIView *bottomBar;
@property (nonatomic) BOOL didSetup;
@property (nonatomic, strong) UILabel *selectedLabel;
@property (nonatomic) NSInteger filter; // 0 all 1 photos 2 videos 3 favorites
@property (nonatomic) BOOL sortNewest;
@property (nonatomic) BOOL selecting;
@property (nonatomic, strong) NSMutableArray *selected;
@property (nonatomic, copy) void (^onChanged)(void);
- (void)reloadAssets;
@end
@implementation KKPGridViewController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor blackColor];
    self.sortNewest = YES; self.filter = 0;
    CGFloat w = self.view.bounds.size.width, h = self.view.bounds.size.height;
    [self.view addSubview:KKPHeaderButton(self, @"chevron.left", 12, @selector(backTapped))];
    _titleLabel = KKPLabel(self.gridTitle, 28, 0.4, [UIColor whiteColor], KKPRect(58, 52, w - 210, 40));
    [self.view addSubview:_titleLabel];
    [self.view addSubview:KKPHeaderButton(self, @"ellipsis.circle", w - 152, @selector(menuTapped))];
    UIButton *sel = KKPButton(KKPRect(w - 100, 50, 88, 44), self, @selector(selectTapped));
    sel.backgroundColor = KKPCard(); sel.layer.cornerRadius = 22;
    [sel setTitle:@"Select" forState:0]; [sel setTitleColor:[UIColor whiteColor] forState:0];
    sel.titleLabel.font = [UIFont systemFontOfSize:16 weight:0.23]; sel.tag = 9101;
    [self.view addSubview:sel];
    UICollectionViewFlowLayout *layout = [[UICollectionViewFlowLayout alloc] init];
    CGFloat side = (w - 4) / 3.0;
    layout.itemSize = KKPSize(side, side); layout.minimumInteritemSpacing = 2; layout.minimumLineSpacing = 2;
    _collectionView = [[UICollectionView alloc] initWithFrame:KKPRect(0, 104, w, h - 104) collectionViewLayout:layout];
    _collectionView.backgroundColor = [UIColor blackColor];
    _collectionView.dataSource = self; _collectionView.delegate = self;
    [_collectionView registerClass:[KKPPhotoCell class] forCellWithReuseIdentifier:@"cell"];
    [self.view addSubview:_collectionView];
    [self reloadAssets];
}
- (void)backTapped { [[self navigationController] popViewControllerAnimated:YES]; }
- (PHFetchOptions *)currentOptions {
    PHFetchOptions *o = [[PHFetchOptions alloc] init];
    o.sortDescriptors = [NSArray arrayWithObject:
        [NSSortDescriptor sortDescriptorWithKey:@"creationDate" ascending:!self.sortNewest]];
    NSMutableArray *parts = [NSMutableArray array];
    if (self.favoritesOnly || self.filter == 3) [parts addObject:@"favorite == YES"];
    if (self.filter == 1) [parts addObject:@"mediaType == 1"];
    if (self.filter == 2) [parts addObject:@"mediaType == 2"];
    if ([parts count] == 1) o.predicate = [NSPredicate predicateWithFormat:[parts objectAtIndex:0]];
    else if ([parts count] > 1)
        o.predicate = [NSPredicate predicateWithFormat:
            [NSString stringWithFormat:@"%@ AND %@", [parts objectAtIndex:0], [parts objectAtIndex:1]]];
    return o;
}
- (void)reloadAssets {
    if (self.collection) self.assets = [PHAsset fetchAssetsInAssetCollection:self.collection options:[self currentOptions]];
    else self.assets = [PHAsset fetchAssetsWithOptions:[self currentOptions]];
    self.selected = [NSMutableArray array];
    for (NSUInteger i = 0; i < [self.assets count]; i++) [self.selected addObject:[NSNumber numberWithBool:NO]];
    [self.collectionView reloadData];
    [self updateBottomBar];
    if (self.onChanged) self.onChanged();
}
- (NSInteger)collectionView:(id)cv numberOfItemsInSection:(NSInteger)s { return (NSInteger)[self.assets count]; }
- (id)collectionView:(id)cv cellForItemAtIndexPath:(id)ip {
    KKPPhotoCell *cell = [cv dequeueReusableCellWithReuseIdentifier:@"cell" forIndexPath:ip];
    NSInteger idx = [ip item];
    BOOL sel = self.selecting && idx < (NSInteger)[self.selected count] &&
               [[self.selected objectAtIndex:(NSUInteger)idx] boolValue];
    KKPConfigureCell(cell, [self.assets objectAtIndex:(NSUInteger)idx], idx, sel);
    return cell;
}
- (void)collectionView:(id)cv didSelectItemAtIndexPath:(id)ip {
    NSInteger idx = [ip item];
    if (self.selecting) {
        BOOL cur = [[self.selected objectAtIndex:(NSUInteger)idx] boolValue];
        [self.selected replaceObjectAtIndex:(NSUInteger)idx withObject:[NSNumber numberWithBool:!cur]];
        [self.collectionView reloadData]; [self updateBottomBar]; return;
    }
    KKPAssetDetailViewController *vc = [[KKPAssetDetailViewController alloc] init];
    vc.assets = self.assets; vc.index = idx; vc.modalPresentationStyle = 0;
    __block KKPGridViewController *weakSelf = self;
    vc.onChanged = ^{ [weakSelf reloadAssets]; };
    [self presentViewController:vc animated:YES completion:nil];
}
- (NSMutableArray *)selectedAssets {
    NSMutableArray *out = [NSMutableArray array];
    for (NSUInteger i = 0; i < [self.selected count] && i < [self.assets count]; i++)
        if ([[self.selected objectAtIndex:i] boolValue]) [out addObject:[self.assets objectAtIndex:i]];
    return out;
}
- (void)selectTapped {
    self.selecting = !self.selecting;
    for (id sub in [self.view subviews]) if ([sub tag] == 9101)
        [sub setTitle:self.selecting ? @"Done" : @"Select" forState:0];
    if (!self.selecting)
        for (NSUInteger i = 0; i < [self.selected count]; i++)
            [self.selected replaceObjectAtIndex:i withObject:[NSNumber numberWithBool:NO]];
    [self.collectionView reloadData]; [self updateBottomBar];
}
- (void)updateBottomBar {
    if (self.bottomBar) { [self.bottomBar removeFromSuperview]; self.bottomBar = nil; }
    CGFloat w = self.view.bounds.size.width, h = self.view.bounds.size.height;
    self.collectionView.frame = KKPRect(0, 104, w, h - 104 - (self.selecting ? 118 : 0));
    if (!self.selecting) return;
    UIView *bar = [[UIView alloc] initWithFrame:KKPRect(0, h - 118, w, 118)];
    bar.backgroundColor = KKPColor(18, 18, 20); bar.layer.cornerRadius = 24;
    _selectedLabel = KKPLabel([NSString stringWithFormat:@"%lu selected", (unsigned long)[[self selectedAssets] count]],
                              16, 0, [UIColor whiteColor], KKPRect(0, 10, w, 24));
    _selectedLabel.textAlignment = 1; [bar addSubview:_selectedLabel];
    UIButton *all = KKPButton(KKPRect(20, 46, (w - 56) / 2.0, 52), self, @selector(toggleAllTapped));
    all.backgroundColor = KKPCard(); all.layer.cornerRadius = 26;
    BOOL allSel = [self.assets count] > 0 && [[self selectedAssets] count] == [self.assets count];
    [all setTitle:allSel ? @"Deselect All" : @"Select All" forState:0];
    [all setTitleColor:[UIColor whiteColor] forState:0];
    all.titleLabel.font = [UIFont systemFontOfSize:17 weight:0.23]; [bar addSubview:all];
    UIButton *more = KKPButton(KKPRect(36 + (w - 56) / 2.0, 46, (w - 56) / 2.0, 52), self, @selector(batchTapped));
    more.backgroundColor = KKPGreen(); more.layer.cornerRadius = 26;
    [more setTitle:@"More" forState:0]; [more setTitleColor:[UIColor blackColor] forState:0];
    more.titleLabel.font = [UIFont systemFontOfSize:17 weight:0.3]; [bar addSubview:more];
    [self.view addSubview:bar]; self.bottomBar = bar;
}
- (void)toggleAllTapped {
    BOOL allSel = [self.assets count] > 0 && [[self selectedAssets] count] == [self.assets count];
    for (NSUInteger i = 0; i < [self.selected count]; i++)
        [self.selected replaceObjectAtIndex:i withObject:[NSNumber numberWithBool:!allSel]];
    [self.collectionView reloadData]; [self updateBottomBar];
}
- (void)batchTapped {
    NSMutableArray *picked = [self selectedAssets];
    if ([picked count] == 0) { KKPAlert(self, @"Select", @"Select at least one photo first."); return; }
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:
        [NSString stringWithFormat:@"%lu selected", (unsigned long)[picked count]] message:nil preferredStyle:0];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Add to Album" style:0 handler:^(id a) {
        KKPPickAlbum(self, @"Add to Album", nil, ^(KKPAlbumItem *item) {
            KKPPerform(self, ^{ [[PHAssetCollectionChangeRequest changeRequestForAssetCollection:item.collection] addAssets:picked]; },
                       ^{ [self selectTapped]; [self reloadAssets]; });
        });
    }]];
    if (self.collection) {
        [sheet addAction:[UIAlertAction actionWithTitle:@"Move to Album" style:0 handler:^(id a) {
            KKPPickAlbum(self, @"Move to Album", self.collection, ^(KKPAlbumItem *item) {
                KKPPerform(self, ^{
                    [[PHAssetCollectionChangeRequest changeRequestForAssetCollection:item.collection] addAssets:picked];
                    [[PHAssetCollectionChangeRequest changeRequestForAssetCollection:self.collection] removeAssets:picked];
                }, ^{ [self selectTapped]; [self reloadAssets]; });
            });
        }]];
        [sheet addAction:[UIAlertAction actionWithTitle:@"Remove from Album" style:0 handler:^(id a) {
            KKPPerform(self, ^{
                [[PHAssetCollectionChangeRequest changeRequestForAssetCollection:self.collection] removeAssets:picked];
            }, ^{ [self selectTapped]; [self reloadAssets]; });
        }]];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:@"Favorite" style:0 handler:^(id a) {
        KKPPerform(self, ^{
            for (NSUInteger i = 0; i < [picked count]; i++)
                [[PHAssetChangeRequest changeRequestForAsset:[picked objectAtIndex:i]] setFavorite:YES];
        }, ^{ [self selectTapped]; [self reloadAssets]; });
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Delete Photos" style:2 handler:^(id a) {
        KKPPerform(self, ^{ [PHAssetChangeRequest deleteAssets:picked]; },
                   ^{ [self selectTapped]; [self reloadAssets]; });
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Cancel" style:1 handler:nil]];
    KKPPresentSheet(self, sheet);
}
- (void)menuTapped {
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:self.gridTitle message:nil preferredStyle:0];
    NSArray *filters = [NSArray arrayWithObjects:@"All", @"Photos", @"Videos", @"Favorites", nil];
    for (int i = 0; i < 4; i++) {
        NSString *name = [NSString stringWithFormat:@"%@%@", self.filter == i ? @"✓ " : @"", [filters objectAtIndex:i]];
        [sheet addAction:[UIAlertAction actionWithTitle:name style:0 handler:^(id a) {
            self.filter = i; [self reloadAssets];
        }]];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:self.sortNewest ? @"✓ Newest to Oldest" : @"Newest to Oldest"
        style:0 handler:^(id a) { self.sortNewest = YES; [self reloadAssets]; }]];
    [sheet addAction:[UIAlertAction actionWithTitle:!self.sortNewest ? @"✓ Oldest to Newest" : @"Oldest to Newest"
        style:0 handler:^(id a) { self.sortNewest = NO; [self reloadAssets]; }]];
    if (self.collection) {
        [sheet addAction:[UIAlertAction actionWithTitle:@"Add Photos" style:0 handler:^(id a) { [self addPhotosTapped]; }]];
        [sheet addAction:[UIAlertAction actionWithTitle:@"Rename" style:0 handler:^(id a) { [self renameTapped]; }]];
        [sheet addAction:[UIAlertAction actionWithTitle:@"Move to Folder" style:0 handler:^(id a) { [self moveToFolderTapped]; }]];
        [sheet addAction:[UIAlertAction actionWithTitle:@"Merge" style:0 handler:^(id a) { [self mergeTapped]; }]];
        [sheet addAction:[UIAlertAction actionWithTitle:@"Delete Album" style:2 handler:^(id a) { [self deleteAlbumTapped:NO]; }]];
        [sheet addAction:[UIAlertAction actionWithTitle:@"Delete Photos" style:2 handler:^(id a) { [self deleteAlbumTapped:YES]; }]];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:@"Cancel" style:1 handler:nil]];
    KKPPresentSheet(self, sheet);
}
- (void)addPhotosTapped {
    KKPAddPhotosViewController *vc = [[KKPAddPhotosViewController alloc] init];
    __block KKPGridViewController *weakSelf = self;
    vc.onAdd = ^(NSArray *picked) {
        KKPPerform(weakSelf, ^{
            [[PHAssetCollectionChangeRequest changeRequestForAssetCollection:weakSelf.collection] addAssets:picked];
        }, ^{ [weakSelf reloadAssets]; });
    };
    [[self navigationController] pushViewController:vc animated:YES];
}
- (void)renameTapped {
    [KKPSharedInput() showIn:self title:@"Rename" placeholder:@"Enter a name for this album." initial:self.gridTitle];
    KKPSharedInput().onSave = ^(NSString *name) {
        KKPPerform(self, ^{
            [[PHAssetCollectionChangeRequest changeRequestForAssetCollection:self.collection] setTitle:name];
        }, ^{ self.gridTitle = name; self.titleLabel.text = name; if (self.onChanged) self.onChanged(); });
    };
}
- (void)moveToFolderTapped {
    KKPPickFolder(self, @"Move to Folder", ^(PHCollectionList *folder) {
        KKPPerform(self, ^{
            [[PHCollectionListChangeRequest changeRequestForCollectionList:folder]
                addChildCollections:[NSArray arrayWithObject:self.collection]];
        }, ^{ KKPAlert(self, @"Move to Folder", @"Album added to the folder."); if (self.onChanged) self.onChanged(); });
    });
}
- (void)mergeTapped {
    KKPPickAlbum(self, @"Merge to", self.collection, ^(KKPAlbumItem *item) {
        UIAlertController *confirm = [UIAlertController alertControllerWithTitle:@"Merge"
            message:[NSString stringWithFormat:@"Merge \"%@\" into \"%@\"? This album will be removed, photos are kept.",
                     self.gridTitle, item.title] preferredStyle:1];
        [confirm addAction:[UIAlertAction actionWithTitle:@"Merge" style:0 handler:^(id a) {
            PHFetchResult *all = [PHAsset fetchAssetsInAssetCollection:self.collection options:nil];
            NSMutableArray *assets = [NSMutableArray array];
            for (NSUInteger i = 0; i < [all count]; i++) [assets addObject:[all objectAtIndex:i]];
            KKPPerform(self, ^{
                if ([assets count] > 0)
                    [[PHAssetCollectionChangeRequest changeRequestForAssetCollection:item.collection] addAssets:assets];
                [PHAssetCollectionChangeRequest deleteAssetCollections:[NSArray arrayWithObject:self.collection]];
            }, ^{ if (self.onChanged) self.onChanged(); [[self navigationController] popViewControllerAnimated:YES]; });
        }]];
        [confirm addAction:[UIAlertAction actionWithTitle:@"Cancel" style:1 handler:nil]];
        [self presentViewController:confirm animated:YES completion:nil];
    });
}
- (void)deleteAlbumTapped:(BOOL)withPhotos {
    UIAlertController *confirm = [UIAlertController alertControllerWithTitle:
        withPhotos ? @"Delete Album and Photos?" : @"Delete Album?"
        message:withPhotos ? @"The album and all photos inside it will be deleted." : @"Photos will be kept in your library."
        preferredStyle:1];
    [confirm addAction:[UIAlertAction actionWithTitle:@"Delete" style:2 handler:^(id a) {
        PHFetchResult *all = withPhotos ? [PHAsset fetchAssetsInAssetCollection:self.collection options:nil] : nil;
        NSMutableArray *assets = [NSMutableArray array];
        for (NSUInteger i = 0; i < [all count]; i++) [assets addObject:[all objectAtIndex:i]];
        KKPPerform(self, ^{
            if (withPhotos && [assets count] > 0) [PHAssetChangeRequest deleteAssets:assets];
            [PHAssetCollectionChangeRequest deleteAssetCollections:[NSArray arrayWithObject:self.collection]];
        }, ^{ if (self.onChanged) self.onChanged(); [[self navigationController] popViewControllerAnimated:YES]; });
    }]];
    [confirm addAction:[UIAlertAction actionWithTitle:@"Cancel" style:1 handler:nil]];
    [self presentViewController:confirm animated:YES completion:nil];
}
@end
static void KKPOpenGrid(UIViewController *from, NSString *title, PHAssetCollection *collection,
                        BOOL favoritesOnly, void (^onChanged)(void)) {
    KKPGridViewController *vc = [[KKPGridViewController alloc] init];
    vc.gridTitle = title; vc.collection = collection; vc.favoritesOnly = favoritesOnly; vc.onChanged = onChanged;
    [[from navigationController] pushViewController:vc animated:YES];
}

// ---------------- Empty albums cleanup ----------------
@interface KKPEmptyAlbumsViewController : UIViewController
@property (nonatomic, strong) NSMutableArray *items;
@property (nonatomic, strong) NSMutableArray *selected;
@property (nonatomic, strong) UIScrollView *scrollView;
@property (nonatomic, strong) UILabel *selectedLabel;
@property (nonatomic, copy) void (^onChanged)(void);
- (void)rebuild;
@end
@implementation KKPEmptyAlbumsViewController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor blackColor];
    CGFloat w = self.view.bounds.size.width, h = self.view.bounds.size.height;
    [self.view addSubview:KKPHeaderButton(self, @"chevron.left", 12, @selector(backTapped))];
    [self.view addSubview:KKPLabel(@"Empty Album", 28, 0.4, [UIColor whiteColor], KKPRect(58, 52, w - 210, 40))];
    UIButton *toggle = KKPButton(KKPRect(w - 136, 50, 124, 44), self, @selector(toggleAllTapped));
    toggle.backgroundColor = KKPCard(); toggle.layer.cornerRadius = 22;
    [toggle setTitle:@"Deselect All" forState:0]; [toggle setTitleColor:[UIColor whiteColor] forState:0];
    toggle.titleLabel.font = [UIFont systemFontOfSize:16 weight:0.23]; toggle.tag = 9001;
    [self.view addSubview:toggle];
    _scrollView = [[UIScrollView alloc] initWithFrame:KKPRect(0, 104, w, h - 104 - 150)];
    _scrollView.showsVerticalScrollIndicator = NO; [self.view addSubview:_scrollView];
    UIView *bar = [[UIView alloc] initWithFrame:KKPRect(0, h - 150, w, 150)];
    bar.backgroundColor = KKPColor(18, 18, 20); bar.layer.cornerRadius = 28; [self.view addSubview:bar];
    _selectedLabel = KKPLabel(@"", 17, 0, [UIColor whiteColor], KKPRect(0, 18, w, 24));
    _selectedLabel.textAlignment = 1; [bar addSubview:_selectedLabel];
    UIButton *del = KKPButton(KKPRect(24, 56, w - 48, 58), self, @selector(deleteTapped));
    del.backgroundColor = KKPOrange(); del.layer.cornerRadius = 29;
    [del setTitle:@"Delete" forState:0]; [del setTitleColor:[UIColor blackColor] forState:0];
    del.titleLabel.font = [UIFont systemFontOfSize:20 weight:0.3]; [bar addSubview:del];
    [self rebuild];
}
- (void)backTapped { [[self navigationController] popViewControllerAnimated:YES]; }
- (NSUInteger)selectedCount {
    NSUInteger n = 0;
    for (NSUInteger i = 0; i < [self.selected count]; i++) if ([[self.selected objectAtIndex:i] boolValue]) n++;
    return n;
}
- (void)rebuild {
    for (id sub in [self.scrollView subviews]) [sub removeFromSuperview];
    CGFloat w = self.view.bounds.size.width; CGFloat y = 8;
    for (NSUInteger i = 0; i < [self.items count]; i++) {
        KKPAlbumItem *item = [self.items objectAtIndex:i];
        BOOL sel = [[self.selected objectAtIndex:i] boolValue];
        UIView *card = KKPCardView(KKPRect(16, y, w - 32, 72));
        [card addSubview:KKPLabel(item.title, 20, 0.23, [UIColor whiteColor], KKPRect(20, 22, w - 130, 30))];
        [card addSubview:KKPIcon(sel ? @"checkmark.circle.fill" : @"circle",
                                 sel ? KKPGreen() : KKPMuted(), KKPRect(w - 32 - 52, 18, 36, 36))];
        UIButton *tap = KKPButton(card.bounds, self, @selector(rowTapped:)); tap.tag = (NSInteger)i;
        [card addSubview:tap]; [self.scrollView addSubview:card]; y += 86;
    }
    if ([self.items count] == 0) {
        UILabel *empty = KKPLabel(@"No empty album", 18, 0, KKPMuted(), KKPRect(0, 40, w, 26));
        empty.textAlignment = 1; [self.scrollView addSubview:empty]; y = 90;
    }
    self.scrollView.contentSize = KKPSize(w, y + 16);
    for (id sub in [self.view subviews])
        if ([sub tag] == 9001)
            [sub setTitle:([self selectedCount] == [self.items count] && [self.items count] > 0)
                           ? @"Deselect All" : @"Select All" forState:0];
    self.selectedLabel.text = [NSString stringWithFormat:@"%lu album(s) selected", (unsigned long)[self selectedCount]];
}
- (void)rowTapped:(UIButton *)sender {
    NSInteger i = sender.tag;
    BOOL cur = [[self.selected objectAtIndex:(NSUInteger)i] boolValue];
    [self.selected replaceObjectAtIndex:(NSUInteger)i withObject:[NSNumber numberWithBool:!cur]];
    [self rebuild];
}
- (void)toggleAllTapped {
    BOOL all = ([self selectedCount] == [self.items count] && [self.items count] > 0);
    for (NSUInteger i = 0; i < [self.selected count]; i++)
        [self.selected replaceObjectAtIndex:i withObject:[NSNumber numberWithBool:!all]];
    [self rebuild];
}
- (void)deleteTapped {
    NSMutableArray *toDelete = [NSMutableArray array];
    for (NSUInteger i = 0; i < [self.items count]; i++)
        if ([[self.selected objectAtIndex:i] boolValue])
            [toDelete addObject:[[self.items objectAtIndex:i] collection]];
    if ([toDelete count] == 0) return;
    NSUInteger n = [toDelete count];
    KKPPerform(self, ^{ [PHAssetCollectionChangeRequest deleteAssetCollections:toDelete]; }, ^{
        NSMutableArray *keep = [NSMutableArray array];
        for (NSUInteger i = 0; i < [self.items count]; i++)
            if (![[self.selected objectAtIndex:i] boolValue]) [keep addObject:[self.items objectAtIndex:i]];
        self.items = keep; self.selected = [NSMutableArray array];
        for (NSUInteger i = 0; i < [keep count]; i++) [self.selected addObject:[NSNumber numberWithBool:YES]];
        [self rebuild];
        if (self.onChanged) self.onChanged();
        UIAlertController *done = [UIAlertController alertControllerWithTitle:@"Cleanup complete"
            message:[NSString stringWithFormat:@"%lu empty album(s) deleted.", (unsigned long)n] preferredStyle:1];
        [done addAction:[UIAlertAction actionWithTitle:@"Share KK Photo" style:0 handler:^(id a) {
            KKPShareItems(self, [NSArray arrayWithObject:@"KK Photo - Delete all the annoying empty albums in just 1 second"]);
        }]];
        [done addAction:[UIAlertAction actionWithTitle:@"OK" style:0 handler:nil]];
        [self presentViewController:done animated:YES completion:nil];
    });
}
@end

// ---------------- Folder detail ----------------
@interface KKPFolderViewController : UIViewController
@property (nonatomic, strong) PHCollectionList *folder;
@property (nonatomic, strong) NSMutableArray *albums; // PHAssetCollection
@property (nonatomic, strong) UIScrollView *scrollView;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, copy) void (^onChanged)(void);
- (void)reloadFolder;
@end
@implementation KKPFolderViewController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor blackColor];
    CGFloat w = self.view.bounds.size.width, h = self.view.bounds.size.height;
    [self.view addSubview:KKPHeaderButton(self, @"chevron.left", 12, @selector(backTapped))];
    _titleLabel = KKPLabel([self.folder localizedTitle] ? [self.folder localizedTitle] : @"Folder",
                           28, 0.4, [UIColor whiteColor], KKPRect(58, 52, w - 160, 40));
    [self.view addSubview:_titleLabel];
    [self.view addSubview:KKPHeaderButton(self, @"ellipsis.circle", w - 58, @selector(menuTapped))];
    _scrollView = [[UIScrollView alloc] initWithFrame:KKPRect(0, 104, w, h - 104)];
    _scrollView.showsVerticalScrollIndicator = NO; [self.view addSubview:_scrollView];
    [self reloadFolder];
}
- (void)backTapped { [[self navigationController] popViewControllerAnimated:YES]; }
- (void)reloadFolder {
    self.albums = [NSMutableArray array];
    PHFetchResult *inside = [PHCollectionList fetchCollectionsInCollectionList:self.folder options:nil];
    for (NSUInteger i = 0; i < [inside count]; i++) {
        id obj = [inside objectAtIndex:i];
        if ([obj isKindOfClass:NSClassFromString(@"PHAssetCollection")]) [self.albums addObject:obj];
    }
    for (id sub in [self.scrollView subviews]) [sub removeFromSuperview];
    CGFloat w = self.view.bounds.size.width; CGFloat y = 8;
    for (NSUInteger i = 0; i < [self.albums count]; i++) {
        PHAssetCollection *col = [self.albums objectAtIndex:i];
        NSUInteger count = [[PHAsset fetchAssetsInAssetCollection:col options:nil] count];
        UIView *card = KKPCardView(KKPRect(16, y, w - 32, 72));
        [card addSubview:KKPIcon(@"photo.on.rectangle", KKPGreen(), KKPRect(18, 20, 36, 32))];
        [card addSubview:KKPLabel([col localizedTitle] ? [col localizedTitle] : @"Album",
                                  20, 0.23, [UIColor whiteColor], KKPRect(68, 14, w - 190, 30))];
        [card addSubview:KKPLabel(KKPCountText(count), 17, 0.3, KKPCount(), KKPRect(68, 42, 120, 24))];
        UIButton *remove = KKPButton(KKPRect(w - 32 - 52, 16, 40, 40), self, @selector(removeTapped:));
        [remove setImage:[[UIImage systemImageNamed:@"minus.circle"] imageWithRenderingMode:2] forState:0];
        remove.tintColor = KKPOrange(); remove.tag = (NSInteger)i; [card addSubview:remove];
        UIButton *tap = KKPButton(KKPRect(0, 0, w - 32 - 60, 72), self, @selector(albumTapped:));
        tap.tag = (NSInteger)i; [card addSubview:tap];
        [self.scrollView addSubview:card]; y += 86;
    }
    if ([self.albums count] == 0) {
        UILabel *e = KKPLabel(@"This folder has no albums yet.", 17, 0, KKPMuted(), KKPRect(0, 40, w, 26));
        e.textAlignment = 1; [self.scrollView addSubview:e]; y = 90;
    }
    UIButton *add = KKPButton(KKPRect(24, y + 8, w - 48, 56), self, @selector(addAlbumTapped));
    add.backgroundColor = KKPGreen(); add.layer.cornerRadius = 28;
    [add setTitle:@"Add Album to Folder" forState:0]; [add setTitleColor:[UIColor blackColor] forState:0];
    add.titleLabel.font = [UIFont systemFontOfSize:18 weight:0.3];
    [self.scrollView addSubview:add];
    self.scrollView.contentSize = KKPSize(w, y + 90);
}
- (void)albumTapped:(UIButton *)sender {
    PHAssetCollection *col = [self.albums objectAtIndex:(NSUInteger)sender.tag];
    __block KKPFolderViewController *weakSelf = self;
    KKPOpenGrid(self, [col localizedTitle] ? [col localizedTitle] : @"Album", col, NO,
                ^{ [weakSelf reloadFolder]; if (weakSelf.onChanged) weakSelf.onChanged(); });
}
- (void)removeTapped:(UIButton *)sender {
    PHAssetCollection *col = [self.albums objectAtIndex:(NSUInteger)sender.tag];
    KKPPerform(self, ^{
        [[PHCollectionListChangeRequest changeRequestForCollectionList:self.folder]
            removeChildCollections:[NSArray arrayWithObject:col]];
    }, ^{ [self reloadFolder]; if (self.onChanged) self.onChanged(); });
}
- (void)addAlbumTapped {
    KKPPickAlbum(self, @"Add to Folder", nil, ^(KKPAlbumItem *item) {
        KKPPerform(self, ^{
            [[PHCollectionListChangeRequest changeRequestForCollectionList:self.folder]
                addChildCollections:[NSArray arrayWithObject:item.collection]];
        }, ^{ [self reloadFolder]; if (self.onChanged) self.onChanged(); });
    });
}
- (void)menuTapped {
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:self.titleLabel.text message:nil preferredStyle:0];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Rename" style:0 handler:^(id a) {
        [KKPSharedInput() showIn:self title:@"Rename" placeholder:@"Enter a name for this folder." initial:self.titleLabel.text];
        KKPSharedInput().onSave = ^(NSString *name) {
            KKPPerform(self, ^{
                [[PHCollectionListChangeRequest changeRequestForCollectionList:self.folder] setTitle:name];
            }, ^{ self.titleLabel.text = name; if (self.onChanged) self.onChanged(); });
        };
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Add Album to Folder" style:0 handler:^(id a) { [self addAlbumTapped]; }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Delete Folder" style:2 handler:^(id a) { [self deleteFolder:NO]; }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Delete All Photos" style:2 handler:^(id a) { [self deleteFolder:YES]; }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Cancel" style:1 handler:nil]];
    KKPPresentSheet(self, sheet);
}
- (void)deleteFolder:(BOOL)withPhotos {
    UIAlertController *confirm = [UIAlertController alertControllerWithTitle:
        withPhotos ? @"Delete Folder and All Photos?" : @"Delete Folder?"
        message:withPhotos ? @"Albums inside and their photos will be deleted." : @"Albums and photos will be kept."
        preferredStyle:1];
    [confirm addAction:[UIAlertAction actionWithTitle:@"Delete" style:2 handler:^(id a) {
        NSMutableArray *assets = [NSMutableArray array];
        if (withPhotos) for (NSUInteger i = 0; i < [self.albums count]; i++) {
            PHFetchResult *r = [PHAsset fetchAssetsInAssetCollection:[self.albums objectAtIndex:i] options:nil];
            for (NSUInteger j = 0; j < [r count]; j++) [assets addObject:[r objectAtIndex:j]];
        }
        KKPPerform(self, ^{
            if (withPhotos) {
                if ([assets count] > 0) [PHAssetChangeRequest deleteAssets:assets];
                if ([self.albums count] > 0) [PHAssetCollectionChangeRequest deleteAssetCollections:self.albums];
            }
            [PHCollectionListChangeRequest deleteCollectionLists:[NSArray arrayWithObject:self.folder]];
        }, ^{ if (self.onChanged) self.onChanged(); [[self navigationController] popViewControllerAnimated:YES]; });
    }]];
    [confirm addAction:[UIAlertAction actionWithTitle:@"Cancel" style:1 handler:nil]];
    [self presentViewController:confirm animated:YES completion:nil];
}
@end

// ---------------- Settings ----------------
@interface KKPSettingsViewController : UIViewController
@property (nonatomic, copy) void (^onEmptyCleanup)(void);
@end
@implementation KKPSettingsViewController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor blackColor];
    CGFloat w = self.view.bounds.size.width, h = self.view.bounds.size.height;
    [self.view addSubview:KKPHeaderButton(self, @"chevron.left", 12, @selector(backTapped))];
    [self.view addSubview:KKPLabel(@"Settings", 28, 0.4, [UIColor whiteColor], KKPRect(58, 52, w - 74, 40))];
    UIScrollView *scroll = [[UIScrollView alloc] initWithFrame:KKPRect(0, 104, w, h - 104)];
    scroll.showsVerticalScrollIndicator = NO; [self.view addSubview:scroll];
    CGFloat y = 8;
    [scroll addSubview:KKPLabel(@"General", 22, 0.4, [UIColor whiteColor], KKPRect(20, y, 200, 32))]; y += 44;
    NSString *version = [[[NSBundle mainBundle] infoDictionary] objectForKey:@"CFBundleShortVersionString"];
    if (!version) version = @"1.0";
    NSArray *titles = [NSArray arrayWithObjects:
        [NSString stringWithFormat:@"Version  %@", version], @"What's New", @"Share", @"Feedback",
        @"Photo Access", @"Empty Album Cleanup", nil];
    NSArray *icons = [NSArray arrayWithObjects:@"info.circle", @"sparkles", @"square.and.arrow.up",
                      @"envelope", @"photo", @"eye.fill", nil];
    SEL actions[6] = { @selector(versionTapped), @selector(whatsNewTapped), @selector(shareTapped),
                       @selector(feedbackTapped), @selector(photoAccessTapped), @selector(cleanupTapped) };
    for (int i = 0; i < 6; i++) {
        UIView *card = KKPCardView(KKPRect(16, y, w - 32, 62));
        [card addSubview:KKPIcon([icons objectAtIndex:i], KKPGreen(), KKPRect(18, 16, 32, 30))];
        [card addSubview:KKPLabel([titles objectAtIndex:i], 19, 0.23, [UIColor whiteColor], KKPRect(64, 17, w - 140, 30))];
        [card addSubview:KKPIcon(@"chevron.right", KKPMuted(), KKPRect(w - 32 - 38, 20, 20, 24))];
        [card addSubview:KKPButton(card.bounds, self, actions[i])];
        [scroll addSubview:card]; y += 74;
    }
    UILabel *note = KKPLabel(@"Batch operations, album moves and merges are included in this build.",
                             15, 0, KKPMuted(), KKPRect(24, y + 10, w - 48, 44));
    note.numberOfLines = 0; note.textAlignment = 1; [scroll addSubview:note];
    scroll.contentSize = KKPSize(w, y + 80);
}
- (void)backTapped { [[self navigationController] popViewControllerAnimated:YES]; }
- (void)versionTapped {
    NSString *v = [[[NSBundle mainBundle] infoDictionary] objectForKey:@"CFBundleShortVersionString"];
    KKPAlert(self, @"KK Photo", [NSString stringWithFormat:@"Version %@", v ? v : @"1.0"]);
}
- (void)whatsNewTapped {
    KKPAlert(self, @"What's New",
        @"- Support new, rename, move, delete folder\n- Support merge multiple albums\n- Support sorting and filtering\n- Support Live Photo, GIF, video");
}
- (void)shareTapped {
    KKPShareItems(self, [NSArray arrayWithObject:@"KK Photo - Delete all the annoying empty albums in just 1 second"]);
}
- (void)feedbackTapped {
    NSURL *url = [NSURL URLWithString:@"mailto:?subject=Feedback%20of%20KKPhoto"];
    [[UIApplication sharedApplication] openURL:url options:nil completionHandler:^(BOOL ok) {
        if (!ok) dispatch_async(dispatch_get_main_queue(), ^{
            KKPAlert(self, @"Feedback", @"No mail app is available on this device.");
        });
    }];
}
- (void)photoAccessTapped {
    [[UIApplication sharedApplication] openURL:[NSURL URLWithString:@"app-settings:"] options:nil completionHandler:nil];
}
- (void)cleanupTapped { if (self.onEmptyCleanup) self.onEmptyCleanup(); }
@end

// ---------------- Albums home ----------------
@interface KKPHomeViewController : UIViewController
@property (nonatomic, strong) UIScrollView *scrollView;
@property (nonatomic, strong) NSMutableArray *albums;
@property (nonatomic, strong) NSMutableArray *emptyAlbums;
@property (nonatomic, strong) NSMutableArray *folders;
@property (nonatomic) NSUInteger recentsCount;
@property (nonatomic) NSUInteger favoritesCount;
@property (nonatomic) BOOL selecting;
@property (nonatomic, strong) NSMutableArray *selAlbums;
@property (nonatomic, strong) NSMutableArray *selFolders;
@property (nonatomic, strong) UIView *bottomBar;
@property (nonatomic) BOOL didSetup;
- (void)loadData;
- (void)rebuild;
- (void)emptyTapped;
@end
@implementation KKPHomeViewController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor blackColor];
    _albums = [NSMutableArray array]; _emptyAlbums = [NSMutableArray array]; _folders = [NSMutableArray array];
    _selAlbums = [NSMutableArray array]; _selFolders = [NSMutableArray array];
    [self setupIfNeeded];
}
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    [self setupIfNeeded];
    if (self.scrollView) {
        CGFloat w = self.view.bounds.size.width, h = self.view.bounds.size.height;
        if (w > 0 && h > 0) self.scrollView.frame = KKPRect(0, 118, w, h - 118);
    }
}
- (void)setupIfNeeded {
    if (self.didSetup) return;
    CGFloat w = self.view.bounds.size.width, h = self.view.bounds.size.height;
    if (w < 100 || h < 100) return; // wait for real layout, avoid black empty screen
    self.didSetup = YES;
    @try {
        [self.view addSubview:KKPLabel(@"Albums", 40, 0.4, [UIColor whiteColor], KKPRect(20, 58, w - 200, 50))];
        [self.view addSubview:KKPHeaderButton(self, @"gearshape", w - 158, @selector(settingsTapped))];
        [self.view addSubview:KKPHeaderButton(self, @"ellipsis", w - 108, @selector(menuTapped))];
        [self.view addSubview:KKPHeaderButton(self, @"xmark", w - 58, @selector(closeTapped))];
        _scrollView = [[UIScrollView alloc] initWithFrame:KKPRect(0, 118, w, h - 118)];
        _scrollView.showsVerticalScrollIndicator = NO; [self.view addSubview:_scrollView];
        UILabel *loading = KKPLabel(@"KK Photo", 24, 0.4, KKPGreen(), KKPRect(0, 160, w, 36));
        loading.textAlignment = 1; [self.scrollView addSubview:loading];
        [self checkPermissionAndLoad];
    } @catch (NSException *e) { NSLog(@"[KKP] setup error: %@ %@", [e name], [e reason]); }
}
- (void)showWelcomeSplash {
    // Generic welcome splash (clean-room; no third-party channel links).
    UIView *splash = [[UIView alloc] initWithFrame:self.view.bounds];
    splash.backgroundColor = [UIColor blackColor];
    CGFloat w = self.view.bounds.size.width, h = self.view.bounds.size.height;
    [splash addSubview:KKPIcon(@"eye.fill", KKPGreen(), KKPRect(w/2 - 45, h/2 - 110, 90, 80))];
    UILabel *t = KKPLabel(@"KK Photo", 36, 0.4, [UIColor whiteColor], KKPRect(0, h/2 - 10, w, 48));
    t.textAlignment = 1; [splash addSubview:t];
    UILabel *s = KKPLabel(@"Delete all the annoying empty albums in just 1 second", 16, 0, KKPMuted(),
                          KKPRect(30, h/2 + 44, w - 60, 44));
    s.numberOfLines = 0; s.textAlignment = 1; [splash addSubview:s];
    [self.view addSubview:splash];
    dispatch_after(dispatch_time(0, 1200000000LL), dispatch_get_main_queue(), ^{
        [UIView animateWithDuration:0.35 animations:^{ splash.alpha = 0; }];
        dispatch_after(dispatch_time(0, 400000000LL), dispatch_get_main_queue(), ^{
            [splash removeFromSuperview];
        });
    });
}
- (void)closeTapped { [self dismissViewControllerAnimated:YES completion:nil]; }
- (void)checkPermissionAndLoad {
    id usage = [[[NSBundle mainBundle] infoDictionary] objectForKey:@"NSPhotoLibraryUsageDescription"];
    if (!usage || [usage length] == 0) { [self showMissingUsageKey]; return; }
    NSInteger status = [PHPhotoLibrary authorizationStatusForAccessLevel:2];
    if (status == 3 || status == 4) { [self loadData]; return; }
    if (status == 0) { [self showOnboarding]; return; }
    [self showDenied];
}
- (void)clearScroll { for (id sub in [self.scrollView subviews]) [sub removeFromSuperview]; }
- (void)showOnboarding {
    [self clearScroll];
    CGFloat w = self.view.bounds.size.width;
    [self.scrollView addSubview:KKPIcon(@"photo.on.rectangle", KKPGreen(), KKPRect(w/2 - 45, 50, 90, 80))];
    UILabel *t = KKPLabel(@"Delete all the annoying empty albums in just 1 second", 24, 0.4,
                          [UIColor whiteColor], KKPRect(30, 150, w - 60, 80));
    t.numberOfLines = 0; t.textAlignment = 1; [self.scrollView addSubview:t];
    UILabel *s = KKPLabel(@"Of course we can delete photos", 17, 0, KKPMuted(), KKPRect(30, 238, w - 60, 28));
    s.textAlignment = 1; [self.scrollView addSubview:s];
    UIButton *b = KKPButton(KKPRect(24, 300, w - 48, 58), self, @selector(allowTapped));
    b.backgroundColor = KKPGreen(); b.layer.cornerRadius = 29;
    [b setTitle:@"Allow Access to Photos" forState:0]; [b setTitleColor:[UIColor blackColor] forState:0];
    b.titleLabel.font = [UIFont systemFontOfSize:19 weight:0.3]; [self.scrollView addSubview:b];
    self.scrollView.contentSize = KKPSize(w, 400);
}
- (void)allowTapped {
    [PHPhotoLibrary requestAuthorizationForAccessLevel:2 handler:^(NSInteger s) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (s == 3 || s == 4) [self loadData]; else [self showDenied];
        });
    }];
}
- (void)showMissingUsageKey {
    [self clearScroll];
    CGFloat w = self.view.bounds.size.width;
    UILabel *l = KKPLabel(@"This app has no NSPhotoLibraryUsageDescription in its Info.plist.\nAdd it (and NSPhotoLibraryAddUsageDescription) when injecting, then reinstall.",
                          17, 0, KKPMuted(), KKPRect(24, 60, w - 48, 110));
    l.numberOfLines = 0; l.textAlignment = 1; [self.scrollView addSubview:l];
    self.scrollView.contentSize = KKPSize(w, 240);
}
- (void)showDenied {
    [self clearScroll];
    CGFloat w = self.view.bounds.size.width;
    UILabel *l = KKPLabel(@"Photo access is off for this app.\nTurn it on in Settings > Privacy > Photos.",
                          17, 0, KKPMuted(), KKPRect(24, 60, w - 48, 70));
    l.numberOfLines = 0; l.textAlignment = 1; [self.scrollView addSubview:l];
    UIButton *b = KKPButton(KKPRect(w/2 - 90, 150, 180, 50), self, @selector(openSettings));
    b.backgroundColor = KKPGreen(); b.layer.cornerRadius = 25;
    [b setTitle:@"Open Settings" forState:0]; [b setTitleColor:[UIColor blackColor] forState:0];
    b.titleLabel.font = [UIFont systemFontOfSize:17 weight:0.3]; [self.scrollView addSubview:b];
    self.scrollView.contentSize = KKPSize(w, 240);
}
- (void)openSettings {
    [[UIApplication sharedApplication] openURL:[NSURL URLWithString:@"app-settings:"] options:nil completionHandler:nil];
}
- (void)loadData {
    dispatch_async(dispatch_get_main_queue(), ^{
      @try {
        NSMutableArray *albums = KKPFetchAlbums();
        NSMutableArray *empty = [NSMutableArray array];
        for (NSUInteger i = 0; i < [albums count]; i++)
            if ([[albums objectAtIndex:i] count] == 0) [empty addObject:[albums objectAtIndex:i]];
        NSMutableArray *folders = KKPFetchFolders();
        NSUInteger recents = [[PHAsset fetchAssetsWithOptions:KKPOptions(NO)] count];
        NSUInteger favs = [[PHAsset fetchAssetsWithOptions:KKPOptions(YES)] count];
        dispatch_async(dispatch_get_main_queue(), ^{
            self.albums = albums; self.emptyAlbums = empty; self.folders = folders;
            self.recentsCount = recents; self.favoritesCount = favs;
            self.selAlbums = [NSMutableArray array]; self.selFolders = [NSMutableArray array];
            for (NSUInteger i = 0; i < [albums count]; i++) [self.selAlbums addObject:[NSNumber numberWithBool:NO]];
            for (NSUInteger i = 0; i < [folders count]; i++) [self.selFolders addObject:[NSNumber numberWithBool:NO]];
            @try { [self rebuild]; }
            @catch (NSException *e) { NSLog(@"[KKP] rebuild error: %@ %@", [e name], [e reason]); }
        });
      } @catch (NSException *e) { NSLog(@"[KKP] loadData error: %@ %@", [e name], [e reason]); }
    });
}
- (void)rebuild {
    [self clearScroll];
    CGFloat w = self.view.bounds.size.width, h = self.view.bounds.size.height;
    CGFloat margin = 16, cardW = w - margin * 2, y = 10;
    self.scrollView.frame = KKPRect(0, 118, w, h - 118 - (self.selecting ? 118 : 0));
    // Empty Album card
    UIView *emptyCard = KKPCardView(KKPRect(margin, y, cardW, 96));
    [emptyCard addSubview:KKPIcon(@"eye.fill", KKPGreen(), KKPRect(18, 26, 52, 44))];
    [emptyCard addSubview:KKPLabel(@"Empty Album", 24, 0.23, [UIColor whiteColor], KKPRect(86, 20, cardW - 210, 32))];
    [emptyCard addSubview:KKPLabel(KKPCountText([self.emptyAlbums count]), 22, 0.3, KKPCount(), KKPRect(86, 54, 120, 30))];
    UIButton *clear = KKPButton(KKPRect(cardW - 116, 26, 96, 44), self, @selector(emptyTapped));
    clear.backgroundColor = KKPGreen(); clear.layer.cornerRadius = 22;
    [clear setTitle:@"Clear" forState:0]; [clear setTitleColor:[UIColor blackColor] forState:0];
    clear.titleLabel.font = [UIFont systemFontOfSize:18 weight:0.23]; [emptyCard addSubview:clear];
    [self.scrollView addSubview:emptyCard]; y += 112;
    // Recents / Favorites
    CGFloat halfW = (cardW - 14) / 2.0;
    NSArray *titles = [NSArray arrayWithObjects:@"Recents", @"Favorites", nil];
    NSArray *icons = [NSArray arrayWithObjects:@"clock.fill", @"heart.fill", nil];
    for (int i = 0; i < 2; i++) {
        UIView *card = KKPCardView(KKPRect(margin + i * (halfW + 14), y, halfW, 92));
        [card addSubview:KKPIcon([icons objectAtIndex:i], KKPGreen(), KKPRect(16, 26, 40, 40))];
        [card addSubview:KKPLabel([titles objectAtIndex:i], 21, 0.23, [UIColor whiteColor], KKPRect(66, 16, halfW - 96, 30))];
        NSUInteger n = (i == 0) ? self.recentsCount : self.favoritesCount;
        [card addSubview:KKPLabel(KKPCountText(n), 21, 0.3, KKPCount(), KKPRect(66, 48, halfW - 96, 30))];
        [card addSubview:KKPIcon(@"chevron.right", KKPMuted(), KKPRect(halfW - 34, 34, 20, 24))];
        [card addSubview:KKPButton(card.bounds, self, i == 0 ? @selector(recentsTapped) : @selector(favoritesTapped))];
        [self.scrollView addSubview:card];
    }
    y += 118;
    // Folder section
    [self.scrollView addSubview:KKPLabel(@"Folder", 30, 0.4, [UIColor whiteColor], KKPRect(margin + 4, y, 200, 40))];
    y += 50;
    for (NSUInteger i = 0; i < [self.folders count]; i++) {
        PHCollectionList *folder = [self.folders objectAtIndex:i];
        BOOL sel = self.selecting && i < [self.selFolders count] && [[self.selFolders objectAtIndex:i] boolValue];
        UIView *row = KKPCardView(KKPRect(margin, y, cardW, 62));
        [row addSubview:KKPIcon(@"folder.fill", KKPGreen(), KKPRect(18, 16, 34, 30))];
        [row addSubview:KKPLabel([folder localizedTitle] ? [folder localizedTitle] : @"Folder",
                                 20, 0.23, [UIColor whiteColor], KKPRect(66, 17, cardW - 110, 30))];
        if (self.selecting)
            [row addSubview:KKPIcon(sel ? @"checkmark.circle.fill" : @"circle",
                                    sel ? KKPGreen() : KKPMuted(), KKPRect(cardW - 48, 15, 32, 32))];
        else
            [row addSubview:KKPIcon(@"chevron.right", KKPMuted(), KKPRect(cardW - 38, 20, 20, 24))];
        UIButton *tap = KKPButton(row.bounds, self, @selector(folderTapped:)); tap.tag = (NSInteger)i;
        [row addSubview:tap]; [self.scrollView addSubview:row]; y += 74;
    }
    UIView *folderCard = KKPCardView(KKPRect(margin, y, cardW, 150));
    UIButton *plus = KKPButton(KKPRect(cardW/2 - 32, 26, 64, 64), self, @selector(newFolderTapped));
    plus.backgroundColor = KKPGreen(); plus.layer.cornerRadius = 32;
    [plus setImage:[[UIImage systemImageNamed:@"plus"] imageWithRenderingMode:2] forState:0];
    plus.tintColor = [UIColor blackColor]; [folderCard addSubview:plus];
    UILabel *hint = KKPLabel(@"Create folders to manage albums", 16, 0, KKPMuted(), KKPRect(10, 106, cardW - 20, 24));
    hint.textAlignment = 1; [folderCard addSubview:hint];
    [self.scrollView addSubview:folderCard]; y += 176;
    // Album section
    [self.scrollView addSubview:KKPLabel(@"Album", 30, 0.4, [UIColor whiteColor], KKPRect(margin + 4, y, 200, 40))];
    UILabel *all = KKPLabel(@"All", 18, 0, KKPMuted(), KKPRect(w - margin - 60, y + 8, 56, 26));
    all.textAlignment = 2; [self.scrollView addSubview:all]; y += 52;
    if ([self.albums count] == 0) {
        UILabel *none = KKPLabel(@"Create albums to manage your photos", 16, 0, KKPMuted(), KKPRect(0, y, w, 26));
        none.textAlignment = 1; [self.scrollView addSubview:none]; y += 50;
    }
    CGFloat albumW = (cardW - 14) / 2.0, imageH = albumW - 24, albumH = 52 + imageH + 14;
    NSArray *countColors = [NSArray arrayWithObjects:KKPColor(94, 234, 212), KKPCount(),
                            KKPColor(167, 139, 250), KKPColor(94, 234, 212), nil];
    for (NSUInteger i = 0; i < [self.albums count]; i++) {
        KKPAlbumItem *item = [self.albums objectAtIndex:i];
        BOOL sel = self.selecting && i < [self.selAlbums count] && [[self.selAlbums objectAtIndex:i] boolValue];
        CGFloat x = margin + (i % 2) * (albumW + 14), yy = y + (i / 2) * (albumH + 14);
        UIView *card = KKPCardView(KKPRect(x, yy, albumW, albumH));
        [card addSubview:KKPLabel(item.title, 19, 0.23, KKPMuted(), KKPRect(14, 12, albumW - 74, 28))];
        UILabel *cnt = KKPLabel(KKPCountText(item.count), 19, 0.3,
                                [countColors objectAtIndex:(i % [countColors count])], KKPRect(albumW - 66, 12, 52, 28));
        cnt.textAlignment = 2; [card addSubview:cnt];
        UIImageView *iv = [[UIImageView alloc] initWithFrame:KKPRect(12, 52, albumW - 24, imageH)];
        iv.backgroundColor = KKPColor(40, 40, 44); iv.contentMode = 2; iv.clipsToBounds = YES;
        iv.layer.cornerRadius = 16; [card addSubview:iv];
        if (item.cover) KKPLoadCover(item.cover, iv, albumW);
        else [card addSubview:KKPIcon(@"photo", KKPMuted(), KKPRect(albumW/2 - 22, 52 + imageH/2 - 22, 44, 44))];
        if (self.selecting)
            [card addSubview:KKPIcon(sel ? @"checkmark.circle.fill" : @"circle",
                                     sel ? KKPGreen() : KKPMuted(), KKPRect(albumW - 44, 56, 32, 32))];
        UIButton *tap = KKPButton(card.bounds, self, @selector(albumTapped:)); tap.tag = (NSInteger)i;
        [card addSubview:tap]; [self.scrollView addSubview:card];
    }
    NSUInteger rows = ([self.albums count] + 1) / 2;
    y += rows * (albumH + 14) + 30;
    self.scrollView.contentSize = KKPSize(w, y);
    [self updateBottomBar];
}
- (NSUInteger)selAlbumCount { NSUInteger n = 0; for (NSUInteger i = 0; i < [self.selAlbums count]; i++) if ([[self.selAlbums objectAtIndex:i] boolValue]) n++; return n; }
- (NSUInteger)selFolderCount { NSUInteger n = 0; for (NSUInteger i = 0; i < [self.selFolders count]; i++) if ([[self.selFolders objectAtIndex:i] boolValue]) n++; return n; }
- (void)updateBottomBar {
    if (self.bottomBar) { [self.bottomBar removeFromSuperview]; self.bottomBar = nil; }
    if (!self.selecting) return;
    CGFloat w = self.view.bounds.size.width, h = self.view.bounds.size.height;
    UIView *bar = [[UIView alloc] initWithFrame:KKPRect(0, h - 118, w, 118)];
    bar.backgroundColor = KKPColor(18, 18, 20); bar.layer.cornerRadius = 24;
    NSString *label;
    if ([self selFolderCount] > 0 && [self selAlbumCount] > 0)
        label = [NSString stringWithFormat:@"%lu folder(s) and %lu album(s)",
                 (unsigned long)[self selFolderCount], (unsigned long)[self selAlbumCount]];
    else if ([self selFolderCount] > 0)
        label = [NSString stringWithFormat:@"%lu folder(s) selected", (unsigned long)[self selFolderCount]];
    else
        label = [NSString stringWithFormat:@"%lu album(s) selected", (unsigned long)[self selAlbumCount]];
    UILabel *l = KKPLabel(label, 16, 0, [UIColor whiteColor], KKPRect(0, 10, w, 24));
    l.textAlignment = 1; [bar addSubview:l];
    NSArray *titles = [NSArray arrayWithObjects:@"Done", @"Merge", @"Delete", nil];
    SEL actions[3] = { @selector(selectDoneTapped), @selector(mergeSelectedTapped), @selector(deleteSelectedTapped) };
    for (int i = 0; i < 3; i++) {
        UIButton *b = KKPButton(KKPRect(16 + i * ((w - 32) / 3.0), 46, (w - 32) / 3.0 - 8, 52), self, actions[i]);
        b.backgroundColor = i == 2 ? KKPOrange() : KKPCard(); b.layer.cornerRadius = 26;
        [b setTitle:[titles objectAtIndex:i] forState:0];
        [b setTitleColor:i == 2 ? [UIColor blackColor] : [UIColor whiteColor] forState:0];
        b.titleLabel.font = [UIFont systemFontOfSize:17 weight:0.23]; [bar addSubview:b];
    }
    [self.view addSubview:bar]; self.bottomBar = bar;
}
- (void)selectDoneTapped { self.selecting = NO; [self rebuild]; }
- (void)mergeSelectedTapped {
    NSMutableArray *picked = [NSMutableArray array];
    for (NSUInteger i = 0; i < [self.albums count]; i++)
        if ([[self.selAlbums objectAtIndex:i] boolValue]) [picked addObject:[self.albums objectAtIndex:i]];
    if ([picked count] < 2) { KKPAlert(self, @"Merge", @"Select at least two albums to merge."); return; }
    KKPAlbumItem *target = [picked objectAtIndex:0];
    UIAlertController *confirm = [UIAlertController alertControllerWithTitle:@"Merge"
        message:[NSString stringWithFormat:@"Merge %lu albums into \"%@\"? The other albums will be removed, photos are kept.",
                 (unsigned long)[picked count], target.title] preferredStyle:1];
    [confirm addAction:[UIAlertAction actionWithTitle:@"Merge" style:0 handler:^(id a) {
        NSMutableArray *assets = [NSMutableArray array]; NSMutableArray *sources = [NSMutableArray array];
        for (NSUInteger i = 1; i < [picked count]; i++) {
            KKPAlbumItem *src = [picked objectAtIndex:i];
            PHFetchResult *r = [PHAsset fetchAssetsInAssetCollection:src.collection options:nil];
            for (NSUInteger j = 0; j < [r count]; j++) [assets addObject:[r objectAtIndex:j]];
            [sources addObject:src.collection];
        }
        KKPPerform(self, ^{
            if ([assets count] > 0)
                [[PHAssetCollectionChangeRequest changeRequestForAssetCollection:target.collection] addAssets:assets];
            [PHAssetCollectionChangeRequest deleteAssetCollections:sources];
        }, ^{ self.selecting = NO; [self loadData]; });
    }]];
    [confirm addAction:[UIAlertAction actionWithTitle:@"Cancel" style:1 handler:nil]];
    [self presentViewController:confirm animated:YES completion:nil];
}
- (void)deleteSelectedTapped {
    NSMutableArray *cols = [NSMutableArray array]; NSMutableArray *lists = [NSMutableArray array];
    for (NSUInteger i = 0; i < [self.albums count]; i++)
        if ([[self.selAlbums objectAtIndex:i] boolValue]) [cols addObject:[[self.albums objectAtIndex:i] collection]];
    for (NSUInteger i = 0; i < [self.folders count]; i++)
        if ([[self.selFolders objectAtIndex:i] boolValue]) [lists addObject:[self.folders objectAtIndex:i]];
    if ([cols count] == 0 && [lists count] == 0) return;
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"Delete selected?" message:nil preferredStyle:0];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Keep Photos" style:0 handler:^(id a) {
        KKPPerform(self, ^{
            if ([cols count] > 0) [PHAssetCollectionChangeRequest deleteAssetCollections:cols];
            if ([lists count] > 0) [PHCollectionListChangeRequest deleteCollectionLists:lists];
        }, ^{ self.selecting = NO; [self loadData]; });
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Delete All Photos" style:2 handler:^(id a) {
        NSMutableArray *assets = [NSMutableArray array];
        for (NSUInteger i = 0; i < [cols count]; i++) {
            PHFetchResult *r = [PHAsset fetchAssetsInAssetCollection:[cols objectAtIndex:i] options:nil];
            for (NSUInteger j = 0; j < [r count]; j++) [assets addObject:[r objectAtIndex:j]];
        }
        KKPPerform(self, ^{
            if ([assets count] > 0) [PHAssetChangeRequest deleteAssets:assets];
            if ([cols count] > 0) [PHAssetCollectionChangeRequest deleteAssetCollections:cols];
            if ([lists count] > 0) [PHCollectionListChangeRequest deleteCollectionLists:lists];
        }, ^{ self.selecting = NO; [self loadData]; });
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Cancel" style:1 handler:nil]];
    KKPPresentSheet(self, sheet);
}
- (void)recentsTapped {
    __block KKPHomeViewController *weakSelf = self;
    KKPOpenGrid(self, @"Recents", nil, NO, ^{ [weakSelf loadData]; });
}
- (void)favoritesTapped {
    __block KKPHomeViewController *weakSelf = self;
    KKPOpenGrid(self, @"Favorites", nil, YES, ^{ [weakSelf loadData]; });
}
- (void)albumTapped:(UIButton *)sender {
    NSInteger i = sender.tag;
    if (self.selecting) {
        BOOL cur = [[self.selAlbums objectAtIndex:(NSUInteger)i] boolValue];
        [self.selAlbums replaceObjectAtIndex:(NSUInteger)i withObject:[NSNumber numberWithBool:!cur]];
        [self rebuild]; return;
    }
    KKPAlbumItem *item = [self.albums objectAtIndex:(NSUInteger)i];
    __block KKPHomeViewController *weakSelf = self;
    KKPOpenGrid(self, item.title, item.collection, NO, ^{ [weakSelf loadData]; });
}
- (void)folderTapped:(UIButton *)sender {
    NSInteger i = sender.tag;
    if (self.selecting) {
        BOOL cur = [[self.selFolders objectAtIndex:(NSUInteger)i] boolValue];
        [self.selFolders replaceObjectAtIndex:(NSUInteger)i withObject:[NSNumber numberWithBool:!cur]];
        [self rebuild]; return;
    }
    KKPFolderViewController *vc = [[KKPFolderViewController alloc] init];
    vc.folder = [self.folders objectAtIndex:(NSUInteger)i];
    __block KKPHomeViewController *weakSelf = self;
    vc.onChanged = ^{ [weakSelf loadData]; };
    [[self navigationController] pushViewController:vc animated:YES];
}
- (void)emptyTapped {
    KKPEmptyAlbumsViewController *vc = [[KKPEmptyAlbumsViewController alloc] init];
    vc.items = [self.emptyAlbums mutableCopy];
    vc.selected = [NSMutableArray array];
    for (NSUInteger i = 0; i < [vc.items count]; i++) [vc.selected addObject:[NSNumber numberWithBool:YES]];
    __block KKPHomeViewController *weakSelf = self;
    vc.onChanged = ^{ [weakSelf loadData]; };
    [[self navigationController] pushViewController:vc animated:YES];
}
- (void)settingsTapped {
    KKPSettingsViewController *vc = [[KKPSettingsViewController alloc] init];
    __block KKPHomeViewController *weakSelf = self;
    vc.onEmptyCleanup = ^{ [weakSelf emptyTapped]; };
    [[self navigationController] pushViewController:vc animated:YES];
}
- (void)menuTapped {
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:nil message:nil preferredStyle:0];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Select" style:0 handler:^(id a) {
        self.selecting = YES; [self rebuild];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"New Folder" style:0 handler:^(id a) { [self newFolderTapped]; }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"New Album" style:0 handler:^(id a) { [self newAlbumTapped]; }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Settings" style:0 handler:^(id a) { [self settingsTapped]; }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Cancel" style:1 handler:nil]];
    KKPPresentSheet(self, sheet);
}
- (void)newFolderTapped {
    [KKPSharedInput() showIn:self title:@"New Folder" placeholder:@"Enter a name for this folder." initial:nil];
    KKPSharedInput().onSave = ^(NSString *name) {
        KKPPerform(self, ^{ [PHCollectionListChangeRequest creationRequestForCollectionListWithTitle:name]; },
                   ^{ [self loadData]; });
    };
}
- (void)newAlbumTapped {
    [KKPSharedInput() showIn:self title:@"New Album" placeholder:@"Enter a name for this album." initial:nil];
    KKPSharedInput().onSave = ^(NSString *name) {
        KKPPerform(self, ^{ [PHAssetCollectionChangeRequest creationRequestForAssetCollectionWithTitle:name]; },
                   ^{ [self loadData]; });
    };
}
@end

// ---------------- Floating button launcher ----------------
@interface KKPLauncher : NSObject
@property (nonatomic, strong) UIButton *button;
@property (nonatomic, strong) UIWindow *overlay;
@property (nonatomic) NSInteger attempts;
@property (nonatomic) BOOL didAutoOpen;
+ (id)shared;
- (void)install;
@end
@implementation KKPLauncher
+ (id)shared {
    static KKPLauncher *instance = nil;
    if (!instance) instance = [[KKPLauncher alloc] init];
    return instance;
}
- (UIWindow *)keyWindow {
    UIApplication *app = [UIApplication sharedApplication];
    if (!app) return nil;
    UIWindow *fallback = nil;
    for (id scene in [app connectedScenes]) {
        if (![scene respondsToSelector:@selector(windows)]) continue;
        BOOL active = ![scene respondsToSelector:@selector(activationState)] ||
                      [scene activationState] == 0;
        for (UIWindow *win in [scene windows]) {
            if (!win || [win isHidden] || [win windowLevel] != 0) continue;
            if ([win bounds].size.width < 50 || [win bounds].size.height < 50) continue;
            if ([win isKeyWindow] && active) return win;
            if (!fallback && active) fallback = win;
            if (!fallback) fallback = win;
        }
    }
    if (fallback) return fallback;
    // Pre-scene fallback, only if the host OS still provides it.
    if ([app respondsToSelector:@selector(windows)]) {
        for (UIWindow *win in [app windows])
            if (win && ![win isHidden] && [win windowLevel] == 0) return win;
    }
    return nil;
}
- (void)install {
  @try {
    UIWindow *win = [self keyWindow];
    if (!win || ![win rootViewController]) {
        if (self.attempts++ < 30)
            dispatch_after(dispatch_time(0, 1000000000LL), dispatch_get_main_queue(), ^{
                @try { [self install]; }
                @catch (NSException *e) { NSLog(@"[KKP] install error: %@ %@", [e name], [e reason]); }
            });
        return;
    }
    self.attempts = 0;
    if (self.button && [self.button superview] == win) { [win bringSubviewToFront:self.button]; return; }
    if (self.button) [self.button removeFromSuperview];
    CGFloat w = win.bounds.size.width;
    UIButton *b = KKPButton(KKPRect(w - 82, 170, 64, 64), self, @selector(openHome));
    b.tag = 7777;
    b.backgroundColor = KKPGreen();
    b.layer.cornerRadius = 32;
    b.layer.borderWidth = 2;
    b.layer.borderColor = [[UIColor whiteColor] CGColor];
    b.alpha = 0.96;
    [b setTitle:@"KK" forState:0];
    [b setTitleColor:[UIColor blackColor] forState:0];
    b.titleLabel.font = [UIFont systemFontOfSize:22 weight:0.4];
    UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handlePan:)];
    [b addGestureRecognizer:pan];
    [win addSubview:b];
    [win bringSubviewToFront:b];
    self.button = b;
    NSLog(@"[KKP] floating KK button installed");
    static BOOL kkpDidAutoOpen = NO;
    NSLog(@"[KKP] didAutoOpen=%d attempts=%ld", kkpDidAutoOpen, (long)self.attempts);
    if (!kkpDidAutoOpen) {
        kkpDidAutoOpen = YES;
        [self autoOpenAttempt:20];
    }
  } @catch (NSException *e) {
    NSLog(@"[KKP] install error: %@ %@", [e name], [e reason]);
    if (self.attempts++ < 30)
        dispatch_after(dispatch_time(0, 1000000000LL), dispatch_get_main_queue(), ^{ [self install]; });
  }
}
- (void)handlePan:(UIPanGestureRecognizer *)pan {
    UIView *v = [pan view];
    CGPoint t = [pan translationInView:[v superview]];
    v.center = (CGPoint){ v.center.x + t.x, v.center.y + t.y };
    [pan setTranslation:(CGPoint){0, 0} inView:[v superview]];
}
- (BOOL)openHome {
  @try {
    UIWindow *win = [self keyWindow];
    UIViewController *top = [win rootViewController];
    while ([top presentedViewController]) top = [top presentedViewController];
    NSLog(@"[KKP] openHome top=%@ view=%@ window=%@", top, [top view], [[top view] window]);
    if (!top || ![top view] || ![[top view] window]) return NO;
    if ([top isKindOfClass:NSClassFromString(@"UIAlertController")]) return NO;
    if ([top isKindOfClass:NSClassFromString(@"UINavigationController")] &&
        [[[(UINavigationController *)top viewControllers] firstObject] isKindOfClass:NSClassFromString(@"KKPHomeViewController")])
        return YES; // already open
    KKPHomeViewController *root = [[KKPHomeViewController alloc] init];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:root];
    [nav setNavigationBarHidden:YES animated:NO];
    nav.modalPresentationStyle = 0;
    [top presentViewController:nav animated:NO completion:^{
        NSLog(@"[KKP] interface presented, presented=%@", [top presentedViewController]);
    }];
    NSLog(@"[KKP] presentViewController called");
    return YES;
  } @catch (NSException *e) { NSLog(@"[KKP] open error: %@ %@", [e name], [e reason]); return NO; }
}
- (void)autoOpenAttempt:(NSInteger)left {
    NSLog(@"[KKP] autoOpenAttempt left=%ld", (long)left);
    @try {
        if ([self openHome]) return;
    } @catch (NSException *e) { NSLog(@"[KKP] auto-open error: %@ %@", [e name], [e reason]); }
    if (left > 0)
        dispatch_after(dispatch_time(0, 1000000000LL), dispatch_get_main_queue(), ^{
            [self autoOpenAttempt:left - 1];
        });
}
@end

#ifndef KKP_STANDALONE
__attribute__((constructor))
static void KKPInit(void) {
    // v1.2 staged safe start: constructor does no ObjC/UIKit/Foundation work
    // at dyld load time at all. It only schedules C-level dispatch; every
    // ObjC call happens 3 seconds later on the main queue, after the host
    // has finished launching. Install then waits for DidBecomeActive.
    static BOOL started = NO;
    if (started) return;
    started = YES;
    dispatch_after(dispatch_time(0, 3000000000LL), dispatch_get_main_queue(), ^{
        @try {
            NSString *path = [[NSBundle mainBundle] bundlePath];
            if (path && [path hasSuffix:@".appex"]) return;
            NSLog(@"[KKP] dylib v1.9 loaded (iOS 15-27)");
            [[NSNotificationCenter defaultCenter]
                addObserverForName:@"UIApplicationDidBecomeActiveNotification"
                            object:nil queue:nil
                        usingBlock:^(id note) {
                            dispatch_after(dispatch_time(0, 1000000000LL), dispatch_get_main_queue(), ^{
                                @try { [[KKPLauncher shared] install]; }
                                @catch (NSException *e) {
                                    NSLog(@"[KKP] install error: %@ %@", [e name], [e reason]);
                                }
                            });
                        }];
            UIApplication *app = [UIApplication sharedApplication];
            if (app && [app applicationState] == 0)
                [[KKPLauncher shared] install];
        } @catch (NSException *e) {
            NSLog(@"[KKP] init error: %@ %@", [e name], [e reason]);
        }
    });
}

#else
// ---------------- Standalone app entry (KKP_STANDALONE_MAIN) ----------------
extern int UIApplicationMain(int argc, char **argv, id principalClassName, id delegateClassName);
@interface UIWindow (KKPStandalone)
- (void)makeKeyAndVisible;
@end
@interface KKPAppDelegate : NSObject
@property (nonatomic, strong) UIWindow *window;
@end
@implementation KKPAppDelegate
- (BOOL)application:(id)app didFinishLaunchingWithOptions:(id)opts {
    self.window = [[UIWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]];
    KKPHomeViewController *root = [[KKPHomeViewController alloc] init];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:root];
    [nav setNavigationBarHidden:YES animated:NO];
    self.window.rootViewController = nav;
    [self.window makeKeyAndVisible];
    return YES;
}
@end
int main(int argc, char **argv) {
    return UIApplicationMain(argc, argv, nil, @"KKPAppDelegate");
}
#endif
