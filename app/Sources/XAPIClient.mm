#import "XAPIClient.h"
#import "XError.h"

static NSString *const kDefaultBaseURL = @"https://externalios.example.com";

static NSError *ErrorFromJSON(NSData *data, NSInteger status) {
    NSDictionary *json = data ? [NSJSONSerialization JSONObjectWithData:data
                                                                options:0
                                                                  error:nil] : nil;
    NSString *code = json[@"error"][@"code"];
    NSString *message = json[@"error"][@"message"];
    if ([code isKindOfClass:[NSString class]] && code.length) {
        NSDictionary *map = @{
            @"INVALID_KEY": @(XErrorInvalidKey),
            @"KEY_EXPIRED": @(XErrorKeyExpired),
            @"DEVICE_LIMIT": @(XErrorDeviceLimit),
            @"GAME_NOT_FOUND": @(XErrorGameNotFound),
            @"FUNCTION_NOT_FOUND": @(XErrorFunctionNotFound),
            @"FUNCTION_INACTIVE": @(XErrorFunctionInactive),
            @"UP_TO_DATE": @(XErrorUpToDate),
            @"NETWORK": @(XErrorNetwork),
            @"CHECKSUM_MISMATCH": @(XErrorChecksumMismatch),
            @"INCOMPATIBLE_IOS": @(XErrorIncompatibleIOS),
            @"PERMISSION_DENIED": @(XErrorPermissionDenied),
        };
        NSNumber *mapped = map[code];
        XErrorCode errorCode = mapped ? (XErrorCode)mapped.integerValue : XErrorNetwork;
        return [NSError errorWithDomain:@"com.ruanwq.externalios"
                                   code:errorCode
                               userInfo:@{
                                   NSLocalizedDescriptionKey : (message.length
                                       ? message
                                       : NSLocalizedString([@"error." stringByAppendingString:code], nil))
                               }];
    }
    return [XError errorWithCode:XErrorNetwork];
}

@implementation XAPIClient

+ (instancetype)shared {
    static XAPIClient *instance;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{ instance = [[XAPIClient alloc] init]; });
    return instance;
}

- (NSString *)baseURL {
    NSString *custom = [[NSUserDefaults standardUserDefaults] stringForKey:@"external_base_url"];
    if (custom.length) {
        return [custom stringByTrimmingCharactersInSet:
                [NSCharacterSet characterSetWithCharactersInString:@"/"]];
    }
    return kDefaultBaseURL;
}

- (NSURL *)URLWithPath:(NSString *)path query:(NSDictionary *)query {
    NSURLComponents *components = [NSURLComponents componentsWithString:
                                   [[self baseURL] stringByAppendingString:path]];
    if (query.count) {
        NSMutableArray *items = [NSMutableArray array];
        for (NSString *key in query) {
            [items addObject:[NSURLQueryItem queryItemWithName:key
                                                         value:query[key]]];
        }
        components.queryItems = items;
    }
    return components.URL;
}

- (void)postJSON:(id)body
             URL:(NSURL *)url
      completion:(void (^)(NSData *data, NSInteger status, NSError *error))completion {
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url];
    request.HTTPMethod = @"POST";
    [request setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    request.HTTPBody = [NSJSONSerialization dataWithJSONObject:body options:0 error:nil];
    NSURLSessionDataTask *task = [[NSURLSession sharedSession]
        dataTaskWithRequest:request
          completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
              NSInteger status = [(NSHTTPURLResponse *)response statusCode];
              dispatch_async(dispatch_get_main_queue(), ^{
                  if (error) {
                      completion(nil, 0, [XError errorWithCode:XErrorNetwork]);
                      return;
                  }
                  if (status >= 400) {
                      completion(data, status, ErrorFromJSON(data, status));
                      return;
                  }
                  completion(data, status, nil);
              });
          }];
    [task resume];
}

- (void)registerDevice:(NSString *)deviceId
            iosVersion:(NSString *)iosVersion
              iosBuild:(NSString *)iosBuild
                   key:(NSString *)key
            completion:(void (^)(NSDictionary *result, NSError *error))completion {
    NSURL *url = [self URLWithPath:@"/api/device/register" query:nil];
    [self postJSON:@{ @"device_id": deviceId ?: @"",
                      @"ios_version": iosVersion ?: @"",
                      @"ios_build": iosBuild ?: @"",
                      @"key": key ?: @"" }
               URL:url
        completion:^(NSData *data, NSInteger status, NSError *error) {
            if (error) { completion(nil, error); return; }
            NSDictionary *json = data ? [NSJSONSerialization JSONObjectWithData:data
                                                                        options:0
                                                                          error:nil] : @{};
            completion(json, nil);
        }];
}

- (void)fetchCatalogForGame:(NSString *)game
                   deviceId:(NSString *)deviceId
                 completion:(void (^)(NSArray *functions, NSError *error))completion {
    NSURL *url = [self URLWithPath:@"/api/catalog"
                             query:@{ @"game": game ?: @"",
                                      @"device_id": deviceId ?: @"" }];
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url];
    NSURLSessionDataTask *task = [[NSURLSession sharedSession]
        dataTaskWithRequest:request
          completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
              NSInteger status = [(NSHTTPURLResponse *)response statusCode];
              dispatch_async(dispatch_get_main_queue(), ^{
                  if (error) { completion(nil, [XError errorWithCode:XErrorNetwork]); return; }
                  if (status >= 400) { completion(nil, ErrorFromJSON(data, status)); return; }
                  NSDictionary *json = data ? [NSJSONSerialization JSONObjectWithData:data
                                                                              options:0
                                                                                error:nil] : @{};
                  NSArray *functions = json[@"functions"] ?: @[];
                  completion(functions, nil);
              });
          }];
    [task resume];
}

- (void)downloadPackage:(NSString *)functionId
               deviceId:(NSString *)deviceId
             completion:(void (^)(NSData *data, NSString *sha256,
                                  NSString *targetFilename, NSError *error))completion {
    NSURL *url = [self URLWithPath:[@"/api/package/" stringByAppendingString:
                                    [functionId stringByAddingPercentEncodingWithAllowedCharacters:
                                     [NSCharacterSet URLPathAllowedCharacterSet]]]
                             query:@{ @"device_id": deviceId ?: @"" }];
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url];
    NSURLSessionDataTask *task = [[NSURLSession sharedSession]
        dataTaskWithRequest:request
          completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
              NSHTTPURLResponse *http = (NSHTTPURLResponse *)response;
              dispatch_async(dispatch_get_main_queue(), ^{
                  if (error) { completion(nil, nil, nil, [XError errorWithCode:XErrorNetwork]); return; }
                  if (http.statusCode >= 400) {
                      completion(nil, nil, nil, ErrorFromJSON(data, http.statusCode));
                      return;
                  }
                  NSString *sha = http.allHeaderFields[@"X-SHA256"];
                  NSString *target = http.allHeaderFields[@"X-Target-Filename"];
                  completion(data, sha, target, nil);
              });
          }];
    [task resume];
}

@end
