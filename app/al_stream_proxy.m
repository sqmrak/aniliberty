#import "al_stream_proxy.h"
#import <CoreFoundation/CoreFoundation.h>
#import <sys/socket.h>
#import <netinet/in.h>
#import <arpa/inet.h>
#import <unistd.h>
#include <string.h>

static NSError *ALProxyError(NSInteger code, NSString *message) {
    return [NSError errorWithDomain:@"AniLibertyStreamProxy" code:code
                           userInfo:[NSDictionary dictionaryWithObject:message
                                                                forKey:NSLocalizedDescriptionKey]];
}

@interface ALStreamProxy ()
- (void)handleClient:(CFSocketNativeHandle)fd;
- (void)serveClient:(NSNumber *)fdNumber;
@end

static void ALStreamProxyAccept(CFSocketRef socket, CFSocketCallBackType type,
                                CFDataRef address, const void *data, void *info) {
    (void)socket;
    (void)address;
    if (type != kCFSocketAcceptCallBack || !data || !info) return;
    CFSocketNativeHandle fd = *(const CFSocketNativeHandle *)data;
    [(ALStreamProxy *)info handleClient:fd];
}

@implementation ALStreamProxy

- (id)init {
    self = [super init];
    if (self) {
        _segments = [[NSMutableDictionary alloc] init];
        _requests = dispatch_semaphore_create(1);
    }
    return self;
}

- (BOOL)startServer {
    CFSocketContext context = {0, self, NULL, NULL, NULL};
    _server = CFSocketCreate(kCFAllocatorDefault, PF_INET, SOCK_STREAM, IPPROTO_TCP,
                             kCFSocketAcceptCallBack, ALStreamProxyAccept, &context);
    if (!_server) return NO;

    int yes = 1;
    setsockopt(CFSocketGetNative(_server), SOL_SOCKET, SO_REUSEADDR, &yes, sizeof(yes));
    struct sockaddr_in address;
    memset(&address, 0, sizeof(address));
    address.sin_len = sizeof(address);
    address.sin_family = AF_INET;
    address.sin_port = 0;
    address.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    CFDataRef addressData = CFDataCreate(kCFAllocatorDefault, (const UInt8 *)&address,
                                         sizeof(address));
    CFSocketError socketError = CFSocketSetAddress(_server, addressData);
    CFRelease(addressData);
    if (socketError != kCFSocketSuccess) return NO;

    CFDataRef bound = CFSocketCopyAddress(_server);
    if (!bound || CFDataGetLength(bound) < (CFIndex)sizeof(address)) {
        if (bound) CFRelease(bound);
        return NO;
    }
    const struct sockaddr_in *boundAddress =
        (const struct sockaddr_in *)CFDataGetBytePtr(bound);
    _port = ntohs(boundAddress->sin_port);
    CFRelease(bound);

    _source = CFSocketCreateRunLoopSource(kCFAllocatorDefault, _server, 0);
    if (!_source) return NO;
    CFRunLoopAddSource(CFRunLoopGetMain(), _source, kCFRunLoopCommonModes);
    return YES;
}

- (void)startForURL:(NSString *)url completion:(ALStreamProxyCompletion)completion {
    if (!url.length || !completion) return;
    if (![self startServer]) {
        completion(nil, ALProxyError(1, @"Не удалось запустить локальный поток"));
        return;
    }

    ALStreamProxyCompletion callback = [completion copy];
    ALStreamProxy *proxy = [self retain];
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NSURLRequest *request = [NSURLRequest requestWithURL:[NSURL URLWithString:url]
                                                 cachePolicy:NSURLRequestReloadIgnoringCacheData
                                             timeoutInterval:30.0];
        NSURLResponse *response = nil;
        NSError *error = nil;
        NSData *data = [NSURLConnection sendSynchronousRequest:request
                                             returningResponse:&response error:&error];
        NSInteger status = 0;
        if ([response isKindOfClass:[NSHTTPURLResponse class]])
            status = [(NSHTTPURLResponse *)response statusCode];
        if (error || status >= 400 || !data.length) {
            NSError *result = error ?: ALProxyError(2, @"Не удалось загрузить HLS-плейлист");
            dispatch_async(dispatch_get_main_queue(), ^{
                callback(nil, result);
                [callback release];
                [proxy release];
            });
            return;
        }

        NSString *playlistText = [[[NSString alloc] initWithData:data
                                                         encoding:NSUTF8StringEncoding] autorelease];
        if (!playlistText.length || [playlistText rangeOfString:@"#EXTM3U"].location == NSNotFound) {
            dispatch_async(dispatch_get_main_queue(), ^{
                callback(nil, ALProxyError(3, @"Некорректный HLS-плейлист"));
                [callback release];
                [proxy release];
            });
            return;
        }

        /* master playlist = variants, not segments */
        if ([playlistText rangeOfString:@"#EXT-X-STREAM-INF"].location != NSNotFound) {
            dispatch_async(dispatch_get_main_queue(), ^{
                callback(url, nil);
                [callback release];
                [proxy release];
            });
            return;
        }

        NSMutableString *rewritten = [NSMutableString string];
        NSArray *lines = [playlistText componentsSeparatedByString:@"\n"];
        NSURL *baseURL = [NSURL URLWithString:url];
        NSUInteger segmentNumber = 0;
        for (NSString *line in lines) {
            NSString *clean = [line stringByTrimmingCharactersInSet:
                               [NSCharacterSet whitespaceAndNewlineCharacterSet]];
            if ([clean hasPrefix:@"#EXT-X-VERSION:"])
                clean = @"#EXT-X-VERSION:3";
            if ([clean isEqualToString:@"#EXT-X-INDEPENDENT-SEGMENTS"])
                continue;
            if (clean.length && ![clean hasPrefix:@"#"]) {
                NSURL *segmentURL = [NSURL URLWithString:clean relativeToURL:baseURL];
                if (segmentURL) {
                    NSString *key = [NSString stringWithFormat:@"/segment/%lu.ts",
                                     (unsigned long)segmentNumber++];
                    @synchronized (proxy) {
                        [proxy->_segments setObject:segmentURL.absoluteString forKey:key];
                    }
                    clean = key;
                }
            }
            [rewritten appendString:clean];
            [rewritten appendString:@"\n"];
        }

        NSData *rewrittenData = [rewritten dataUsingEncoding:NSUTF8StringEncoding];
        @synchronized (proxy) {
            [proxy->_playlist release];
            proxy->_playlist = [rewrittenData retain];
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            NSString *local = [NSString stringWithFormat:@"http://127.0.0.1:%lu/playlist.m3u8",
                                (unsigned long)proxy->_port];
            callback(local, nil);
            [callback release];
            [proxy release];
        });
    });
}

