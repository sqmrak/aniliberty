#import <Foundation/Foundation.h>
#include <dispatch/dispatch.h>

typedef void (^ALStreamProxyCompletion)(NSString *localURL, NSError *error);

@interface ALStreamProxy : NSObject {
    CFSocketRef _server;
    CFRunLoopSourceRef _source;
    NSUInteger _port;
    NSData *_playlist;
    NSMutableDictionary *_segments;
    dispatch_semaphore_t _requests;
}
- (void)startForURL:(NSString *)url completion:(ALStreamProxyCompletion)completion;
- (void)stop;
@end
