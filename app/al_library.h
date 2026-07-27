#ifndef ANILIBERTY_LIBRARY_H
#define ANILIBERTY_LIBRARY_H

#import <Foundation/Foundation.h>

typedef enum {
    ALLibraryStatusNone = 0,
    ALLibraryStatusWatchLater = 1,
    ALLibraryStatusWatched = 2,
    ALLibraryStatusWatching = 3
} ALLibraryStatus;

@interface ALLibraryStore : NSObject
+ (NSDictionary *)entryForCode:(NSString *)code;
+ (NSArray *)entriesForStatus:(ALLibraryStatus)status;
+ (ALLibraryStatus)statusForCode:(NSString *)code;
+ (NSInteger)ratingForCode:(NSString *)code;
+ (void)setStatus:(ALLibraryStatus)status forTitle:(NSDictionary *)title;
+ (void)setRating:(NSInteger)rating forTitle:(NSDictionary *)title;
+ (NSArray *)watchingEntries;
+ (NSDictionary *)watchingEntryForCode:(NSString *)code;
+ (void)saveWatchingTitle:(NSDictionary *)title
                   episode:(NSDictionary *)episode
                      time:(NSTimeInterval)time
                  duration:(NSTimeInterval)duration;
@end

#endif
