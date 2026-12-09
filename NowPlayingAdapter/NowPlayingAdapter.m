// Loaded into /usr/bin/perl by now-playing.pl (spec MU-11): perl is an Apple platform binary, so
// MediaRemote answers it where it no longer answers other apps (macOS 15.4+). Prints one JSON line
// per change of what plays; sends a playback command. Never reads or prints anything else.
#import <Foundation/Foundation.h>
#import <dlfcn.h>

typedef void (*GetInfo)(dispatch_queue_t, void (^)(NSDictionary *));
typedef void (*GetPID)(dispatch_queue_t, void (^)(int));
typedef void (*GetPlaying)(dispatch_queue_t, void (^)(BOOL));
typedef void (*Register)(dispatch_queue_t);
typedef Boolean (*SendCommand)(int, NSDictionary *);
typedef void (*SetElapsed)(double);

static void *MediaRemote(void) {
    static void *handle;
    if (!handle) handle = dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote", RTLD_LAZY);
    return handle;
}

static NSUInteger lastArtwork;

static void PrintNowPlaying(dispatch_queue_t queue) {
    GetInfo getInfo = (GetInfo)dlsym(MediaRemote(), "MRMediaRemoteGetNowPlayingInfo");
    GetPID getPID = (GetPID)dlsym(MediaRemote(), "MRMediaRemoteGetNowPlayingApplicationPID");
    GetPlaying getPlaying = (GetPlaying)dlsym(MediaRemote(), "MRMediaRemoteGetNowPlayingApplicationIsPlaying");
    if (!getInfo || !getPID || !getPlaying) return;
    getInfo(queue, ^(NSDictionary *info) {
        getPID(queue, ^(int pid) {
            getPlaying(queue, ^(BOOL playing) {
                NSMutableDictionary *out = [NSMutableDictionary dictionary];
                for (NSString *key in info) {
                    NSString *name = [key stringByReplacingOccurrencesOfString:@"kMRMediaRemoteNowPlayingInfo" withString:@""];
                    id value = info[key];
                    if ([value isKindOfClass:[NSString class]] || [value isKindOfClass:[NSNumber class]]) {
                        out[name] = value;
                    } else if ([value isKindOfClass:[NSDate class]]) {
                        out[name] = @([(NSDate *)value timeIntervalSince1970]);
                    } else if ([value isKindOfClass:[NSData class]] && [name isEqualToString:@"ArtworkData"]) {
                        // The cover only when it changed: it is large.
                        NSUInteger hash = [(NSData *)value hash] ^ [(NSData *)value length];
                        if (hash != lastArtwork && [(NSData *)value length] < 4000000) {
                            lastArtwork = hash;
                            out[name] = [(NSData *)value base64EncodedStringWithOptions:0];
                        }
                    }
                }
                out[@"pid"] = @(pid);
                out[@"playing"] = @(playing);
                NSData *data = [NSJSONSerialization dataWithJSONObject:out options:0 error:nil];
                if (data) {
                    fwrite(data.bytes, 1, data.length, stdout);
                    fputc('\n', stdout);
                    fflush(stdout);
                }
            });
        });
    });
}

// Runs until Wingmate closes its end of the pipe.
void wingmate_now_playing_stream(void) {
    dispatch_queue_t queue = dispatch_queue_create("wingmate.nowplaying", DISPATCH_QUEUE_SERIAL);
    Register registerFor = (Register)dlsym(MediaRemote(), "MRMediaRemoteRegisterForNowPlayingNotifications");
    if (registerFor) registerFor(queue);
    NSArray *names = @[
        @"kMRMediaRemoteNowPlayingInfoDidChangeNotification",
        @"kMRMediaRemoteNowPlayingApplicationIsPlayingDidChangeNotification",
        @"kMRMediaRemoteNowPlayingApplicationDidChangeNotification"
    ];
    for (NSString *name in names) {
        [[NSNotificationCenter defaultCenter] addObserverForName:name object:nil queue:nil usingBlock:^(NSNotification *note) {
            PrintNowPlaying(queue);
        }];
    }
    dispatch_source_t input = dispatch_source_create(DISPATCH_SOURCE_TYPE_READ, STDIN_FILENO, 0, queue);
    dispatch_source_set_event_handler(input, ^{
        char buffer[64];
        if (read(STDIN_FILENO, buffer, sizeof buffer) <= 0) exit(0);
        // Any line asks for the state again.
        PrintNowPlaying(queue);
    });
    dispatch_resume(input);
    PrintNowPlaying(queue);
    CFRunLoopRun();
}

// WINGMATE_NOW_PLAYING_COMMAND: toggle, next, previous, or seek:<seconds>.
void wingmate_now_playing_send(void) {
    const char *raw = getenv("WINGMATE_NOW_PLAYING_COMMAND");
    if (!raw) return;
    NSString *command = [NSString stringWithUTF8String:raw];
    if ([command hasPrefix:@"seek:"]) {
        SetElapsed setElapsed = (SetElapsed)dlsym(MediaRemote(), "MRMediaRemoteSetElapsedTime");
        if (setElapsed) setElapsed([[command substringFromIndex:5] doubleValue]);
        return;
    }
    NSDictionary *codes = @{ @"toggle": @2, @"next": @4, @"previous": @5 };
    NSNumber *code = codes[command];
    SendCommand send = (SendCommand)dlsym(MediaRemote(), "MRMediaRemoteSendCommand");
    if (code && send) send(code.intValue, nil);
}
