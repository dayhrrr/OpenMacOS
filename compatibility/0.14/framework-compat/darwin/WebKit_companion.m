/* WebKit companion: navigation history, URL/title, back-forward list objects. */
#import <Foundation/Foundation.h>
#include "omw_compat.h"

@interface WKBackForwardListItem : NSObject
@property (readonly, copy) NSURL *URL;
@property (readonly, copy) NSString *title;
@property (readonly, copy) NSURL *initialURL;
@end
@implementation WKBackForwardListItem {
    NSURL *_URL;
    NSString *_title;
}
- (instancetype)initWithURL:(NSURL *)url title:(NSString *)title {
    self = [super init];
    if (self) { _URL = [url copy]; _title = [title copy]; }
    return self;
}
- (NSURL *)URL { return _URL; }
- (NSURL *)initialURL { return _URL; }
- (NSString *)title { return _title; }
@end

@interface WKBackForwardList : NSObject {
    omw_web_history *_hist;
    NSMutableArray *_items;
}
- (WKBackForwardListItem *)currentItem;
- (WKBackForwardListItem *)backItem;
- (WKBackForwardListItem *)forwardItem;
- (void)omw_loadURL:(NSURL *)url title:(NSString *)title;
- (BOOL)omw_goBack;
- (BOOL)omw_goForward;
@end

@implementation WKBackForwardList
- (instancetype)init {
    self = [super init];
    if (self) {
        _hist = omw_web_history_create();
        _items = [NSMutableArray array];
    }
    return self;
}
- (void)dealloc { omw_web_history_destroy(_hist); }
- (void)omw_loadURL:(NSURL *)url title:(NSString *)title {
    omw_web_history_load(_hist, url.absoluteString.UTF8String, title.UTF8String);
    WKBackForwardListItem *item = [[WKBackForwardListItem alloc] initWithURL:url title:title ?: @""];
    /* drop forward items */
    NSInteger idx = (NSInteger)_items.count - 1;
    (void)idx;
    [_items addObject:item];
}
- (BOOL)omw_goBack { return omw_web_history_go_back(_hist) == 0; }
- (BOOL)omw_goForward { return omw_web_history_go_forward(_hist) == 0; }
- (WKBackForwardListItem *)currentItem { return _items.lastObject; }
- (WKBackForwardListItem *)backItem {
    return _items.count >= 2 ? _items[_items.count - 2] : nil;
}
- (WKBackForwardListItem *)forwardItem { return nil; }
- (NSArray *)backList {
    if (_items.count <= 1) return @[];
    return [_items subarrayWithRange:NSMakeRange(0, _items.count - 1)];
}
- (NSArray *)forwardList { return @[]; }
@end

@interface WKNavigationAction : NSObject
@property (readonly, copy) NSURLRequest *request;
@property (readonly) NSInteger navigationType;
@end
@implementation WKNavigationAction {
    NSURLRequest *_request;
}
- (instancetype)initWithRequest:(NSURLRequest *)r { self = [super init]; if (self) _request = [r copy]; return self; }
- (NSURLRequest *)request { return _request; }
- (NSInteger)navigationType { return 0; }
@end

@interface WKFrameInfo : NSObject
@property (readonly, getter=isMainFrame) BOOL mainFrame;
@property (readonly, copy) NSURLRequest *request;
@end
@implementation WKFrameInfo {
    NSURLRequest *_request;
    BOOL _main;
}
- (instancetype)initWithRequest:(NSURLRequest *)r main:(BOOL)m { self = [super init]; if (self) { _request = [r copy]; _main = m; } return self; }
- (BOOL)isMainFrame { return _main; }
- (NSURLRequest *)request { return _request; }
@end
