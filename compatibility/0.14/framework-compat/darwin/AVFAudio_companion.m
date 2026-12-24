/* AVAudioPlayer backed by a real PCM WAV parser. Playback is clocked in-process. */
#import <Foundation/Foundation.h>
#include "omw_compat.h"
#include <time.h>

@interface AVAudioPlayer : NSObject {
    NSData *_data;
    omw_wav_info _info;
    BOOL _playing;
    NSTimeInterval _started;
    NSTimeInterval _pausedAt;
    float _volume;
    NSInteger _numberOfLoops;
}
- (instancetype)initWithContentsOfURL:(NSURL *)url error:(NSError **)error;
- (instancetype)initWithData:(NSData *)data error:(NSError **)error;
- (BOOL)prepareToPlay;
- (BOOL)play;
- (void)pause;
- (void)stop;
@property (readonly, getter=isPlaying) BOOL playing;
@property NSTimeInterval currentTime;
@property (readonly) NSTimeInterval duration;
@property float volume;
@property NSInteger numberOfLoops;
@property (assign) id delegate;
@end

@implementation AVAudioPlayer
- (instancetype)init {
    self = [super init];
    if (self) { _volume = 1.0f; }
    return self;
}
- (BOOL)loadData:(NSData *)data error:(NSError **)error {
    if (!data || omw_wav_parse(data.bytes, data.length, &_info) != 0) {
        if (error) *error = [NSError errorWithDomain:@"AVFoundationErrorDomain" code:-1
            userInfo:@{NSLocalizedDescriptionKey: @"only uncompressed PCM WAVE is implemented"}];
        return NO;
    }
    _data = data;
    return YES;
}
- (instancetype)initWithData:(NSData *)data error:(NSError **)error {
    self = [self init];
    if (self && ![self loadData:data error:error]) return nil;
    return self;
}
- (instancetype)initWithContentsOfURL:(NSURL *)url error:(NSError **)error {
    NSData *d = [NSData dataWithContentsOfURL:url];
    return [self initWithData:d error:error];
}
- (BOOL)prepareToPlay { return _data != nil; }
- (BOOL)play {
    if (!_data) return NO;
    _playing = YES;
    _started = [NSDate timeIntervalSinceReferenceDate] - _pausedAt;
    return YES;
}
- (void)pause {
    if (_playing) _pausedAt = self.currentTime;
    _playing = NO;
}
- (void)stop {
    _playing = NO;
    _pausedAt = 0;
}
- (BOOL)isPlaying { return _playing; }
- (NSTimeInterval)duration { return _info.duration; }
- (NSTimeInterval)currentTime {
    if (!_playing) return _pausedAt;
    NSTimeInterval t = [NSDate timeIntervalSinceReferenceDate] - _started;
    if (t > _info.duration) {
        if (_numberOfLoops != 0) {
            _started = [NSDate timeIntervalSinceReferenceDate];
            return 0;
        }
        _playing = NO;
        return _info.duration;
    }
    return t;
}
- (void)setCurrentTime:(NSTimeInterval)t {
    _pausedAt = t;
    if (_playing) _started = [NSDate timeIntervalSinceReferenceDate] - t;
}
@synthesize volume = _volume;
@synthesize numberOfLoops = _numberOfLoops;
@synthesize delegate = _delegate;
@end
