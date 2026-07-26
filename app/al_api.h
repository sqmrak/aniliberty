#ifndef ANILIBRIA_API_H
#define ANILIBRIA_API_H

#import <Foundation/Foundation.h>

typedef void (^ALAPICompletion)(id object, NSError *error);

@interface ALAPI : NSObject
- (void)updatesWithCompletion:(ALAPICompletion)completion;
- (void)search:(NSString *)query completion:(ALAPICompletion)completion;
- (void)genresWithCompletion:(ALAPICompletion)completion;
- (void)catalogWithGenreId:(NSInteger)genreId limit:(NSInteger)limit
                completion:(ALAPICompletion)completion;
- (void)titleWithCode:(NSString *)code completion:(ALAPICompletion)completion;
- (void)downloadTorrent:(NSString *)url filename:(NSString *)filename
             completion:(void (^)(NSString *path, NSError *error))completion;
@end

#endif
