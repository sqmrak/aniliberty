#import "title_vc.h"
#import "app_common.h"
#import "al_theme.h"
#import "al_api.h"
#import "al_stream_proxy.h"
#import "al_library.h"
#import <MediaPlayer/MediaPlayer.h>
#include <math.h>

static UIImage *ALPlayerTrackImage(UIColor *color) {
    CGSize size = CGSizeMake(8.0f, 4.0f);
    UIGraphicsBeginImageContextWithOptions(size, NO, 0.0f);
    UIBezierPath *path = [UIBezierPath bezierPathWithRoundedRect:
                          CGRectMake(0, 0, size.width, size.height)
                                                   cornerRadius:2.0f];
    [color setFill];
    [path fill];
    UIImage *image = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return [image resizableImageWithCapInsets:UIEdgeInsetsMake(0, 3, 0, 3)];
}

static NSString *ALPlayerTimeString(NSTimeInterval time) {
    if (!isfinite(time) || time < 0) return @"--:--";
    NSInteger total = (NSInteger)floor(time);
    NSInteger seconds = total % 60;
    NSInteger minutes = (total / 60) % 60;
    NSInteger hours = total / 3600;
    if (hours > 0)
        return [NSString stringWithFormat:@"%ld:%02ld:%02ld",
                (long)hours, (long)minutes, (long)seconds];
    return [NSString stringWithFormat:@"%ld:%02ld", (long)minutes, (long)seconds];
}

/* skip non-dict api values */
static id ALDictValue(id root, NSString *key) {
    if (![root isKindOfClass:[NSDictionary class]] || !key.length) return nil;
    id value = [root objectForKey:key];
    return value == [NSNull null] ? nil : value;
}

static NSNumber *ALNumberValue(id value) {
    if ([value isKindOfClass:[NSNumber class]]) return value;
    if ([value isKindOfClass:[NSString class]] && [value length])
        return [NSNumber numberWithDouble:[value doubleValue]];
    return [NSNumber numberWithDouble:0];
}

@interface ALPlayerViewController : UIViewController {
    NSString *_sourceURL;
    NSString *_localURL;
    NSDictionary *_titleData;
    NSMutableArray *_episodes;
    NSUInteger _episodeIndex;
    ALStreamProxy *_proxy;
    MPMoviePlayerViewController *_movieController;
    UILabel *_status;
    NSTimeInterval _savedPlaybackTime;
    BOOL _resumeAfterActivation;
    BOOL _didRestorePosition;
    BOOL _isRebuilding;
    UIView *_controlsBar;
    UIButton *_rewindButton;
    UIButton *_playButton;
    UIButton *_forwardButton;
    UIButton *_openingButton;
    UIButton *_endingButton;
    UIButton *_exitButton;
    UILabel *_elapsedLabel;
    UILabel *_durationLabel;
    UILabel *_feedbackLabel;
    UIView *_gestureOverlay;
    UISlider *_progressSlider;
    NSTimer *_controlsTimer;
    NSTimer *_controlsHideTimer;
    UITapGestureRecognizer *_screenTapGesture;
    UITapGestureRecognizer *_doubleTapGesture;
    BOOL _isSeeking;
    BOOL _wasPlayingBeforeSeek;
    BOOL _didTryDirectFallback;
    BOOL _didEnterBackground;
    NSUInteger _streamGeneration;
}
- (id)initWithTitle:(NSDictionary *)title episodes:(NSArray *)episodes index:(NSUInteger)index;
- (id)initWithTitle:(NSDictionary *)title episodes:(NSArray *)episodes index:(NSUInteger)index
        restoreTime:(NSTimeInterval)restoreTime;
- (void)startStreamWithRestoreTime:(NSTimeInterval)restoreTime
                          autoplay:(BOOL)autoplay;
- (void)startMovieWithURL:(NSString *)localURL
              restoreTime:(NSTimeInterval)restoreTime
                 autoplay:(BOOL)autoplay;
- (void)recoverMovieAfterActivation;
- (void)restartMovieWithURL:(NSString *)url;
- (void)installMovieControls;
- (void)layoutMovieControls;
- (void)removeMovieControls;
- (void)showMovieControls;
- (void)hideMovieControls;
- (void)scheduleControlsHide;
- (void)updatePlayerControls;
- (void)showPlayerFeedback:(NSString *)text;
- (void)hidePlayerFeedback;
- (void)exitTapped:(id)sender;
- (void)screenTapped:(id)sender;
- (void)doubleTapTapped:(id)sender;
- (void)playPauseTapped:(id)sender;
- (void)rewindTapped:(id)sender;
- (void)forwardTapped:(id)sender;
- (void)playEpisodeAtIndex:(NSUInteger)index;
- (void)playNextEpisodeAfterFinish;
- (void)skipOpeningTapped:(id)sender;
- (void)skipEndingTapped:(id)sender;
- (void)sliderTouchDown:(id)sender;
- (void)sliderChanged:(id)sender;
- (void)sliderTouchUp:(id)sender;
- (void)teardownMovieController;
- (BOOL)isLiveMovie:(id)movie;
- (CGSize)movieLayoutSize;
@end

@implementation ALPlayerViewController

- (id)initWithTitle:(NSDictionary *)title episodes:(NSArray *)episodes index:(NSUInteger)index {
    return [self initWithTitle:title episodes:episodes index:index restoreTime:0];
}

