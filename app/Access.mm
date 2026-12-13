#import "Access.h"

extern "C" {
#import "access/bad_query.h"
#import "access/worse_query.h"
#import "access/mcm_bridge.h"
#import "access/kexploit_opa334.h"
#import "access/sandbox_escape.h"
#import "access/kutils.h"
}

#import <UIKit/UIKit.h>
#include <string.h>
#include <setjmp.h>

// Buffer de segurança: qualquer kexploit_abort fora da fase do exploit
// volta para cá em vez de matar o app (exit).
volatile int g_chainActive = 0;
jmp_buf g_chainJmp;

static const char *GameBundle(const char *gameId) {
    if (!gameId) return NULL;
    if (!strcmp(gameId, "ff")) return "com.dts.freefireth";
    if (!strcmp(gameId, "ffmax")) return "com.dts.freefiremax";
    return NULL;
}

static int AccessBackend(void) {
    // Matriz exata do 3106 (patch-level):
    NSOperatingSystemVersion v = [NSProcessInfo processInfo].operatingSystemVersion;
    NSInteger maj = v.majorVersion, min = v.minorVersion, pat = v.patchVersion;
    if (maj == 17) return 1;                                          // kernel
    if (maj == 18 && (min < 7 || (min == 7 && pat <= 1))) return 1;   // kernel
    if (maj == 26 && (min < 6 || (min == 6 && pat <= 1))) return 2;   // bad_query
    if (maj == 26 && min == 7 && pat <= 2) return 3;                  // worse_query
    if (maj == 27 && min <= 3) return 3;                              // worse_query (27.3 exp)
    return 0;                                                         // unsupported
}

const char *EXAccessKind(void) {
    switch (AccessBackend()) {
        case 1: return "kernel";
        case 2: return "bad_query";
        case 3: return "worse_query";
        default: return "unsupported";
    }
}

BOOL EXAccessAvailable(void) {
    return AccessBackend() != 0;
}

BOOL EXAppGroupMissing(void) {
    return AccessBackend() == 3 && !worse_query_available();
}

// Cadeia kernel REAL do 3106 (kexploit_opa334 -> proc_self -> sandbox_escape -> probe).
// Falhas são recuperadas (setjmp/longjmp): o app NUNCA é encerrado aqui.
static int KernelSetup(void) {
    if (sandbox_access_is_active() == 1) return 0;
    if (setjmp(g_chainJmp) != 0) {
        g_chainActive = 0;
        return -100; // falha recuperada — o app continua vivo
    }
    g_chainActive = 1;
    int result = 0;
    int ret = kexploit_opa334();
    if (ret != 0) {
        result = -1;
        goto done;
    }
    uint64_t selfProc = proc_self();
    if (selfProc == 0) {
        result = -2;
        goto done;
    }
    int sbx = sandbox_escape(selfProc);
    if (sbx == 0 && sandbox_access_is_active() == 1) {
        result = 0;
    } else {
        // iOS 17/18: kernel R/W sozinho ainda é estado ativo (comportamento do 3106).
        result = 0;
    }
done:
    g_chainActive = 0;
    return result;
}

BOOL EXActivateAccess(void) {
    if (AccessBackend() == 1) return KernelSetup() == 0;
    if (AccessBackend() == 3) {
        worse_query_recover();
        return !EXAppGroupMissing();
    }
    return AccessBackend() != 0;
}

int64_t EXGrantPath(const char *path) {
    if (!path) return -1;
    switch (AccessBackend()) {
        case 1:  return (KernelSetup() == 0) ? 1 : -1;
        case 2:  return bad_query((char *)path, false, NULL, false);
        case 3:  return worse_query_grant(path);
        default: return -1;
    }
}

void EXReleaseHandle(int64_t handle) {
    if (handle < 0) return;
    switch (AccessBackend()) {
        case 1: break;
        case 2: bad_query_release(handle); break;
        case 3: worse_query_release(handle); break;
        default: break;
    }
}

NSString *EXContainerPathForGame(const char *gameId) {
    const char *bundle = GameBundle(gameId);
    if (!bundle) return nil;
    NSString *identifier = [NSString stringWithUTF8String:bundle];

    if (MCMBridgeAvailable()) {
        NSString *error = nil;
        NSString *path = MCMContainerPathForIdentifier(4, identifier, NO, &error);
        if (path.length) return path;
    }
    // Fallback: varredura dos metadados MCM (com grant do diretório pai).
    NSString *root = @"/var/mobile/Containers/Data/Application";
    int64_t handle = EXGrantPath(root.fileSystemRepresentation);
    if (handle >= 0) {
        NSFileManager *fm = [NSFileManager defaultManager];
        for (NSString *entry in [fm contentsOfDirectoryAtPath:root error:nil] ?: @[]) {
            NSString *meta = [[root stringByAppendingPathComponent:entry]
                stringByAppendingPathComponent:@".com.apple.mobile_container_manager.metadata.plist"];
            NSDictionary *plist = [NSDictionary dictionaryWithContentsOfFile:meta];
            if ([plist[@"MCMMetadataIdentifier"] isEqualToString:identifier]) {
                NSString *found = [root stringByAppendingPathComponent:entry];
                EXReleaseHandle(handle);
                return found;
            }
        }
        EXReleaseHandle(handle);
    }
    return nil;
}
