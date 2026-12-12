#pragma once
#import <Foundation/Foundation.h>

// Set the panel's HTTPS origin here before compiling, without /api/catalog.
// An empty value leaves the catalog unavailable and sends no network request.
static NSString *const EXCatalogBaseURL = @"";

static inline NSURL *EXCatalogOrigin(void) {
    NSString *value = [EXCatalogBaseURL stringByTrimmingCharactersInSet:
                      NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (!value.length) return nil;
    NSURLComponents *parts = [NSURLComponents componentsWithString:value];
    if (![parts.scheme.lowercaseString isEqualToString:@"https"] || !parts.host.length ||
        parts.user || parts.password || parts.query || parts.fragment ||
        (parts.path.length && ![parts.path isEqualToString:@"/"])) return nil;
    parts.path = @"";
    return parts.URL;
}