- (id)initWithTitle:(NSDictionary *)title episodes:(NSArray *)episodes index:(NSUInteger)index
        restoreTime:(NSTimeInterval)restoreTime {
    self = [super init];
    if (self) {
        _titleData = [title retain];
        _episodes = [episodes mutableCopy];
        _episodeIndex = _episodes.count ? MIN(index, _episodes.count - 1) : 0;
        if (_episodes.count)
            _sourceURL = [ALLink([[_episodes objectAtIndex:_episodeIndex] objectForKey:@"hls"]) copy];
        _savedPlaybackTime = MAX(0.0, restoreTime);
        _resumeAfterActivation = YES;
        self.hidesBottomBarWhenPushed = YES;
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"просмотр";
    self.view.backgroundColor = [UIColor blackColor];

    _status = [[UILabel alloc] initWithFrame:self.view.bounds];
    _status.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _status.backgroundColor = [UIColor blackColor];
    _status.textColor = [UIColor whiteColor];
    _status.textAlignment = NSTextAlignmentCenter;
    _status.numberOfLines = 0;
    _status.text = @"загрузка видео";
    [self.view addSubview:_status];

    [self startStreamWithRestoreTime:_savedPlaybackTime autoplay:YES];

    NSNotificationCenter *center = [NSNotificationCenter defaultCenter];
    [center addObserver:self selector:@selector(applicationWillResignActive:)
                   name:UIApplicationWillResignActiveNotification object:nil];
    [center addObserver:self selector:@selector(applicationDidBecomeActive:)
                   name:UIApplicationDidBecomeActiveNotification object:nil];
    [center addObserver:self selector:@selector(applicationDidEnterBackground:)
                   name:UIApplicationDidEnterBackgroundNotification object:nil];
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [[UIApplication sharedApplication] setStatusBarHidden:YES withAnimation:UIStatusBarAnimationNone];
    [self.navigationController setNavigationBarHidden:YES animated:NO];
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [[UIApplication sharedApplication] setStatusBarHidden:NO withAnimation:UIStatusBarAnimationNone];
    [self.navigationController setNavigationBarHidden:NO animated:NO];
}

- (void)startStreamWithRestoreTime:(NSTimeInterval)restoreTime
                          autoplay:(BOOL)autoplay {
    [_proxy stop];
    [_proxy release];
    _proxy = [[ALStreamProxy alloc] init];
    _didTryDirectFallback = NO;
    NSUInteger generation = ++_streamGeneration;
    NSString *sourceURL = [ALAbsoluteURL(_sourceURL) copy];
    _status.hidden = NO;
    _status.text = restoreTime > 0 ? @"возобновление видео" : @"загрузка видео";
    [_proxy startForURL:sourceURL completion:^(NSString *localURL, NSError *error) {
        if (generation != _streamGeneration) return;
        if (error || !localURL.length) {
            if (!_didTryDirectFallback && _sourceURL.length) {
                _didTryDirectFallback = YES;
                _status.text = @"повторная загрузка видео";
                [self startMovieWithURL:ALAbsoluteURL(_sourceURL)
                            restoreTime:restoreTime autoplay:autoplay];
                return;
            }
            _status.text = [NSString stringWithFormat:@"видео недоступно\n%@",
                            [error localizedDescription] ?: @"ошибка потока"];
            return;
        }
        [self startMovieWithURL:localURL restoreTime:restoreTime autoplay:autoplay];
    }];
    [sourceURL release];
}

- (BOOL)isLiveMovie:(id)movie {
    return _movieController && movie && movie == _movieController.moviePlayer;
}

- (void)teardownMovieController {
    [NSObject cancelPreviousPerformRequestsWithTarget:self
                                             selector:@selector(playAfterSeek)
                                               object:nil];
    [NSObject cancelPreviousPerformRequestsWithTarget:self
                                             selector:@selector(playNextEpisodeAfterFinish)
                                               object:nil];
    [NSObject cancelPreviousPerformRequestsWithTarget:self
                                             selector:@selector(recoverMovieAfterActivation)
                                               object:nil];
    [self removeMovieControls];
    MPMoviePlayerController *oldMovie = _movieController.moviePlayer;
    if (oldMovie) {
        NSNotificationCenter *center = [NSNotificationCenter defaultCenter];
        [center removeObserver:self name:MPMoviePlayerLoadStateDidChangeNotification
                        object:oldMovie];
        [center removeObserver:self name:MPMoviePlayerPlaybackDidFinishNotification
                        object:oldMovie];
        @try { [oldMovie stop]; } @catch (NSException *exception) { (void)exception; }
    }
    if (_movieController) {
        [_movieController.view removeFromSuperview];
        [_movieController release];
        _movieController = nil;
    }
}

- (void)startMovieWithURL:(NSString *)localURL {
    [self startMovieWithURL:localURL restoreTime:0 autoplay:YES];
}

- (void)startMovieWithURL:(NSString *)localURL
              restoreTime:(NSTimeInterval)restoreTime
                 autoplay:(BOOL)autoplay {
    if (!localURL.length) return;
    if (_movieController) [self teardownMovieController];

    [_localURL release];
    _localURL = [localURL copy];
    _savedPlaybackTime = restoreTime;
    _resumeAfterActivation = autoplay;
    _didRestorePosition = restoreTime <= 0;

    _movieController = [[MPMoviePlayerViewController alloc]
                        initWithContentURL:[NSURL URLWithString:localURL]];
    if (!_movieController) return;
    MPMoviePlayerController *movie = _movieController.moviePlayer;
    movie.movieSourceType = MPMovieSourceTypeStreaming;
    /* own buttons: system overlay can show a stale play icon */
    movie.controlStyle = MPMovieControlStyleNone;
    movie.scalingMode = MPMovieScalingModeAspectFit;
    movie.shouldAutoplay = restoreTime <= 0 && autoplay;
    movie.useApplicationAudioSession = YES;
    movie.view.backgroundColor = [UIColor blackColor];
    /* embed player so we own rotation/layout */
    movie.view.frame = self.view.bounds;
    movie.view.autoresizingMask = UIViewAutoresizingFlexibleWidth |
                                  UIViewAutoresizingFlexibleHeight;
    [self.view addSubview:movie.view];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(movieLoadStateChanged:)
                                                 name:MPMoviePlayerLoadStateDidChangeNotification
                                               object:movie];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(movieFinished:)
                                                 name:MPMoviePlayerPlaybackDidFinishNotification
                                               object:movie];
    [self installMovieControls];
    [self layoutMovieControls];
    [movie prepareToPlay];
}