- (void)handleClient:(CFSocketNativeHandle)fd {
    int noSignal = 1;
    setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &noSignal, sizeof(noSignal));
    ALStreamProxy *proxy = [self retain];
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        [proxy serveClient:[NSNumber numberWithInt:fd]];
        [proxy release];
    });
}

- (void)serveClient:(NSNumber *)fdNumber {
    int fd = [fdNumber intValue];
    char request[8192];
    ssize_t received = recv(fd, request, sizeof(request) - 1, 0);
    if (received <= 0) {
        close(fd);
        return;
    }
    request[received] = 0;
    NSString *requestText = [NSString stringWithUTF8String:request];
    NSArray *parts = [requestText componentsSeparatedByString:@" "];
    NSString *path = parts.count > 1 ? [parts objectAtIndex:1] : @"/";
    NSRange query = [path rangeOfString:@"?"];
    if (query.location != NSNotFound) path = [path substringToIndex:query.location];

    NSData *body = nil;
    NSString *contentType = @"video/mp2t";
    NSString *remoteURL = nil;
    NSHTTPURLResponse *remoteResponse = nil;
    @synchronized (self) {
        if ([path isEqualToString:@"/playlist.m3u8"]) {
            body = [_playlist retain];
            contentType = @"application/vnd.apple.mpegurl";
        } else {
            remoteURL = [[_segments objectForKey:path] retain];
        }
    }

    if (!body && remoteURL.length) {
        dispatch_semaphore_wait(_requests, DISPATCH_TIME_FOREVER);
        NSMutableURLRequest *remoteRequest = [NSMutableURLRequest requestWithURL:
                                               [NSURL URLWithString:remoteURL]
                                                                     cachePolicy:NSURLRequestReloadIgnoringCacheData
                                                                 timeoutInterval:30.0];
        NSError *error = nil;
        NSURLResponse *response = nil;
        body = [[NSURLConnection sendSynchronousRequest:remoteRequest
                                      returningResponse:&response
                                                  error:&error] retain];
        if ([response isKindOfClass:[NSHTTPURLResponse class]])
            remoteResponse = [(NSHTTPURLResponse *)response retain];
        dispatch_semaphore_signal(_requests);
    }
    [remoteURL release];

    if (body.length) {
        NSString *header = [NSString stringWithFormat:
            @"HTTP/1.1 200 OK\r\nContent-Type: %@\r\nContent-Length: %lu\r\n"
             "Connection: close\r\n\r\n",
            contentType, (unsigned long)body.length];
        send(fd, [header UTF8String], strlen([header UTF8String]), 0);
        const unsigned char *bytes = body.bytes;
        NSUInteger left = body.length;
        while (left) {
            ssize_t sent = send(fd, bytes, left, 0);
            if (sent <= 0) break;
            bytes += sent;
            left -= (NSUInteger)sent;
        }
    } else {
        const char *notFound = "HTTP/1.1 404 Not Found\r\nContent-Length: 0\r\nConnection: close\r\n\r\n";
        send(fd, notFound, strlen(notFound), 0);
    }
    [body release];
    [remoteResponse release];
    close(fd);
}

- (void)stop {
    if (_source) {
        CFRunLoopRemoveSource(CFRunLoopGetMain(), _source, kCFRunLoopCommonModes);
        CFRelease(_source);
        _source = NULL;
    }
    if (_server) {
        CFSocketInvalidate(_server);
        CFRelease(_server);
        _server = NULL;
    }
}

- (void)dealloc {
    [self stop];
    [_playlist release];
    [_segments release];
    if (_requests) dispatch_release(_requests);
    [super dealloc];
}

@end
