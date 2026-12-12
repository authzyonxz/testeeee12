#import "Core.h"
#import "Access.h"
#import <CommonCrypto/CommonDigest.h>
#include <cerrno>
#include <cstdint>
#include <cstring>
#include <dirent.h>
#include <fcntl.h>
#include <sys/stat.h>
#include <unistd.h>
#include <limits.h>
#include <stdio.h>

namespace {
constexpr NSUInteger Limit = 64 * 1024 * 1024;
struct FD {
    int n;
    explicit FD(int value) : n(value) {}
    ~FD() { if (n >= 0) close(n); }
    FD(const FD&) = delete;
    FD& operator=(const FD&) = delete;
};

BOOL fail(NSError **out, NSInteger code, NSString *pt, NSString *en, NSString *es) {
    if (out) {
        NSString *lang = NSLocale.preferredLanguages.firstObject.lowercaseString;
        NSString *message = [lang hasPrefix:@"pt"] ? pt : ([lang hasPrefix:@"es"] ? es : en);
        *out = [NSError errorWithDomain:@"ExternalIOS.File" code:code
                              userInfo:@{NSLocalizedDescriptionKey:message}];
    }
    return NO;
}

BOOL io(NSError **out, int number) {
    if (out) *out = [NSError errorWithDomain:NSPOSIXErrorDomain code:number userInfo:nil];
    return NO;
}

BOOL validName(NSString *name) {
    if (![name isKindOfClass:NSString.class] || !name.length ||
        [name isEqual:@"."] || [name isEqual:@".."] || [name containsString:@"/"]) return NO;
    NSData *bytes = [name dataUsingEncoding:NSUTF8StringEncoding];
    return bytes.length && bytes.length <= NAME_MAX && !memchr(bytes.bytes, 0, bytes.length);
}

NSArray *keys() {
    return @[@"ff.high", @"ff.neck", @"ff.chest", @"ff.magic", @"ffmax.high", @"ffmax.neck", @"ffmax.chest", @"ffmax.magic"];
}

NSString *digest(NSData *data) {
    unsigned char hash[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256(data.bytes, (CC_LONG)data.length, hash);
    char hex[2 * sizeof(hash) + 1] = {};
    const char *digits = "0123456789abcdef";
    for (size_t i = 0; i < sizeof(hash); ++i) {
        hex[2*i] = digits[hash[i] >> 4];
        hex[2*i+1] = digits[hash[i] & 15];
    }
    return [NSString stringWithUTF8String:hex];
}

NSURL *store(NSError **error) {
    NSFileManager *fm = NSFileManager.defaultManager;
    NSURL *support = [fm URLForDirectory:NSApplicationSupportDirectory inDomain:NSUserDomainMask
                        appropriateForURL:nil create:YES error:error];
    if (!support) return nil;
    NSURL *path = [support URLByAppendingPathComponent:@"ExternalFileBackups" isDirectory:YES];
    return [fm createDirectoryAtURL:path withIntermediateDirectories:YES attributes:nil error:error] ? path : nil;
}

NSURL *record(NSURL *base, NSString *key) {
    return [base URLByAppendingPathComponent:[key stringByAppendingString:@".plist"]];
}

// Read every journal including those for other features, so a damaged entry never
// silently releases the ownership of its target.
NSDictionary *journals(NSURL *base, NSError **error) {
    NSMutableDictionary *all = [NSMutableDictionary dictionary];
    for (NSString *key in keys()) {
        NSURL *url = record(base, key);
        NSError *readError = nil;
        NSData *bytes = [NSData dataWithContentsOfURL:url options:0 error:&readError];
        if (!bytes && [readError.domain isEqual:NSCocoaErrorDomain] &&
            (readError.code == NSFileReadNoSuchFileError || readError.code == NSFileNoSuchFileError)) continue;
        if (!bytes) { if (error) *error = readError; return nil; }
        NSDictionary *j = [NSPropertyListSerialization propertyListWithData:bytes options:NSPropertyListImmutable format:nullptr error:error];
        if (![j isKindOfClass:NSDictionary.class] ||
            ![j[@"parts"] isKindOfClass:NSArray.class] || ![j[@"parts"] count] ||
            ![j[@"root"] isKindOfClass:NSString.class] || ![j[@"parent"] isKindOfClass:NSString.class] ||
            ![j[@"sha"] isKindOfClass:NSString.class] || ![j[@"before"] isKindOfClass:NSString.class]) {
            fail(error, 1, @"Registro de backup danificado.", @"Damaged backup record.", @"Registro de copia dañado."); return nil;
        }
        for (NSString *part in j[@"parts"]) if (!validName(part)) {
            fail(error, 1, @"Caminho de backup inválido.", @"Invalid backup path.", @"Ruta de copia inválida."); return nil;
        }
        all[key] = j;
    }
    return all;
}

NSString *identity(int fd, NSError **error) {
    struct stat s;
    if (fstat(fd, &s)) { io(error, errno); return nil; }
    return [NSString stringWithFormat:@"%llu-%llu", (unsigned long long)s.st_dev, (unsigned long long)s.st_ino];
}

BOOL scan(int directory, NSArray *prefix, NSString *filename, NSMutableArray *hits,
          NSUInteger &remaining, NSError **error) {
    if (prefix.count >= 128) return io(error, ELOOP);
    int copy = dup(directory);
    if (copy < 0) return io(error, errno);
    DIR *entries = fdopendir(copy);
    if (!entries) { int e = errno; close(copy); return io(error, e); }
    BOOL ok = YES;
    int scanError = 0;
    while (ok && hits.count < 2) {
        errno = 0;
        dirent *entry = readdir(entries);
        if (!entry) { scanError = errno; break; }
        if (!strcmp(entry->d_name, ".") || !strcmp(entry->d_name, "..")) continue;
        if (!remaining) { ok = io(error, E2BIG); break; }
        --remaining;
        NSString *name = [[NSFileManager defaultManager] stringWithFileSystemRepresentation:entry->d_name length:strlen(entry->d_name)];
        if (!validName(name)) { ok = io(error, EINVAL); break; }
        struct stat s;
        if (fstatat(directory, entry->d_name, &s, AT_SYMLINK_NOFOLLOW)) { ok = io(error, errno); break; }
        if (S_ISDIR(s.st_mode)) {
            FD child(openat(directory, entry->d_name, O_DIRECTORY | O_NOFOLLOW | O_RDONLY));
            if (child.n < 0) { ok = io(error, errno); break; }
            ok = scan(child.n, [prefix arrayByAddingObject:name], filename, hits, remaining, error);
        } else if (S_ISREG(s.st_mode) && [name isEqualToString:filename]) {
            [hits addObject:[prefix arrayByAddingObject:name]];
        }
    }
    closedir(entries);
    return scanError ? io(error, scanError) : ok;
}

int openParent(int root, NSArray *parts, NSError **error) {
    int current = dup(root);
    for (NSUInteger i = 0; current >= 0 && i + 1 < parts.count; ++i) {
        int next = openat(current, [parts[i] fileSystemRepresentation], O_DIRECTORY | O_NOFOLLOW | O_RDONLY);
        int e = errno;
        close(current);
        current = next;
        errno = e;
    }
    if (current < 0) io(error, errno);
    return current;
}

NSData *snapshot(int dir, NSString *name, struct stat &initial, NSError **error) {
    FD file(openat(dir, name.fileSystemRepresentation, O_NOFOLLOW | O_NONBLOCK | O_RDONLY));
    if (file.n < 0 || fstat(file.n, &initial)) { io(error, errno); return nil; }
    if (!S_ISREG(initial.st_mode) || initial.st_nlink != 1) { io(error, EINVAL); return nil; }
    if (initial.st_size < 0 || (uint64_t)initial.st_size > Limit) { io(error, EFBIG); return nil; }
    NSMutableData *result = [NSMutableData dataWithLength:(NSUInteger)initial.st_size];
    size_t offset = 0;
    while (offset < result.length) {
        ssize_t n = read(file.n, (char *)result.mutableBytes + offset, result.length - offset);
        if (n < 0 && errno == EINTR) continue;
        if (n <= 0) { io(error, n == 0 ? EIO : errno); return nil; }
        offset += (size_t)n;
    }
    return result;
}

BOOL changed(NSError **error) {
    return fail(error, 2, @"O arquivo mudou. O backup foi preservado.",
                @"The file changed. The backup was kept.", @"El archivo cambió. Se conservó la copia.");
}

BOOL replace(int dir, NSString *name, NSData *bytes, const struct stat &expected, NSError **error) {
    NSString *tmp = [@".external-ios-" stringByAppendingString:NSUUID.UUID.UUIDString];
    FD out(openat(dir, tmp.UTF8String, O_EXCL | O_CREAT | O_WRONLY | O_NOFOLLOW, 0600));
    if (out.n < 0) return io(error, errno);
    BOOL ok = YES;
    size_t offset = 0;
    while (offset < bytes.length) {
        ssize_t n = write(out.n, (const char *)bytes.bytes + offset, bytes.length-offset);
        if (n < 0 && errno == EINTR) continue;
        if (n <= 0) { ok = io(error, n ? errno : EIO); break; }
        offset += (size_t)n;
    }
    if (ok && (fchmod(out.n, expected.st_mode & 0777) || fsync(out.n))) ok = io(error, errno);
    struct stat now;
    if (ok && fstatat(dir, name.fileSystemRepresentation, &now, AT_SYMLINK_NOFOLLOW)) ok = io(error, errno);
    if (ok && (now.st_ino != expected.st_ino || now.st_dev != expected.st_dev ||
        now.st_size != expected.st_size || now.st_nlink != 1 ||
        now.st_ctimespec.tv_sec != expected.st_ctimespec.tv_sec ||
        now.st_ctimespec.tv_nsec != expected.st_ctimespec.tv_nsec)) ok = changed(error);
    if (ok && renameat(dir, tmp.UTF8String, dir, name.fileSystemRepresentation)) ok = io(error, errno);
    if (!ok) unlinkat(dir, tmp.UTF8String, 0);
    return ok;
}

typedef BOOL (^Operation)(int, NSString *, NSURL *, NSDictionary *, NSError **);
BOOL coordinate(NSURL *folder, NSString *key, NSError **error, Operation action) {
    if (![keys() containsObject:key ?: @""] || !folder.isFileURL) return io(error, EINVAL);
    @synchronized ([NSFileCoordinator class]) {
        BOOL access = [folder startAccessingSecurityScopedResource];
        int64_t grant = EXGrantPath(folder.fileSystemRepresentation); // camada 3106
        __block NSError *failure = nil;
        NSError *coordError = nil;
        __block BOOL result = NO;
        @try {
            NSFileCoordinator *coordinator = [[NSFileCoordinator alloc] initWithFilePresenter:nil];
            [coordinator coordinateWritingItemAtURL:folder options:NSFileCoordinatorWritingForMerging error:&coordError
                byAccessor:^(NSURL *url) {
                    FD root(open(url.fileSystemRepresentation, O_DIRECTORY | O_NOFOLLOW | O_RDONLY));
                    if (root.n < 0) { io(&failure, errno); return; }
                    NSString *rid = identity(root.n, &failure);
                    NSURL *base = store(&failure);
                    NSDictionary *all = base ? journals(base, &failure) : nil;
                    if (rid && all) result = action(root.n, rid, base, all, &failure);
                }];
        } @finally {
            EXReleaseHandle(grant);
            if (access) [folder stopAccessingSecurityScopedResource];
        }
        if (!result && error) *error = failure ?: coordError;
        return result;
    }
}
}

BOOL EXHasBackup(NSString *key) {
    if (![keys() containsObject:key ?: @""]) return NO;
    @synchronized ([NSFileCoordinator class]) {
        NSURL *base = store(nullptr);
        if (!base) return YES;
        struct stat info;
        // lstat also recognizes damaged records such as dangling symlinks.
        if (lstat(record(base, key).fileSystemRepresentation, &info) == 0) return YES;
        return errno != ENOENT;
    }
}

BOOL EXActive(NSURL *folder, NSString *key) {
    // Keep UI reads light and avoid rescanning the user's directory.
    if (!folder.isFileURL || ![keys() containsObject:key ?: @""]) return NO;
    @synchronized ([NSFileCoordinator class]) {
        BOOL access = [folder startAccessingSecurityScopedResource];
        int64_t grant = EXGrantPath(folder.fileSystemRepresentation);
        @try {
            FD root(open(folder.fileSystemRepresentation, O_DIRECTORY | O_NOFOLLOW | O_RDONLY));
            NSURL *base = store(nullptr);
            if (!base || root.n < 0) return NO;
            NSURL *url = record(base, key);
            NSData *metadata = [NSData dataWithContentsOfURL:url];
            NSDictionary *j = metadata ? [NSPropertyListSerialization propertyListWithData:metadata options:0 format:nullptr error:nullptr] : nil;
            if (![j isKindOfClass:NSDictionary.class]) return NO;
            return [j[@"root"] isEqual:identity(root.n, nullptr)];
        } @finally {
            EXReleaseHandle(grant);
            if (access) [folder stopAccessingSecurityScopedResource];
        }
    }
}

BOOL EXApply(NSURL *folder, NSString *key, NSString *filename, NSData *data, NSString *sha256, NSError **error) {
    if (!validName(filename) || ![data isKindOfClass:NSData.class] || data.length > Limit)
        return fail(error, 3, @"Nome ou tamanho de arquivo inválido.", @"Invalid filename or size.", @"Nombre o tamaño de archivo inválido.");
    NSString *sha = digest(data);
    if (![sha isEqualToString:sha256.lowercaseString]) return fail(error, 4, @"SHA-256 do download incorreto.", @"Download SHA-256 mismatch.", @"SHA-256 de descarga incorrecto.");
    return coordinate(folder, key, error, ^BOOL(int root, NSString *rid, NSURL *base, NSDictionary *all, NSError **e) {
        if (all[key]) return fail(e, 5, @"Já existe um backup. Desative na pasta usada originalmente.", @"A backup exists. Deactivate in the original folder.", @"Ya existe una copia. Desactive en la carpeta original.");
        NSMutableArray *hits = [NSMutableArray array];
        NSUInteger remaining = 250000;
        if (!scan(root, @[], filename, hits, remaining, e)) return NO;
        if (!hits.count) return fail(e, 6, @"Arquivo não encontrado na pasta escolhida.", @"File missing in the selected folder.", @"Archivo ausente en la carpeta elegida.");
        if (hits.count != 1) return fail(e, 7, @"Há vários arquivos com esse nome.", @"Multiple files have this name.", @"Varios archivos tienen ese nombre.");
        NSArray *parts = hits.firstObject;
        FD dir(openParent(root, parts, e));
        if (dir.n < 0) return NO;
        NSString *parent = identity(dir.n, e);
        if (!parent) return NO;
        for (NSDictionary *j in all.allValues) {
            if ([j[@"parent"] isEqual:parent] && [[j[@"parts"] lastObject] isEqual:filename])
                return fail(e, 8, @"Outra função usa este arquivo.", @"Another feature owns this file.", @"Otra función usa este archivo.");
        }
        struct stat original;
        NSData *bytes = snapshot(dir.n, filename, original, e);
        if (!bytes) return NO;
        NSDictionary *journal = @{@"root":rid, @"parent":parent, @"parts":parts, @"sha":sha,
                                  @"before":digest(bytes)};
        NSData *encoded = [NSPropertyListSerialization dataWithPropertyList:journal format:NSPropertyListBinaryFormat_v1_0 options:0 error:e];
        NSURL *backup = [base URLByAppendingPathComponent:[key stringByAppendingString:@".backup"]];
        if (!encoded || ![bytes writeToURL:backup options:NSDataWritingAtomic error:e]) return NO;
        if (![encoded writeToURL:record(base, key) options:NSDataWritingAtomic error:e]) return NO;
        return replace(dir.n, filename, data, original, e);
    });
}

BOOL EXRestore(NSURL *folder, NSString *key, NSError **error) {
    return coordinate(folder, key, error, ^BOOL(int root, NSString *rid, NSURL *base, NSDictionary *all, NSError **e) {
        NSDictionary *j = all[key];
        if (![j[@"root"] isEqual:rid]) return fail(e, 9, @"Backup ausente para esta pasta.", @"No backup for this folder.", @"No hay copia para esta carpeta.");
        NSArray *parts = j[@"parts"];
        FD dir(openParent(root, parts, e));
        if (dir.n < 0) return NO;
        if (![j[@"parent"] isEqual:identity(dir.n, e)]) return changed(e);
        NSURL *backup = [base URLByAppendingPathComponent:[key stringByAppendingString:@".backup"]];
        NSData *original = [NSData dataWithContentsOfURL:backup options:NSDataReadingMappedIfSafe error:e];
        if (!original) return NO;
        if (![digest(original) isEqual:j[@"before"]]) return fail(e, 10, @"Falha de integridade no backup.", @"Backup integrity check failed.", @"Falló la integridad de la copia.");
        NSString *name = parts.lastObject;
        struct stat existing;
        NSData *bytes = snapshot(dir.n, name, existing, e);
        if (!bytes) return NO;
        NSString *current = digest(bytes);
        if (![current isEqual:j[@"before"]]) {
            if (![current isEqual:j[@"sha"]]) return changed(e);
            if (!replace(dir.n, name, original, existing, e)) return NO;
        }
        if (![NSFileManager.defaultManager removeItemAtURL:record(base, key) error:e]) return NO;
        [NSFileManager.defaultManager removeItemAtURL:backup error:nullptr];
        return YES;
    });
}
