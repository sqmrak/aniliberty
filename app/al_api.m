#import "al_api.h"

static NSString * const ALPrimaryAPI = @"https://aniliberty.top/api/v1";
static NSString * const ALLegacyAPI = @"https://anilibria.top/api/v1";
static NSString * const ALMirrorAPI = @"https://api.anilibria.app/api/v1";

static NSError *ALError(NSInteger code, NSString *message) {
    return [NSError errorWithDomain:@"AniLibertyError" code:code
                           userInfo:[NSDictionary dictionaryWithObject:message
                                                                forKey:NSLocalizedDescriptionKey]];
}

static NSString *ALEscape(NSString *value) {
    return [value stringByAddingPercentEscapesUsingEncoding:NSUTF8StringEncoding];
}

static NSString *ALSafeTorrentName(NSString *value) {
    NSString *name = [value stringByTrimmingCharactersInSet:
                      [NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (!name.length) name = @"aniliberty";
    NSArray *invalid = [NSArray arrayWithObjects:@"/", @"\\", @":", @"*", @"?",
                        @"\"", @"<", @">", @"|", nil];
    for (NSString *character in invalid)
        name = [name stringByReplacingOccurrencesOfString:character withString:@"_"];
    if (![[name lowercaseString] hasSuffix:@".torrent"])
        name = [name stringByAppendingString:@".torrent"];
    return name;
}

static NSArray *ALList(id root) {
    if ([root isKindOfClass:[NSArray class]]) return root;
    if (![root isKindOfClass:[NSDictionary class]]) return [NSArray array];

    NSDictionary *dictionary = (NSDictionary *)root;
    if ([dictionary objectForKey:@"id"] || [dictionary objectForKey:@"alias"] ||
        [dictionary objectForKey:@"code"] || [dictionary objectForKey:@"names"])
        return [NSArray arrayWithObject:dictionary];

    NSArray *keys = [NSArray arrayWithObjects:@"list", @"data", @"items",
                     @"titles", @"results", @"response", nil];
    for (NSString *key in keys) {
        id nested = [dictionary objectForKey:key];
        if (nested && nested != root) {
            NSArray *list = ALList(nested);
            if (list.count) return list;
        }
    }
    return [NSArray array];
}

@interface ALAPI ()
- (void)requestPath:(NSString *)path completion:(ALAPICompletion)completion;
- (void)requestPath:(NSString *)path baseIndex:(NSUInteger)baseIndex
        completion:(ALAPICompletion)completion;
- (void)finishData:(NSData *)data response:(NSURLResponse *)response
             error:(NSError *)error baseIndex:(NSUInteger)baseIndex
              path:(NSString *)path completion:(ALAPICompletion)completion;
@end

@implementation ALAPI

- (void)requestPath:(NSString *)path completion:(ALAPICompletion)completion {
    [self requestPath:path baseIndex:0 completion:completion];
}

- (void)requestPath:(NSString *)path baseIndex:(NSUInteger)baseIndex
        completion:(ALAPICompletion)completion {
    if (!completion) return;
    NSArray *bases = [NSArray arrayWithObjects:ALPrimaryAPI, ALLegacyAPI, ALMirrorAPI, nil];
    if (baseIndex >= bases.count) {
        completion(nil, ALError(1, @"API недоступен"));
        return;
    }

    NSString *urlString = [[bases objectAtIndex:baseIndex] stringByAppendingString:path];
    NSURL *url = [NSURL URLWithString:urlString];
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url
                                                               cachePolicy:NSURLRequestReloadIgnoringCacheData
                                                           timeoutInterval:20.0];
    [request setValue:@"application/json" forHTTPHeaderField:@"Accept"];
    [request setValue:@"AniLiberty/1.0 (legacy ios)" forHTTPHeaderField:@"User-Agent"];
    [NSURLConnection sendAsynchronousRequest:request queue:[NSOperationQueue mainQueue]
                           completionHandler:^(NSURLResponse *response, NSData *data, NSError *error) {
        NSInteger status = 0;
        if ([response isKindOfClass:[NSHTTPURLResponse class]])
            status = [(NSHTTPURLResponse *)response statusCode];
        if ((error || status >= 400 || !data.length) && baseIndex + 1 < bases.count) {
            [self requestPath:path baseIndex:baseIndex + 1 completion:completion];
            return;
        }
        [self finishData:data response:response error:error baseIndex:baseIndex
                    path:path completion:completion];
    }];
}

- (void)finishData:(NSData *)data response:(NSURLResponse *)response
             error:(NSError *)error baseIndex:(NSUInteger)baseIndex
              path:(NSString *)path completion:(ALAPICompletion)completion {
    NSArray *bases = [NSArray arrayWithObjects:ALPrimaryAPI, ALLegacyAPI, ALMirrorAPI, nil];
    if (error) {
        completion(nil, error);
        return;
    }
    NSInteger status = 0;
    if ([response isKindOfClass:[NSHTTPURLResponse class]])
        status = [(NSHTTPURLResponse *)response statusCode];
    if (status >= 400) {
        NSString *message = [NSString stringWithFormat:@"api returned http %ld", (long)status];
        if (data.length) {
            NSError *error = nil;
            id root = [NSJSONSerialization JSONObjectWithData:data options:NSJSONReadingAllowFragments
                                                        error:&error];
            if ([root isKindOfClass:[NSDictionary class]]) {
                NSDictionary *apiError = [root objectForKey:@"error"];
                NSString *apiMessage = [apiError isKindOfClass:[NSDictionary class]]
                    ? [apiError objectForKey:@"message"] : nil;
                if ([apiMessage isKindOfClass:[NSString class]] && apiMessage.length)
                    message = apiMessage;
            }
        }
        completion(nil, ALError(status, message));
        return;
    }
    if (!data.length) {
        completion(nil, ALError(2, @"Пустой ответ API"));
        return;
    }

    NSError *jsonError = nil;
    id root = [NSJSONSerialization JSONObjectWithData:data options:NSJSONReadingAllowFragments
                                                error:&jsonError];
    if (jsonError || !root) {
        /* html 200 from captive portal -> next host */
        if (baseIndex + 1 < bases.count) {
            [self requestPath:path baseIndex:baseIndex + 1 completion:completion];
            return;
        }
        completion(nil, jsonError ?: ALError(3, @"invalid api response"));
        return;
    }
    NSArray *list = ALList(root);
    if (!list.count && [root isKindOfClass:[NSDictionary class]] &&
        [(NSDictionary *)root objectForKey:@"error"]) {
        if (baseIndex + 1 < bases.count) {
            [self requestPath:path baseIndex:baseIndex + 1 completion:completion];
            return;
        }
        completion(nil, ALError(4, @"API вернул ошибку"));
        return;
    }
    completion(list, nil);
}

- (void)updatesWithCompletion:(ALAPICompletion)completion {
    [self requestPath:@"/anime/releases/latest?limit=30" completion:completion];
}

- (void)search:(NSString *)query completion:(ALAPICompletion)completion {
    NSString *path = [NSString stringWithFormat:@"/app/search/releases?query=%@",
                      ALEscape(query ?: @"")];
    [self requestPath:path completion:completion];
}

- (void)genresWithCompletion:(ALAPICompletion)completion {
    [self requestPath:@"/anime/genres" completion:completion];
}

- (void)catalogWithGenreId:(NSInteger)genreId limit:(NSInteger)limit
                completion:(ALAPICompletion)completion {
    if (limit <= 0) limit = 30;
    /* plain genres= is ignored; filter is f[genres]= */
    NSString *path = [NSString stringWithFormat:
                      @"/anime/catalog/releases?f%%5Bgenres%%5D=%ld&limit=%ld",
                      (long)genreId, (long)limit];
    [self requestPath:path completion:completion];
}

- (void)titleWithCode:(NSString *)code completion:(ALAPICompletion)completion {
    NSString *path = [NSString stringWithFormat:@"/anime/releases/%@", ALEscape(code ?: @"")];
    [self requestPath:path completion:completion];
}

- (void)downloadTorrent:(NSString *)url filename:(NSString *)filename
             completion:(void (^)(NSString *, NSError *))completion {
    if (!url.length) { completion(nil, ALError(5, @"Ссылка на torrent отсутствует")); return; }
    NSURLRequest *request = [NSURLRequest requestWithURL:[NSURL URLWithString:url]
                                             cachePolicy:NSURLRequestReloadIgnoringCacheData
                                         timeoutInterval:60.0];
    [NSURLConnection sendAsynchronousRequest:request queue:[NSOperationQueue mainQueue]
                           completionHandler:^(NSURLResponse *response, NSData *data, NSError *error) {
        NSInteger status = 0;
        if ([response isKindOfClass:[NSHTTPURLResponse class]])
            status = [(NSHTTPURLResponse *)response statusCode];
        if (error || status >= 400 || !data.length) {
            completion(nil, error ?: ALError(6, @"Не удалось загрузить torrent"));
            return;
        }
        NSString *name = ALSafeTorrentName(filename);
        NSString *path = [[NSSearchPathForDirectoriesInDomains(NSDocumentDirectory,
                                                               NSUserDomainMask, YES) objectAtIndex:0]
                          stringByAppendingPathComponent:name];
        NSString *base = [name stringByDeletingPathExtension];
        NSString *extension = [name pathExtension];
        NSUInteger suffix = 2;
        while ([[NSFileManager defaultManager] fileExistsAtPath:path]) {
            NSString *candidate = [NSString stringWithFormat:@"%@ (%lu).%@",
                                   base, (unsigned long)suffix, extension];
            path = [[NSSearchPathForDirectoriesInDomains(NSDocumentDirectory,
                                                          NSUserDomainMask, YES) objectAtIndex:0]
                    stringByAppendingPathComponent:candidate];
            suffix++;
        }
        if (![data writeToFile:path atomically:YES]) {
            completion(nil, ALError(7, @"Не удалось сохранить torrent"));
            return;
        }
        completion(path, nil);
    }];
}

@end