- (void)installMovieControls {
    if (_controlsBar || !_movieController) return;

    UIView *movieView = _movieController.view;
    CGFloat height = 94.0f;
    _controlsBar = [[UIView alloc] initWithFrame:CGRectMake(0,
                                                              movieView.bounds.size.height - height,
                                                              movieView.bounds.size.width,
                                                              height)];
    _controlsBar.autoresizingMask = UIViewAutoresizingFlexibleWidth |
                                    UIViewAutoresizingFlexibleTopMargin;
    _controlsBar.backgroundColor = [UIColor colorWithWhite:0.0f alpha:0.48f];
    [movieView addSubview:_controlsBar];

    _gestureOverlay = [[UIView alloc] initWithFrame:movieView.bounds];
    _gestureOverlay.autoresizingMask = UIViewAutoresizingFlexibleWidth |
                                       UIViewAutoresizingFlexibleHeight;
    _gestureOverlay.backgroundColor = [UIColor clearColor];
    [movieView insertSubview:_gestureOverlay belowSubview:_controlsBar];

    _progressSlider = [[UISlider alloc] initWithFrame:CGRectMake(28, 6,
                                                                   movieView.bounds.size.width - 56,
                                                                   20)];
    /* light track for contrast on dark video */
    [_progressSlider setMinimumTrackImage:ALPlayerTrackImage([UIColor whiteColor])
                                  forState:UIControlStateNormal];
    [_progressSlider setMaximumTrackImage:ALPlayerTrackImage(
        [UIColor colorWithWhite:1.0f alpha:0.72f]) forState:UIControlStateNormal];
    _progressSlider.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [_progressSlider addTarget:self action:@selector(sliderTouchDown:)
              forControlEvents:UIControlEventTouchDown];
    [_progressSlider addTarget:self action:@selector(sliderChanged:)
              forControlEvents:UIControlEventValueChanged];
    [_progressSlider addTarget:self action:@selector(sliderTouchUp:)
              forControlEvents:UIControlEventTouchUpInside |
                               UIControlEventTouchUpOutside |
                               UIControlEventTouchCancel];
    [_controlsBar addSubview:_progressSlider];

    _elapsedLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _elapsedLabel.backgroundColor = [UIColor clearColor];
    _elapsedLabel.textColor = [UIColor whiteColor];
    _elapsedLabel.font = [UIFont systemFontOfSize:12.0f];
    _elapsedLabel.textAlignment = NSTextAlignmentLeft;
    _elapsedLabel.text = @"0:00";
    [_controlsBar addSubview:_elapsedLabel];

    _durationLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _durationLabel.backgroundColor = [UIColor clearColor];
    _durationLabel.textColor = [UIColor whiteColor];
    _durationLabel.font = [UIFont systemFontOfSize:12.0f];
    _durationLabel.textAlignment = NSTextAlignmentRight;
    _durationLabel.text = @"--:--";
    [_controlsBar addSubview:_durationLabel];

    _feedbackLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _feedbackLabel.backgroundColor = [UIColor colorWithWhite:0.0f alpha:0.72f];
    _feedbackLabel.textColor = [UIColor whiteColor];
    _feedbackLabel.textAlignment = NSTextAlignmentCenter;
    _feedbackLabel.contentMode = UIViewContentModeCenter;
    _feedbackLabel.font = [UIFont boldSystemFontOfSize:16.0f];
    _feedbackLabel.adjustsFontSizeToFitWidth = YES;
    _feedbackLabel.minimumFontSize = 12.0f;
    _feedbackLabel.numberOfLines = 1;
    _feedbackLabel.layer.cornerRadius = 7.0f;
    _feedbackLabel.clipsToBounds = YES;
    _feedbackLabel.hidden = YES;
    [movieView addSubview:_feedbackLabel];

    _rewindButton = [[UIButton buttonWithType:UIButtonTypeCustom] retain];
    _rewindButton.adjustsImageWhenHighlighted = NO;
    _rewindButton.imageView.contentMode = UIViewContentModeScaleAspectFit;
    [_rewindButton setImage:[UIImage imageNamed:@"player-previous.png"]
                   forState:UIControlStateNormal];
    _rewindButton.accessibilityLabel = @"предыдущая серия";
    [_rewindButton addTarget:self action:@selector(rewindTapped:)
            forControlEvents:UIControlEventTouchUpInside];
    _rewindButton.autoresizingMask = UIViewAutoresizingFlexibleRightMargin;
    [_controlsBar addSubview:_rewindButton];

    _playButton = [[UIButton buttonWithType:UIButtonTypeCustom] retain];
    _playButton.adjustsImageWhenHighlighted = NO;
    _playButton.imageView.contentMode = UIViewContentModeScaleAspectFit;
    [_playButton setImage:[UIImage imageNamed:@"player-play.png"]
                 forState:UIControlStateNormal];
    _playButton.accessibilityLabel = @"воспроизвести";
    [_playButton addTarget:self action:@selector(playPauseTapped:)
          forControlEvents:UIControlEventTouchUpInside];
    _playButton.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin |
                                   UIViewAutoresizingFlexibleRightMargin;
    [_controlsBar addSubview:_playButton];

    _forwardButton = [[UIButton buttonWithType:UIButtonTypeCustom] retain];
    _forwardButton.adjustsImageWhenHighlighted = NO;
    _forwardButton.imageView.contentMode = UIViewContentModeScaleAspectFit;
    [_forwardButton setImage:[UIImage imageNamed:@"player-next.png"]
                    forState:UIControlStateNormal];
    _forwardButton.accessibilityLabel = @"следующая серия";
    [_forwardButton addTarget:self action:@selector(forwardTapped:)
              forControlEvents:UIControlEventTouchUpInside];
    _forwardButton.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
    [_controlsBar addSubview:_forwardButton];

    _openingButton = [ALButton(@"Опенинг") retain];
    _openingButton.titleLabel.font = [UIFont boldSystemFontOfSize:11.0f];
    [_openingButton addTarget:self action:@selector(skipOpeningTapped:)
             forControlEvents:UIControlEventTouchUpInside];
    [_controlsBar addSubview:_openingButton];

    _endingButton = [ALButton(@"Эндинг") retain];
    _endingButton.titleLabel.font = [UIFont boldSystemFontOfSize:11.0f];
    [_endingButton addTarget:self action:@selector(skipEndingTapped:)
             forControlEvents:UIControlEventTouchUpInside];
    [_controlsBar addSubview:_endingButton];

    _screenTapGesture = [[UITapGestureRecognizer alloc] initWithTarget:self
                                                                  action:@selector(screenTapped:)];
    _screenTapGesture.numberOfTapsRequired = 1;
    _screenTapGesture.cancelsTouchesInView = NO;
    [_gestureOverlay addGestureRecognizer:_screenTapGesture];

    _doubleTapGesture = [[UITapGestureRecognizer alloc] initWithTarget:self
                                                                  action:@selector(doubleTapTapped:)];
    _doubleTapGesture.numberOfTapsRequired = 2;
    _doubleTapGesture.cancelsTouchesInView = NO;
    [_gestureOverlay addGestureRecognizer:_doubleTapGesture];
    [_screenTapGesture requireGestureRecognizerToFail:_doubleTapGesture];

    _exitButton = [ALButton(@"Назад") retain];
    _exitButton.frame = CGRectMake(10, 28, 64, 36);
    _exitButton.autoresizingMask = UIViewAutoresizingFlexibleRightMargin |
                                   UIViewAutoresizingFlexibleBottomMargin;
    [_exitButton addTarget:self action:@selector(exitTapped:)
          forControlEvents:UIControlEventTouchUpInside];
    [movieView addSubview:_exitButton];

    _controlsTimer = [[NSTimer scheduledTimerWithTimeInterval:0.25
                                                        target:self
                                                      selector:@selector(updatePlayerControls)
                                                      userInfo:nil
                                                       repeats:YES] retain];
    [self layoutMovieControls];
    [self updatePlayerControls];
    [self showMovieControls];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    [self layoutMovieControls];
}

- (void)willAnimateRotationToInterfaceOrientation:(UIInterfaceOrientation)orientation
                                         duration:(NSTimeInterval)duration {
    (void)orientation; (void)duration;
    [self layoutMovieControls];
}

- (void)didRotateFromInterfaceOrientation:(UIInterfaceOrientation)orientation {
    (void)orientation;
    [self layoutMovieControls];
}

- (CGSize)movieLayoutSize {
    /* host bounds, else oriented screen size */
    CGSize size = self.view.bounds.size;
    if (size.width >= 2.0f && size.height >= 2.0f) return size;
    if (_movieController.view) {
        size = _movieController.view.bounds.size;
        if (size.width >= 2.0f && size.height >= 2.0f) return size;
    }
    CGSize screen = [[UIScreen mainScreen] bounds].size;
    UIInterfaceOrientation o = [[UIApplication sharedApplication] statusBarOrientation];
    if (UIInterfaceOrientationIsLandscape(o)) {
        return CGSizeMake(MAX(screen.width, screen.height), MIN(screen.width, screen.height));
    }
    return CGSizeMake(MIN(screen.width, screen.height), MAX(screen.width, screen.height));
}

- (void)layoutMovieControls {
    if (!_movieController || !_controlsBar) return;
    UIView *movieView = _movieController.view;
    if (!movieView) return;
    movieView.frame = self.view.bounds;
    CGSize size = [self movieLayoutSize];
    CGFloat width = MAX(1.0f, size.width);
    CGFloat fullHeight = MAX(1.0f, size.height);
    CGFloat height = 94.0f;
    _controlsBar.frame = CGRectMake(0, fullHeight - height, width, height);
    if (_gestureOverlay) _gestureOverlay.frame = CGRectMake(0, 0, width, fullHeight);
    if (_progressSlider) _progressSlider.frame = CGRectMake(28, 6, MAX(80.0f, width - 56), 20);
    if (_elapsedLabel) _elapsedLabel.frame = CGRectMake(14, 25, 64, 18);
    /* duration label on the right of the slider */
    if (_durationLabel) _durationLabel.frame = CGRectMake(width - 78, 25, 64, 18);
    CGFloat feedbackWidth = MIN(210.0f, MAX(160.0f, width - 40.0f));
    if (_feedbackLabel)
        _feedbackLabel.frame = CGRectMake(floorf((width - feedbackWidth) / 2.0f),
                                          floorf((fullHeight - 42.0f) / 2.0f),
                                          feedbackWidth, 42.0f);
    if (_rewindButton) _rewindButton.frame = CGRectMake(14, 47, 48, 44);
    if (_playButton) _playButton.frame = CGRectMake(floorf((width - 58) / 2.0f), 42, 58, 50);
    if (_forwardButton) _forwardButton.frame = CGRectMake(width - 62, 47, 48, 44);
    if (_openingButton) _openingButton.frame = CGRectMake(68, 54, 74, 28);
    if (_endingButton) _endingButton.frame = CGRectMake(width - 142, 54, 74, 28);
    if (_exitButton) _exitButton.frame = CGRectMake(10, 28, 64, 36);
}

