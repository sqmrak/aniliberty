#import "al_library.h"
#import "app_common.h"

static NSString * const ALLibraryDefaultsKey = @"aniliberty.library.v1";

static id ALPlistValue(id value) {
    if (!value || value == [NSNull null]) return nil;
    if ([value isKindOfClass:[NSDictionary class]]) {
        NSMutableDictionary *result = [NSMutableDictionary dictionary];
        for (id key in value) {
            id child = ALPlistValue([value objectForKey:key]);
            if (child && [key isKindOfClass:[NSString class]])
                [result setObject:child forKey:key];
        }
        return result;
    }
    if ([value isKindOfClass:[NSArray class]]) {
        NSMutableArray *result = [NSMutableArray array];
        for (id childValue in value) {
            id child = ALPlistValue(childValue);
            if (child) [result addObject:child];
        }
        return result;
    }
    if ([value isKindOfClass:[NSString class]] ||
        [value isKindOfClass:[NSNumber class]] ||
        [value isKindOfClass:[NSData class]] ||
        [value isKindOfClass:[NSDate class]]) return value;
    return nil;
}

@implementation ALLibraryStore

+ (NSMutableDictionary *)entries {
    NSDictionary *saved = [[NSUserDefaults standardUserDefaults]
                           dictionaryForKey:ALLibraryDefaultsKey];
    return saved ? [NSMutableDictionary dictionaryWithDictionary:saved]
                 : [NSMutableDictionary dictionary];
}

+ (NSDictionary *)entryForCode:(NSString *)code {
    if (!code.length) return nil;
    return [[self entries] objectForKey:code];
}

+ (NSArray *)entriesForStatus:(ALLibraryStatus)status {
    NSMutableArray *result = [NSMutableArray array];
    for (NSDictionary *entry in [[self entries] allValues]) {
        NSInteger entryStatus = [[entry objectForKey:@"status"] integerValue];
        BOOL hasProgress = [entry objectForKey:@"episode"] != nil;
        BOOL matches = entryStatus == (NSInteger)status;
        if (status == ALLibraryStatusWatching)
            matches = entryStatus == ALLibraryStatusWatching ||
                      (hasProgress && entryStatus == ALLibraryStatusNone);
        if (matches)
            [result addObject:entry];
    }
    [result sortUsingComparator:^NSComparisonResult(id a, id b) {
        NSString *left = ALString([a objectForKey:@"title"]);
        NSString *right = ALString([b objectForKey:@"title"]);
        return [left localizedCaseInsensitiveCompare:right];
    }];
    return result;
}

+ (ALLibraryStatus)statusForCode:(NSString *)code {
    return (ALLibraryStatus)[[[self entryForCode:code] objectForKey:@"status"] integerValue];
}

+ (NSInteger)ratingForCode:(NSString *)code {
    return [[[self entryForCode:code] objectForKey:@"rating"] integerValue];
}

+ (NSMutableDictionary *)snapshotForTitle:(NSDictionary *)title {
    NSString *code = ALTitleCode(title);
    if (!code.length) return nil;

    NSMutableDictionary *snapshot = [NSMutableDictionary dictionary];
    NSArray *keys = [NSArray arrayWithObjects:@"id", @"alias", @"code", @"name", @"names",
                     @"poster", @"posters", @"year", @"type", @"description", @"announce", nil];
    for (NSString *key in keys) {
        id value = [title objectForKey:key];
        id safeValue = ALPlistValue(value);
        if (safeValue) [snapshot setObject:safeValue forKey:key];
    }
    [snapshot setObject:code forKey:@"code"];
    [snapshot setObject:ALTitleName(title) forKey:@"title"];
    return snapshot;
}

+ (void)saveEntries:(NSDictionary *)entries {
    [[NSUserDefaults standardUserDefaults] setObject:entries forKey:ALLibraryDefaultsKey];
    [[NSUserDefaults standardUserDefaults] synchronize];
}

+ (void)setStatus:(ALLibraryStatus)status forTitle:(NSDictionary *)title {
    NSMutableDictionary *snapshot = [self snapshotForTitle:title];
    if (!snapshot) return;
    NSString *code = [snapshot objectForKey:@"code"];
    NSMutableDictionary *entries = [self entries];
    NSDictionary *old = [entries objectForKey:code];
    if (old) [snapshot addEntriesFromDictionary:old];
    [snapshot setObject:[NSNumber numberWithInteger:status] forKey:@"status"];
    if (status == ALLibraryStatusNone && [[snapshot objectForKey:@"rating"] integerValue] == 0)
        [entries removeObjectForKey:code];
    else
        [entries setObject:snapshot forKey:code];
    [self saveEntries:entries];
}

+ (void)setRating:(NSInteger)rating forTitle:(NSDictionary *)title {
    NSMutableDictionary *snapshot = [self snapshotForTitle:title];
    if (!snapshot) return;
    NSInteger value = MIN(5, MAX(0, rating));
    NSString *code = [snapshot objectForKey:@"code"];
    NSMutableDictionary *entries = [self entries];
    NSDictionary *old = [entries objectForKey:code];
    if (old) [snapshot addEntriesFromDictionary:old];
    [snapshot setObject:[NSNumber numberWithInteger:value] forKey:@"rating"];
    if (value == 0 && [[snapshot objectForKey:@"status"] integerValue] == ALLibraryStatusNone)
        [entries removeObjectForKey:code];
    else
        [entries setObject:snapshot forKey:code];
    [self saveEntries:entries];
}

+ (NSArray *)watchingEntries {
    NSMutableArray *result = [NSMutableArray array];
    for (NSDictionary *entry in [[self entries] allValues]) {
        NSInteger status = [[entry objectForKey:@"status"] integerValue];
        if ([[entry objectForKey:@"episode"] isKindOfClass:[NSDictionary class]] &&
            status != ALLibraryStatusWatchLater && status != ALLibraryStatusWatched)
            [result addObject:entry];
    }
    [result sortUsingComparator:^NSComparisonResult(id a, id b) {
        return [[b objectForKey:@"watchedAt"] compare:[a objectForKey:@"watchedAt"]];
    }];
    return result;
}

+ (NSDictionary *)watchingEntryForCode:(NSString *)code {
    return [self entryForCode:code];
}

+ (void)saveWatchingTitle:(NSDictionary *)title
                   episode:(NSDictionary *)episode
                      time:(NSTimeInterval)time
                  duration:(NSTimeInterval)duration {
    NSMutableDictionary *snapshot = [self snapshotForTitle:title];
    if (!snapshot || ![episode isKindOfClass:[NSDictionary class]]) return;
    NSString *code = [snapshot objectForKey:@"code"];
    NSMutableDictionary *entries = [self entries];
    NSDictionary *old = [entries objectForKey:code];
    if (old) [snapshot addEntriesFromDictionary:old];
    if ([[snapshot objectForKey:@"status"] integerValue] == ALLibraryStatusNone)
        [snapshot setObject:[NSNumber numberWithInteger:ALLibraryStatusWatching]
                     forKey:@"status"];
    [snapshot setObject:episode forKey:@"episode"];
    [snapshot setObject:[NSNumber numberWithDouble:MAX(0.0, time)] forKey:@"playbackTime"];
    [snapshot setObject:[NSNumber numberWithDouble:MAX(0.0, duration)] forKey:@"duration"];
    [snapshot setObject:[NSDate date] forKey:@"watchedAt"];
    [entries setObject:snapshot forKey:code];
    [self saveEntries:entries];
}

@end