- (void)showMovieControls {
    if (!_controlsBar) return;
    _controlsBar.hidden = NO;
    _exitButton.hidden = NO;
    [self scheduleControlsHide];
}

- (void)hideMovieControls {
    if (!_controlsBar || _isSeeking) return;
    _controlsBar.hidden = YES;
    _exitButton.hidden = YES;
}

- (void)scheduleControlsHide {
    [_controlsHideTimer invalidate];
    [_controlsHideTimer release];
    _controlsHideTimer = [[NSTimer scheduledTimerWithTimeInterval:3.0
                                                            target:self
                                                          selector:@selector(hideMovieControls)
                                                          userInfo:nil
                                                           repeats:NO] retain];
}

- (void)removeMovieControls {
    [_controlsTimer invalidate];
    [_controlsTimer release];
    _controlsTimer = nil;
    [_progressSlider removeFromSuperview];
    [_rewindButton removeFromSuperview];
    [_playButton removeFromSuperview];
    [_forwardButton removeFromSuperview];
    [_openingButton removeFromSuperview];
    [_endingButton removeFromSuperview];
    [_exitButton removeFromSuperview];
    [_elapsedLabel removeFromSuperview];
    [_durationLabel removeFromSuperview];
    [_feedbackLabel removeFromSuperview];
    [_gestureOverlay removeGestureRecognizer:_screenTapGesture];
    [_gestureOverlay removeGestureRecognizer:_doubleTapGesture];
    [_progressSlider release];
    [_rewindButton release];
    [_playButton release];
    [_forwardButton release];
    [_openingButton release];
    [_endingButton release];
    [_exitButton release];
    [_elapsedLabel release];
    [_durationLabel release];
    [_feedbackLabel release];
    [_gestureOverlay release];
    [_screenTapGesture release];
    [_doubleTapGesture release];
    [_controlsHideTimer invalidate];
    [_controlsHideTimer release];
    _progressSlider = nil;
    _rewindButton = nil;
    _playButton = nil;
    _forwardButton = nil;
    _openingButton = nil;
    _endingButton = nil;
    _exitButton = nil;
    _elapsedLabel = nil;
    _durationLabel = nil;
    _feedbackLabel = nil;
    _gestureOverlay = nil;
    _screenTapGesture = nil;
    _doubleTapGesture = nil;
    _controlsHideTimer = nil;
    [_controlsBar removeFromSuperview];
    [_controlsBar release];
    _controlsBar = nil;
}

- (void)updatePlayerControls {
    if (!_movieController || !_controlsBar || !_playButton) return;
    /* reflow on host rotate */
    CGSize want = [self movieLayoutSize];
    if (fabsf((float)(_controlsBar.bounds.size.width - want.width)) > 1.0f)
        [self layoutMovieControls];
    MPMoviePlayerController *movie = _movieController.moviePlayer;
    if (!movie) return;
    BOOL playing = movie.playbackState == MPMoviePlaybackStatePlaying;
    [_playButton setImage:[UIImage imageNamed:playing ? @"player-pause.png" : @"player-play.png"]
                 forState:UIControlStateNormal];
    _playButton.accessibilityLabel = playing ? @"пауза" : @"воспроизвести";

    NSTimeInterval duration = movie.duration;
    NSTimeInterval current = movie.currentPlaybackTime;
    _elapsedLabel.text = ALPlayerTimeString(current);
    _durationLabel.text = ALPlayerTimeString(duration);
    if (!_isSeeking && isfinite(duration) && duration > 0 &&
        isfinite(current) && current >= 0) {
        _progressSlider.value = (float)MIN(1.0, MAX(0.0, current / duration));
    }
    NSDictionary *episode = _episodeIndex < _episodes.count ? [_episodes objectAtIndex:_episodeIndex] : nil;
    NSTimeInterval openingStart = [[episode objectForKey:@"openingStart"] doubleValue];
    NSTimeInterval openingStop = [[episode objectForKey:@"openingStop"] doubleValue];
    NSTimeInterval endingStart = [[episode objectForKey:@"endingStart"] doubleValue];
    NSTimeInterval endingStop = [[episode objectForKey:@"endingStop"] doubleValue];
    _openingButton.hidden = !(openingStop > openingStart &&
                              current >= openingStart && current < openingStop - 0.5);
    _endingButton.hidden = !(endingStop > endingStart &&
                             current >= endingStart && current < endingStop - 0.5);
}

- (void)showPlayerFeedback:(NSString *)text {
    if (!_feedbackLabel) return;
    [NSObject cancelPreviousPerformRequestsWithTarget:self
                                             selector:@selector(hidePlayerFeedback)
                                               object:nil];
    [self layoutMovieControls];
    _feedbackLabel.text = text;
    _feedbackLabel.hidden = NO;
    /* seek feedback above chrome */
    [_feedbackLabel.superview bringSubviewToFront:_feedbackLabel];
    [self performSelector:@selector(hidePlayerFeedback) withObject:nil afterDelay:0.9];
}

- (void)hidePlayerFeedback {
    _feedbackLabel.hidden = YES;
}

- (void)playPauseTapped:(id)sender {
    (void)sender;
    if (!_movieController) return;
    MPMoviePlayerController *movie = _movieController.moviePlayer;
    if (movie.playbackState == MPMoviePlaybackStatePlaying) {
        [movie pause];
        _resumeAfterActivation = NO;
        [self showPlayerFeedback:@"Пауза"];
    } else {
        [movie play];
        _resumeAfterActivation = YES;
        [self showPlayerFeedback:@"Воспроизведение"];
    }
    [self showMovieControls];
    [self updatePlayerControls];
}

- (void)seekBy:(NSTimeInterval)offset {
    if (!_movieController) return;
    MPMoviePlayerController *movie = _movieController.moviePlayer;
    if (!(movie.loadState & (MPMovieLoadStatePlayable | MPMovieLoadStatePlaythroughOK)))
        return;
    NSTimeInterval duration = movie.duration;
    NSTimeInterval current = movie.currentPlaybackTime;
    if (!isfinite(duration) || duration <= 0 || !isfinite(current)) return;

    /* clamp seek: legacy hls rejects out-of-range positions */
    NSTimeInterval target = MIN(duration, MAX(0, current + offset));
    BOOL wasPlaying = movie.playbackState == MPMoviePlaybackStatePlaying;
    if (wasPlaying) [movie pause];
    movie.currentPlaybackTime = target;
    _savedPlaybackTime = target;
    if (wasPlaying)
        [self performSelector:@selector(playAfterSeek) withObject:nil afterDelay:0.18];
    [self showMovieControls];
    [self updatePlayerControls];
}

- (void)playAfterSeek {
    if (_movieController && _resumeAfterActivation)
        [_movieController.moviePlayer play];
}

- (void)rewindTapped:(id)sender {
    (void)sender;
    if (_episodeIndex > 0) [self playEpisodeAtIndex:_episodeIndex - 1];
}

- (void)forwardTapped:(id)sender {
    (void)sender;
    if (_episodeIndex + 1 < _episodes.count) [self playEpisodeAtIndex:_episodeIndex + 1];
}

- (void)skipOpeningTapped:(id)sender {
    (void)sender;
    if (_episodeIndex >= _episodes.count) return;
    NSDictionary *episode = [_episodes objectAtIndex:_episodeIndex];
    NSTimeInterval stop = [[episode objectForKey:@"openingStop"] doubleValue];
    if (stop > 0) {
        [self seekBy:stop - _movieController.moviePlayer.currentPlaybackTime];
        [self showPlayerFeedback:@"Опенинг пропущен"];
    }
}

- (void)skipEndingTapped:(id)sender {
    (void)sender;
    if (_episodeIndex >= _episodes.count) return;
    NSDictionary *episode = [_episodes objectAtIndex:_episodeIndex];
    NSTimeInterval stop = [[episode objectForKey:@"endingStop"] doubleValue];
    if (stop > 0) {
        [self seekBy:stop - _movieController.moviePlayer.currentPlaybackTime];
        [self showPlayerFeedback:@"Эндинг пропущен"];
    }
}

- (void)playEpisodeAtIndex:(NSUInteger)index {
    if (index >= _episodes.count || _isRebuilding) return;
    [self saveMovieState];
    _isRebuilding = YES;
    [self teardownMovieController];
    _episodeIndex = index;
    [_sourceURL release];
    _sourceURL = [ALLink([[_episodes objectAtIndex:index] objectForKey:@"hls"]) copy];
    _status.hidden = NO;
    _status.text = @"загрузка видео";
    [self startStreamWithRestoreTime:0 autoplay:YES];
    _isRebuilding = NO;
}

- (void)sliderTouchDown:(id)sender {
    (void)sender;
    _isSeeking = YES;
    _wasPlayingBeforeSeek = _movieController.moviePlayer.playbackState == MPMoviePlaybackStatePlaying;
    if (_wasPlayingBeforeSeek) [_movieController.moviePlayer pause];
    [_controlsHideTimer invalidate];
}

- (void)sliderChanged:(id)sender {
    (void)sender;
    _isSeeking = YES;
}

- (void)sliderTouchUp:(id)sender {
    (void)sender;
    if (_movieController) {
        MPMoviePlayerController *movie = _movieController.moviePlayer;
        NSTimeInterval duration = movie.duration;
        if (isfinite(duration) && duration > 0) {
            NSTimeInterval target = duration * _progressSlider.value;
            movie.currentPlaybackTime = target;
            _savedPlaybackTime = target;
            if (_wasPlayingBeforeSeek)
                [self performSelector:@selector(playAfterSeek) withObject:nil afterDelay:0.18];
        }
    }
    _isSeeking = NO;
    [self showMovieControls];
    [self updatePlayerControls];
}

- (void)exitTapped:(id)sender {
    (void)sender;
    [self saveMovieState];
    [self teardownMovieController];
    [self.navigationController popViewControllerAnimated:YES];
}

- (void)screenTapped:(id)sender {
    (void)sender;
    if (_controlsBar.hidden) [self showMovieControls];
    else [self hideMovieControls];
}

- (void)doubleTapTapped:(id)sender {
    if (!_movieController) return;
    UITapGestureRecognizer *gesture = (UITapGestureRecognizer *)sender;
    CGPoint point = [gesture locationInView:_movieController.view];
    CGFloat midpoint = _movieController.view.bounds.size.width * 0.5f;
    BOOL backward = point.x < midpoint;
    [self seekBy:backward ? -10.0 : 10.0];
    [self showPlayerFeedback:backward ? @"-10 секунд" : @"+10 секунд"];
    [self showMovieControls];
}

- (void)movieLoadStateChanged:(NSNotification *)notification {
    MPMoviePlayerController *movie = [notification object];
    if (![self isLiveMovie:movie]) return;
    if (movie.loadState & (MPMovieLoadStatePlayable | MPMovieLoadStatePlaythroughOK)) {
        _status.hidden = YES;

        if (!_didRestorePosition && _savedPlaybackTime > 0) {
            movie.currentPlaybackTime = _savedPlaybackTime;
            _didRestorePosition = YES;
        }
        if (_resumeAfterActivation)
            [movie play];
    }
}

- (void)movieFinished:(NSNotification *)notification {
    MPMoviePlayerController *movie = [notification object];
    if (![self isLiveMovie:movie] || _isRebuilding) return;
    NSNumber *reason = [[notification userInfo]
                        objectForKey:MPMoviePlayerPlaybackDidFinishReasonUserInfoKey];
    if (reason && [reason integerValue] == MPMovieFinishReasonPlaybackError) {
        if (!_didTryDirectFallback && _sourceURL.length) {
            _didTryDirectFallback = YES;
            [self restartMovieWithURL:ALAbsoluteURL(_sourceURL)];
            return;
        }
        _status.hidden = NO;
        _status.text = @"не удалось воспроизвести видео";
        _resumeAfterActivation = NO;
    } else if (_episodeIndex + 1 < _episodes.count) {
        /* let MediaPlayer finish notify before teardown */
        _isRebuilding = YES;
        [self performSelector:@selector(playNextEpisodeAfterFinish)
                   withObject:nil afterDelay:0.25];
    }
}

- (void)playNextEpisodeAfterFinish {
    if (!_isRebuilding) return;
    _isRebuilding = NO;
    if (_episodeIndex + 1 < _episodes.count)
        [self playEpisodeAtIndex:_episodeIndex + 1];
}

- (void)saveMovieState {
    if (!_movieController) return;
    MPMoviePlayerController *movie = _movieController.moviePlayer;
    NSTimeInterval time = movie.currentPlaybackTime;
    if (isfinite(time) && time >= 0)
        _savedPlaybackTime = time;

    NSDictionary *episode = _episodeIndex < _episodes.count ? [_episodes objectAtIndex:_episodeIndex] : nil;
    [ALLibraryStore saveWatchingTitle:_titleData episode:episode time:_savedPlaybackTime
                             duration:movie.duration];

    if (movie.playbackState == MPMoviePlaybackStatePlaying)
        _resumeAfterActivation = YES;
    else if (movie.playbackState == MPMoviePlaybackStatePaused)
        _resumeAfterActivation = NO;
    [movie pause];
}

- (void)applicationWillResignActive:(NSNotification *)notification {
    (void)notification;
    [self saveMovieState];
}

- (void)applicationDidEnterBackground:(NSNotification *)notification {
    (void)notification;
    _didEnterBackground = YES;
}

- (void)applicationDidBecomeActive:(NSNotification *)notification {
    (void)notification;
    if (!_didEnterBackground) return;
    _didEnterBackground = NO;
    [NSObject cancelPreviousPerformRequestsWithTarget:self
                                             selector:@selector(recoverMovieAfterActivation)
                                               object:nil];
    [self performSelector:@selector(recoverMovieAfterActivation)
               withObject:nil afterDelay:0.35];
}

- (void)recoverMovieAfterActivation {
    /* no full rebuild on resume (was hitting 8badf00d) */
    if (_isRebuilding) return;
    if (_movieController) {
        if (_resumeAfterActivation) {
            MPMoviePlayerController *movie = _movieController.moviePlayer;
            if (movie) [movie play];
        }
        [self layoutMovieControls];
        return;
    }
    if (!_localURL.length && !_sourceURL.length) return;
    _isRebuilding = YES;
    NSTimeInterval time = _savedPlaybackTime;
    BOOL autoplay = _resumeAfterActivation;
    _status.hidden = NO;
    _status.text = @"возобновление видео";
    if (_localURL.length)
        [self startMovieWithURL:_localURL restoreTime:time autoplay:autoplay];
    else
        [self startStreamWithRestoreTime:time autoplay:autoplay];
    _isRebuilding = NO;
}

- (void)restartMovieWithURL:(NSString *)url {
    if (_isRebuilding || !url.length) return;

    _isRebuilding = YES;
    NSTimeInterval time = _savedPlaybackTime;
    BOOL autoplay = _resumeAfterActivation;
    NSString *nextURL = [url copy];
    [self teardownMovieController];
    _status.hidden = NO;
    _status.text = @"повторная загрузка видео";
    [self startMovieWithURL:nextURL restoreTime:time autoplay:autoplay];
    [nextURL release];
    _isRebuilding = NO;
}

- (BOOL)shouldAutorotate {
    return YES;
}

#if __IPHONE_OS_VERSION_MAX_ALLOWED >= 70000
- (UIInterfaceOrientationMask)supportedInterfaceOrientations {
#else
- (NSUInteger)supportedInterfaceOrientations {
#endif
    return UIInterfaceOrientationMaskAllButUpsideDown;
}

- (BOOL)shouldAutorotateToInterfaceOrientation:(UIInterfaceOrientation)orientation {
    return orientation != UIInterfaceOrientationPortraitUpsideDown;
}

- (void)dealloc {
    [NSObject cancelPreviousPerformRequestsWithTarget:self];
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    [self teardownMovieController];
    [_proxy stop];
    [_proxy release];
    _proxy = nil;
    [_sourceURL release];
    [_localURL release];
    [_titleData release];
    [_episodes release];
    [_status release];
    [super dealloc];
}

@end

@interface ALTitleViewController ()
- (void)buildContentFromTitle:(NSDictionary *)title;
- (UIView *)headerView;
- (void)playURL:(NSString *)url;
- (void)downloadTorrent:(NSDictionary *)torrent;
- (NSString *)torrentURL:(NSDictionary *)torrent;
- (NSString *)torrentFilename:(NSDictionary *)torrent;
- (void)libraryPressed:(id)sender;
- (void)starPressed:(id)sender;
- (void)updateLibraryControls;
- (void)resumeWatching;
@end

@implementation ALTitleViewController

- (id)initWithTitle:(NSDictionary *)title {
    self = [super initWithStyle:UITableViewStyleGrouped];
    if (self) {
        _titleData = [title retain];
        _episodes = [[NSMutableArray alloc] init];
        _torrents = [[NSMutableArray alloc] init];
        _api = [[ALAPI alloc] init];
        _starButtons = [[NSMutableArray alloc] init];
    }
    return self;
}

- (void)applyTheme {
    self.view.backgroundColor = ALBackground();
    ALStyleTableView(self.tableView);
    self.tableView.backgroundView = ALTableBackground();
    self.tableView.separatorColor = ALDarkTheme() ? ALSeparatorColor() : ALAccent();
    if (self.navigationController)
        ALStyleNavigationBar(self.navigationController.navigationBar);
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self applyTheme];
    [self.tableView reloadData];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = ALTitleName(_titleData);
    self.tableView.separatorStyle = UITableViewCellSeparatorStyleSingleLine;
    self.tableView.rowHeight = 58.0f;
    [self applyTheme];
    [self buildContentFromTitle:_titleData];
    self.tableView.tableHeaderView = [self headerView];

    /* let title page paint before auto-resume player */
    [self performSelector:@selector(resumeWatching) withObject:nil afterDelay:0.35];

    if (!_episodes.count && !_torrents.count) {
        NSString *code = ALTitleCode(_titleData);
        [_api titleWithCode:code completion:^(id object, NSError *error) {
            if (error || ![object isKindOfClass:[NSArray class]] || ![object count]) return;
            NSDictionary *fresh = [object objectAtIndex:0];
            [_titleData release];
            _titleData = [fresh retain];
            self.title = ALTitleName(_titleData);
            [self buildContentFromTitle:_titleData];
            self.tableView.tableHeaderView = [self headerView];
            [self.tableView reloadData];
            [self performSelector:@selector(resumeWatching) withObject:nil afterDelay:0.2];
        }];
    }
}

- (void)resumeWatching {
    if (_didAutoResume) return;
    NSDictionary *saved = [ALLibraryStore watchingEntryForCode:ALTitleCode(_titleData)];
    NSDictionary *savedEpisode = [saved objectForKey:@"episode"];
    NSString *number = ALString([savedEpisode objectForKey:@"number"]);
    if (!number.length || !_episodes.count) return;
    for (NSUInteger index = 0; index < _episodes.count; index++) {
        NSDictionary *episode = [_episodes objectAtIndex:index];
        if (![ALString([episode objectForKey:@"number"]) isEqualToString:number]) continue;
        NSTimeInterval time = [[saved objectForKey:@"playbackTime"] doubleValue];
        NSTimeInterval duration = [[saved objectForKey:@"duration"] doubleValue];
        BOOL continueCurrent = !(duration > 0 && time >= duration - 15.0 && index + 1 < _episodes.count);
        if (!continueCurrent) index++;
        _didAutoResume = YES;
        ALPlayerViewController *player = [[[ALPlayerViewController alloc]
            initWithTitle:_titleData episodes:_episodes index:index
               restoreTime:continueCurrent ? time : 0] autorelease];
        [self.navigationController pushViewController:player animated:YES];
        return;
    }
}

- (void)buildContentFromTitle:(NSDictionary *)title {
    [_episodes removeAllObjects];
    [_torrents removeAllObjects];

    NSArray *modernEpisodes = [title objectForKey:@"episodes"];
    if ([modernEpisodes isKindOfClass:[NSArray class]]) {
        for (NSDictionary *episode in modernEpisodes) {
            if (![episode isKindOfClass:[NSDictionary class]]) continue;
            NSString *hls = ALString([episode objectForKey:@"hls_480"]);
            if (!hls.length) hls = ALString([episode objectForKey:@"hls_720"]);
            if (!hls.length) hls = ALString([episode objectForKey:@"hls_1080"]);
            NSString *number = ALString([episode objectForKey:@"ordinal"]);
            if (!number.length) number = ALString([episode objectForKey:@"sort_order"]);
            NSString *name = ALString([episode objectForKey:@"name"]);
            if (!number.length) number = name;
            if (!hls.length) continue;
            id opening = ALDictValue(episode, @"opening");
            id ending = ALDictValue(episode, @"ending");
            [_episodes addObject:[NSDictionary dictionaryWithObjectsAndKeys:
                                  number ?: @"", @"number", name ?: @"", @"name",
                                  hls, @"hls",
                                  ALNumberValue(ALDictValue(opening, @"start")), @"openingStart",
                                  ALNumberValue(ALDictValue(opening, @"stop")), @"openingStop",
                                  ALNumberValue(ALDictValue(ending, @"start")), @"endingStart",
                                  ALNumberValue(ALDictValue(ending, @"stop")), @"endingStop", nil]];
        }
    }

    NSArray *modernTorrents = [title objectForKey:@"torrents"];
    if ([modernTorrents isKindOfClass:[NSArray class]]) {
        for (NSDictionary *torrent in modernTorrents)
            if ([torrent isKindOfClass:[NSDictionary class]]) [_torrents addObject:torrent];
    }

    if (!_episodes.count) {
        NSDictionary *player = [title objectForKey:@"player"];
        NSDictionary *list = [player objectForKey:@"list"];
        if ([list isKindOfClass:[NSDictionary class]]) {
            NSArray *keys = [[list allKeys] sortedArrayUsingComparator:^NSComparisonResult(id a, id b) {
                NSInteger ai = [a integerValue];
                NSInteger bi = [b integerValue];
                if (ai < bi) return NSOrderedAscending;
                if (ai > bi) return NSOrderedDescending;
                return [a compare:b];
            }];
            for (NSString *key in keys) {
                NSDictionary *episode = [list objectForKey:key];
                if (![episode isKindOfClass:[NSDictionary class]]) continue;
                NSString *hls = ALLink([episode objectForKey:@"hls"]);
                if (!hls.length) continue;
                id opening = ALDictValue(episode, @"opening");
                id ending = ALDictValue(episode, @"ending");
                [_episodes addObject:[NSDictionary dictionaryWithObjectsAndKeys:
                                       key, @"number", ALString([episode objectForKey:@"name"]), @"name",
                                       hls, @"hls",
                                       ALNumberValue(ALDictValue(opening, @"start")), @"openingStart",
                                       ALNumberValue(ALDictValue(opening, @"stop")), @"openingStop",
                                       ALNumberValue(ALDictValue(ending, @"start")), @"endingStart",
                                       ALNumberValue(ALDictValue(ending, @"stop")), @"endingStop", nil]];
            }
        }
    }
}

- (void)layoutTitleHeader {
    if (!_titleHeader || _layoutBusy) return;
    CGFloat width = MAX(320.0f, self.view.bounds.size.width);
    CGFloat height = ALIsPad() ? 240.0f : 224.0f;
    _titleHeader.frame = CGRectMake(0, 0, width, height);

    UIImageView *poster = (UIImageView *)[_titleHeader viewWithTag:101];
    UILabel *name = (UILabel *)[_titleHeader viewWithTag:102];
    UILabel *summary = (UILabel *)[_titleHeader viewWithTag:103];
    CGFloat textX = 138.0f;
    CGFloat textWidth = MAX(80.0f, width - textX - 12.0f);
    if (poster) poster.frame = CGRectMake(12, 12, 112, 158);
    if (name) name.frame = CGRectMake(textX, 14, textWidth, 46);
    if (summary) summary.frame = CGRectMake(textX, 62, textWidth, 88);
    if (_libraryButton) _libraryButton.frame = CGRectMake(textX, 157, 100, 31);
    for (NSUInteger index = 0; index < _starButtons.count; index++) {
        UIButton *star = [_starButtons objectAtIndex:index];
        star.frame = CGRectMake(textX + 108.0f + index * 17.0f, 157, 17, 31);
    }
    if (_libraryStatusLabel)
        _libraryStatusLabel.frame = CGRectMake(textX, 192, textWidth, 24);

    if (fabsf((float)(width - _lastHeaderWidth)) > 0.5f) {
        _lastHeaderWidth = width;
        _layoutBusy = YES;
        self.tableView.tableHeaderView = _titleHeader;
        _layoutBusy = NO;
    }
}

- (UIView *)headerView {
    CGFloat width = MAX(320.0f, self.view.bounds.size.width);
    CGFloat height = ALIsPad() ? 240.0f : 224.0f;
    [_titleHeader release];
    _titleHeader = [[UIView alloc] initWithFrame:CGRectMake(0, 0, width, height)];
    _titleHeader.backgroundColor = ALBackground();
    _titleHeader.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _lastHeaderWidth = width;

    [_starButtons removeAllObjects];
    [_libraryButton release];
    _libraryButton = nil;
    [_libraryStatusLabel release];
    _libraryStatusLabel = nil;

    UIImageView *poster = [[[UIImageView alloc] initWithFrame:CGRectMake(12, 12, 112, 158)] autorelease];
    poster.contentMode = UIViewContentModeScaleAspectFill;
    poster.clipsToBounds = YES;
    poster.layer.cornerRadius = 8.0f;
    poster.layer.borderWidth = 1.0f;
    poster.layer.borderColor = ALAccent().CGColor;
    poster.image = ALPlaceholderImage();
    poster.tag = 101;
    [_titleHeader addSubview:poster];
    ALLoadImage(ALPosterURL(_titleData), poster);

    UILabel *name = [[[UILabel alloc] initWithFrame:CGRectMake(138, 14, width - 150, 46)] autorelease];
    name.text = ALTitleName(_titleData);
    name.textColor = ALText();
    name.backgroundColor = [UIColor clearColor];
    name.font = [UIFont boldSystemFontOfSize:18];
    name.numberOfLines = 2;
    name.tag = 102;
    [_titleHeader addSubview:name];

    NSString *description = ALString([_titleData objectForKey:@"description"]);
    if (!description.length) description = ALString([_titleData objectForKey:@"announce"]);
    UILabel *summary = [[[UILabel alloc] initWithFrame:CGRectMake(138, 62, width - 150, 88)] autorelease];
    summary.text = description;
    summary.textColor = ALMutedText();
    summary.backgroundColor = [UIColor clearColor];
    summary.font = [UIFont systemFontOfSize:13];
    summary.numberOfLines = 0;
    summary.tag = 103;
    [_titleHeader addSubview:summary];

    _libraryButton = [ALButton(@"Библиотека") retain];
    _libraryButton.frame = CGRectMake(138, 157, 100, 31);
    _libraryButton.titleLabel.font = [UIFont boldSystemFontOfSize:12.0f];
    [_libraryButton addTarget:self action:@selector(libraryPressed:)
             forControlEvents:UIControlEventTouchUpInside];
    [_titleHeader addSubview:_libraryButton];

    for (NSUInteger index = 0; index < 5; index++) {
        UIButton *star = [UIButton buttonWithType:UIButtonTypeCustom];
        star.frame = CGRectMake(244 + index * 17, 157, 17, 31);
        star.tag = index + 1;
        star.titleLabel.font = [UIFont systemFontOfSize:18.0f];
        [star setTitle:@"★" forState:UIControlStateNormal];
        [star addTarget:self action:@selector(starPressed:)
       forControlEvents:UIControlEventTouchUpInside];
        [_starButtons addObject:star];
        [_titleHeader addSubview:star];
    }

    _libraryStatusLabel = [[UILabel alloc] initWithFrame:CGRectMake(138, 192,
                                                                      width - 150, 24)];
    _libraryStatusLabel.backgroundColor = [UIColor clearColor];
    _libraryStatusLabel.textColor = ALMutedText();
    _libraryStatusLabel.font = [UIFont systemFontOfSize:11.0f];
    [_titleHeader addSubview:_libraryStatusLabel];
    [self updateLibraryControls];
    [self layoutTitleHeader];
    return _titleHeader;
}

- (void)updateLibraryControls {
    NSString *code = ALTitleCode(_titleData);
    ALLibraryStatus status = [ALLibraryStore statusForCode:code];
    NSInteger rating = [ALLibraryStore ratingForCode:code];
    NSString *statusText = status == ALLibraryStatusWatched ? @"просмотрено" :
                           (status == ALLibraryStatusWatchLater ? @"посмотреть позже" :
                            @"не добавлено");
    _libraryStatusLabel.text = rating > 0
        ? [NSString stringWithFormat:@"%@ · оценка %ld/5", statusText, (long)rating]
        : statusText;
    for (UIButton *star in _starButtons) {
        UIColor *color = star.tag <= rating ? ALAccent() : ALMutedText();
        [star setTitleColor:color forState:UIControlStateNormal];
    }
}

- (void)libraryPressed:(id)sender {
    (void)sender;
    UIActionSheet *sheet = [[[UIActionSheet alloc] initWithTitle:@"Библиотека"
                                                            delegate:self
                                                   cancelButtonTitle:@"Отмена"
                                              destructiveButtonTitle:nil
                                                    otherButtonTitles:@"Посмотреть позже",
                                                                      @"Просмотрено",
                                                                      @"Удалить", nil] autorelease];
    sheet.tag = 700;
    [sheet showInView:self.view];
}

- (void)starPressed:(id)sender {
    UIButton *button = (UIButton *)sender;
    [ALLibraryStore setRating:button.tag forTitle:_titleData];
    [self updateLibraryControls];
}

- (void)actionSheet:(UIActionSheet *)actionSheet clickedButtonAtIndex:(NSInteger)buttonIndex {
    if (actionSheet.tag != 700 || buttonIndex > 2) return;
    ALLibraryStatus status = buttonIndex == 0 ? ALLibraryStatusWatchLater :
                             (buttonIndex == 1 ? ALLibraryStatusWatched : ALLibraryStatusNone);
    [ALLibraryStore setStatus:status forTitle:_titleData];
    [self updateLibraryControls];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    (void)tableView;
    return (_episodes.count && _torrents.count) ? 2 : 1;
}

- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section {
    (void)tableView;
    UIView *header = [[[UIView alloc] initWithFrame:CGRectMake(0, 0,
                                                                 self.view.bounds.size.width,
                                                                 30)] autorelease];
    header.backgroundColor = [UIColor clearColor];
    UILabel *label = [[[UILabel alloc] initWithFrame:CGRectMake(20, 5,
                                                                  self.view.bounds.size.width - 40,
                                                                  22)] autorelease];
    label.text = [self tableView:tableView titleForHeaderInSection:section];
    label.textColor = ALAccent();
    label.backgroundColor = [UIColor clearColor];
    label.font = [UIFont boldSystemFontOfSize:14];
    [header addSubview:label];
    return header;
}

- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section {
    (void)tableView; (void)section;
    return 30.0f;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    (void)tableView;
    if (_episodes.count && _torrents.count)
        return section == 0 ? @"Серии" : @"Torrents";
    return _episodes.count ? @"Серии" : @"Torrents";
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)tableView;
    if (_episodes.count && _torrents.count && section == 1) return _torrents.count;
    return _episodes.count ? _episodes.count : _torrents.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView
         cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *cellID = @"AniLibertyContentCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cellID];
    if (!cell)
        cell = [[[ALThemeCell alloc] initWithStyle:UITableViewCellStyleSubtitle
                                   reuseIdentifier:cellID] autorelease];
    cell.textLabel.textColor = ALText();
    cell.detailTextLabel.textColor = ALMutedText();
    cell.backgroundColor = ALSurface();
    cell.contentView.backgroundColor = [UIColor clearColor];
    cell.backgroundView = ALCellBackground(NO);
    cell.selectedBackgroundView = ALCellBackground(YES);
    cell.accessoryView = nil;
    cell.accessoryType = UITableViewCellAccessoryNone;
    cell.accessoryView = ALRedDisclosureAccessory();
    cell.selectionStyle = UITableViewCellSelectionStyleGray;

    BOOL torrentSection = (_episodes.count && _torrents.count && indexPath.section == 1) ||
                          (!_episodes.count);
    if (!torrentSection) {
        NSDictionary *episode = [_episodes objectAtIndex:indexPath.row];
        NSString *number = ALString([episode objectForKey:@"number"]);
        NSString *name = ALString([episode objectForKey:@"name"]);
        cell.textLabel.text = name.length ? [NSString stringWithFormat:@"%@. %@", number, name]
                                           : [NSString stringWithFormat:@"Серия %@", number];
        cell.detailTextLabel.text = @"Смотреть";
    } else {
        NSDictionary *torrent = [_torrents objectAtIndex:indexPath.row];
        NSString *label = ALString([torrent objectForKey:@"label"]);
        if (!label.length) label = ALString([torrent objectForKey:@"filename"]);
        id qualityValue = [torrent objectForKey:@"quality"];
        NSString *quality = [qualityValue isKindOfClass:[NSDictionary class]]
            ? ALString([qualityValue objectForKey:@"description"]) : ALString(qualityValue);
        cell.textLabel.text = label.length ? label : @"Torrent";
        cell.detailTextLabel.text = quality.length ? quality : @"Скачать";
    }
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    BOOL torrentSection = (_episodes.count && _torrents.count && indexPath.section == 1) ||
                          (!_episodes.count);
    if (!torrentSection) {
        NSDictionary *episode = [_episodes objectAtIndex:indexPath.row];
        [self playURL:ALLink([episode objectForKey:@"hls"])];
    } else {
        [self downloadTorrent:[_torrents objectAtIndex:indexPath.row]];
    }
}

- (NSString *)torrentURL:(NSDictionary *)torrent {
    NSString *hash = ALString([torrent objectForKey:@"hash"]);
    if (!hash.length) hash = ALString([torrent objectForKey:@"id"]);
    if (!hash.length) return @"";
    return [NSString stringWithFormat:@"https://aniliberty.top/api/v1/anime/torrents/%@/file", hash];
}

- (void)downloadTorrent:(NSDictionary *)torrent {
    NSString *url = [self torrentURL:torrent];
    if (!url.length) {
        [[[UIAlertView alloc] initWithTitle:@"Torrent" message:@"Ссылка на torrent отсутствует"
                                   delegate:nil cancelButtonTitle:@"ok" otherButtonTitles:nil] show];
        return;
    }
    [_api downloadTorrent:url filename:[self torrentFilename:torrent]
               completion:^(NSString *path, NSError *error) {
        NSString *message = error ? [error localizedDescription]
            : [NSString stringWithFormat:@"Сохранено: %@", [path lastPathComponent]];
        [[[UIAlertView alloc] initWithTitle:@"Torrent" message:message delegate:nil
                          cancelButtonTitle:@"ok" otherButtonTitles:nil] show];
    }];
}

- (NSString *)torrentFilename:(NSDictionary *)torrent {
    NSString *filename = ALString([torrent objectForKey:@"filename"]);
    if (!filename.length) filename = ALString([torrent objectForKey:@"label"]);
    if (!filename.length)
        filename = [NSString stringWithFormat:@"%@ torrent", ALTitleName(_titleData)];
    return filename;
}

- (void)playURL:(NSString *)url {
    if (!url.length) return;
    NSUInteger index = NSNotFound;
    for (NSUInteger i = 0; i < _episodes.count; i++) {
        if ([ALLink([[_episodes objectAtIndex:i] objectForKey:@"hls"]) isEqualToString:url]) {
            index = i;
            break;
        }
    }
    if (index == NSNotFound) return;
    ALPlayerViewController *player = [[[ALPlayerViewController alloc]
        initWithTitle:_titleData episodes:_episodes index:index] autorelease];
    [self.navigationController pushViewController:player animated:YES];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    [self layoutTitleHeader];
}

- (void)willAnimateRotationToInterfaceOrientation:(UIInterfaceOrientation)orientation
                                         duration:(NSTimeInterval)duration {
    (void)orientation; (void)duration;
    [self layoutTitleHeader];
    [self.tableView reloadData];
}

- (BOOL)shouldAutorotate {
    return YES;
}

#if __IPHONE_OS_VERSION_MAX_ALLOWED >= 70000
- (UIInterfaceOrientationMask)supportedInterfaceOrientations {
#else
- (NSUInteger)supportedInterfaceOrientations {
#endif
    return UIInterfaceOrientationMaskAllButUpsideDown;
}

- (BOOL)shouldAutorotateToInterfaceOrientation:(UIInterfaceOrientation)orientation {
    return orientation != UIInterfaceOrientationPortraitUpsideDown;
}

- (void)dealloc {
    [_titleData release];
    [_episodes release];
    [_torrents release];
    [_api release];
    [_starButtons release];
    [_libraryButton release];
    [_libraryStatusLabel release];
    [_titleHeader release];
    [super dealloc];
}

@end
