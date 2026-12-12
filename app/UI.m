#import <UIKit/UIKit.h>
#import <sys/sysctl.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import "Core.h"
#import "Access.h"
#import "BuildConfig.h"
#import "Navigation.h"

static NSString *T(NSString *pt, NSString *en, NSString *es) {
    NSString *language = NSLocale.preferredLanguages.firstObject.lowercaseString;
    if ([language hasPrefix:@"pt"]) return pt;
    if ([language hasPrefix:@"es"]) return es;
    return en;
}
static NSString *gameName(NSString *game) { return [game isEqual:@"ffmax"] ? @"Free Fire MAX" : @"Free Fire"; }
static NSArray<NSString *> *features(void) { return @[@"high", @"neck", @"chest", @"magic"]; }
static NSString *featureName(NSUInteger index) {
    return @[T(@"HS alto", @"High HS", @"HS alto"), T(@"HS pescoço + antena", @"Neck HS + antenna", @"HS cuello + antena"),
             T(@"HS peito", @"Chest HS", @"HS pecho"), T(@"Bala mágica", @"Magic bullet", @"Bala mágica")][index];
}
static NSString *pref(NSString *key) { return [NSUserDefaults.standardUserDefaults stringForKey:key]; }
static void save(id value, NSString *key) { [NSUserDefaults.standardUserDefaults setObject:value forKey:key]; }
static NSString *folderKey(NSString *game) { return [@"folder." stringByAppendingString:game]; }
static NSURL *folderURL(NSString *game) {
    NSString *key = folderKey(game);
    NSData *bookmark = [NSUserDefaults.standardUserDefaults dataForKey:key];
    if (!bookmark) return nil;
    BOOL stale = NO;
    NSURL *url = [NSURL URLByResolvingBookmarkData:bookmark options:0 relativeToURL:nil bookmarkDataIsStale:&stale error:NULL];
    if (stale && [url startAccessingSecurityScopedResource]) {
        NSData *fresh = [url bookmarkDataWithOptions:NSURLBookmarkCreationMinimalBookmark includingResourceValuesForKeys:nil relativeToURL:nil error:NULL];
        if (fresh) save(fresh,key);
        [url stopAccessingSecurityScopedResource];
    }
    return url;
}
static NSString *gameKey(NSString *game, NSString *feature) {
    return [NSString stringWithFormat:@"%@.%@", game, feature];
}
static NSString *systemValue(const char *key) {
    char value[128] = {0};
    size_t size = sizeof(value);
    if (sysctlbyname(key, value, &size, NULL, 0) != 0) return @"—";
    return [NSString stringWithUTF8String:value] ?: @"—";
}
static UIColor *ink(void) { return [UIColor colorWithWhite:0.10 alpha:1]; }
static UIColor *secondaryInk(void) { return [UIColor colorWithWhite:0.37 alpha:1]; }
static UIColor *cardColor(void) { return [UIColor colorWithWhite:0.965 alpha:1]; }
static UIImage *symbol(NSString *name, CGFloat size, UIImageSymbolWeight weight) {
    UIImageSymbolConfiguration *configuration = [UIImageSymbolConfiguration configurationWithPointSize:size weight:weight];
    return [UIImage systemImageNamed:name withConfiguration:configuration];
}
static void styleAlert(UIAlertController *controller) {
    controller.overrideUserInterfaceStyle = UIUserInterfaceStyleLight;
    controller.view.tintColor = ink();
}
static BOOL sameOrigin(NSURL *a, NSURL *b) {
    return [b.scheme.lowercaseString isEqual:@"https"] && [a.host.lowercaseString isEqual:b.host.lowercaseString] &&
           [(a.port ?: @443) isEqual:(b.port ?: @443)] && !b.user && !b.password;
}
static NSError *uiError(NSString *reason) {
    return [NSError errorWithDomain:@"ExternalUI" code:1 userInfo:@{NSLocalizedDescriptionKey:reason}];
}

@interface EXScreen : UITableViewController <UIDocumentPickerDelegate, NSURLSessionTaskDelegate>
@property(nonatomic) BOOL account, busy, checkingStates, pendingEnable;
@property(nonatomic, copy) NSString *game, *version, *message, *pickerGame;
@property(nonatomic, copy) NSArray<NSDictionary *> *releases;
@property(nonatomic, strong) NSMutableDictionary<NSString *, NSNumber *> *states;
@property(nonatomic, strong) NSURLSession *session;
@property(nonatomic, strong) NSURLSessionTask *catalogTask;
@property(nonatomic) NSUInteger generation;
@property(nonatomic, strong) dispatch_queue_t workQueue;
@property(nonatomic, copy) NSString *pendingFeature;
@property(nonatomic, copy) NSDictionary *pendingRelease;
@end

@implementation EXScreen
- (void)viewDidLoad {
    [super viewDidLoad];
    self.game = @"ff";
    self.releases = @[];
    self.states = [NSMutableDictionary dictionary];
    self.workQueue = dispatch_queue_create("com.ruanwq.externalios.files", DISPATCH_QUEUE_SERIAL);
    self.tableView.backgroundColor = UIColor.whiteColor;
    self.tableView.tintColor = ink();
    self.tableView.cellLayoutMarginsFollowReadableWidth = YES;
    self.tableView.separatorColor = [UIColor colorWithWhite:0.87 alpha:1];
    self.tableView.sectionHeaderHeight = UITableViewAutomaticDimension;
    self.tableView.sectionFooterHeight = UITableViewAutomaticDimension;
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 54;
    if (!self.account) {
        self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh target:self action:@selector(loadCatalog)];
        NSURLSessionConfiguration *cfg = NSURLSessionConfiguration.ephemeralSessionConfiguration;
        cfg.timeoutIntervalForRequest = 30;
        cfg.timeoutIntervalForResource = 180;
        self.session = [NSURLSession sessionWithConfiguration:cfg delegate:self delegateQueue:nil];
        [self refreshStates:nil];
        [self loadCatalog];
    } else {
        UIDevice.currentDevice.batteryMonitoringEnabled = YES;
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(deviceChanged:) name:UIDeviceBatteryLevelDidChangeNotification object:nil];
    }
}
- (void)deviceChanged:(NSNotification *)note {
    if (self.isViewLoaded && self.view.window) [self refreshBattery];
}
- (void)refreshBattery {
    NSIndexPath *batteryRow = [NSIndexPath indexPathForRow:0 inSection:1];
    if (![self.tableView.indexPathsForVisibleRows containsObject:batteryRow]) return;
    [UIView performWithoutAnimation:^{
        [self.tableView reloadRowsAtIndexPaths:@[batteryRow]
                             withRowAnimation:UITableViewRowAnimationNone];
    }];
}
- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    if (self.account) [self refreshBattery];
}
- (void)refreshStates:(void (^)(void))completion {
    self.checkingStates = YES;
    dispatch_async(self.workQueue, ^{
        NSMutableDictionary *states = [NSMutableDictionary dictionary];
        for (NSString *game in @[@"ff", @"ffmax"]) {
            for (NSString *feature in features()) {
                NSString *key = gameKey(game, feature);
                states[key] = @(EXHasBackup(key));
            }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            self.states = states;
            self.checkingStates = NO;
            [self.tableView reloadData];
            if (completion) completion();
        });
    });
}
- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task willPerformHTTPRedirection:(NSHTTPURLResponse *)response newRequest:(NSURLRequest *)request completionHandler:(void (^)(NSURLRequest *))completionHandler {
    completionHandler(sameOrigin(task.originalRequest.URL, request.URL) ? request : nil);
}
- (NSArray<NSString *> *)versions {
    NSMutableOrderedSet *versions = [NSMutableOrderedSet orderedSet];
    for (NSDictionary *r in self.releases) if ([r[@"game"] isEqual:self.game]) [versions addObject:r[@"version"]];
    return [versions.array sortedArrayUsingComparator:^NSComparisonResult(NSString *a, NSString *b) {
        return [b compare:a options:NSNumericSearch];
    }];
}
- (void)selectVersion {
    NSArray *versions = [self versions];
    NSString *saved = pref([@"version." stringByAppendingString:self.game]);
    self.version = [versions containsObject:saved] ? saved : versions.firstObject;
}
- (NSDictionary *)releaseFor:(NSString *)feature {
    for (NSDictionary *r in self.releases)
        if ([r[@"game"] isEqual:self.game] && [r[@"version"] isEqual:self.version] && [r[@"feature"] isEqual:feature]) return r;
    return nil;
}
- (void)loadCatalog {
    if (self.busy) return;
    [self.catalogTask cancel];
    NSUInteger serial = ++self.generation;
    NSURL *base = EXCatalogOrigin();
    self.message = base ? (self.releases.count ? nil : T(@"Buscando versões…", @"Loading versions…", @"Buscando versiones…")) :
        T(@"Catálogo indisponível nesta versão.", @"Catalog unavailable in this version.", @"Catálogo no disponible en esta versión.");
    if (!self.releases.count) [self.tableView reloadData];
    if (!base) return;
    self.catalogTask = [self.session downloadTaskWithURL:[NSURL URLWithString:@"/api/catalog" relativeToURL:base].absoluteURL
        completionHandler:^(NSURL *file, NSURLResponse *response, NSError *error) {
        NSArray *releases = nil;
        NSString *issue = error.localizedDescription;
        NSInteger status = [(NSHTTPURLResponse *)response statusCode];
        if (!issue && status != 200) issue = [NSString stringWithFormat:@"HTTP %ld", (long)status];
        if (!issue) {
            NSNumber *size = nil;
            [file getResourceValue:&size forKey:NSURLFileSizeKey error:NULL];
            NSData *data = size && size.unsignedLongLongValue <= 4*1024*1024 ? [NSData dataWithContentsOfURL:file] : nil;
            id json = data ? [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL] : nil;
            id rows = [json isKindOfClass:NSDictionary.class] ? json[@"releases"] : nil;
            BOOL valid = [rows isKindOfClass:NSArray.class];
            if (valid) for (id r in rows) {
                if (![r isKindOfClass:NSDictionary.class]) { valid = NO; break; }
                for (NSString *key in @[@"game",@"feature",@"version",@"filename",@"url",@"sha256"]) {
                    if (![r[key] isKindOfClass:NSString.class] || ![r[key] length]) { valid = NO; break; }
                }
                if (!valid) break;
            }
            if (valid) releases = rows;
            else issue = T(@"O catálogo recebido é inválido.", @"The server returned an invalid catalog.", @"El catálogo recibido es inválido.");
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            if (serial != self.generation) return;
            if (releases) self.releases = releases;
            self.message = issue;
            [self selectVersion];
            [self.tableView reloadData];
        });
    }];
    [self.catalogTask resume];
}
- (void)alert:(NSString *)title detail:(NSString *)detail {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:title message:detail preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:T(@"Fechar",@"Close",@"Cerrar") style:UIAlertActionStyleDefault handler:nil]];
    styleAlert(a);
    [self presentViewController:a animated:YES completion:nil];
}
- (void)setWorking:(BOOL)busy {
    self.busy = busy;
    self.navigationItem.rightBarButtonItem.enabled = !busy;
    self.tabBarController.tabBar.userInteractionEnabled = !busy;
    [self.tableView reloadData];
}
- (void)clearPending {
    self.pendingFeature = nil;
    self.pendingRelease = nil;
    self.pickerGame = nil;
}
- (void)finish:(BOOL)success enabling:(BOOL)enabling error:(NSError *)error {
    dispatch_async(dispatch_get_main_queue(), ^{
        NSString *game = self.pickerGame;
        NSString *feature = self.pendingFeature;
        NSDictionary *release = self.pendingRelease;
        [self clearPending];
        [self refreshStates:^{
            [self setWorking:NO];
            NSString *title = success ? (enabling ? T(@"Injetado com sucesso", @"Applied successfully", @"Inyectado con éxito") :
                T(@"Desativado com sucesso", @"Disabled successfully", @"Desactivado con éxito")) :
                T(@"Falha na operação", @"Operation failed", @"Error en la operación");
            if (success) {
                [self alert:title detail:nil];
                return;
            }
            UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:error.localizedDescription preferredStyle:UIAlertControllerStyleAlert];
            BOOL hasBackup = NO;
            for (NSString *item in features()) hasBackup |= self.states[gameKey(game, item)].boolValue;
            if (enabling && !hasBackup) {
                [alert addAction:[UIAlertAction actionWithTitle:T(@"Trocar pasta", @"Change folder", @"Cambiar carpeta") style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
                    self.pickerGame = game;
                    self.pendingFeature = feature;
                    self.pendingRelease = release;
                    self.pendingEnable = YES;
                    [self setWorking:YES];
                    [self selectFolder];
                }]];
            }
            [alert addAction:[UIAlertAction actionWithTitle:T(@"Fechar", @"Close", @"Cerrar") style:UIAlertActionStyleCancel handler:nil]];
            styleAlert(alert);
            [self presentViewController:alert animated:YES completion:nil];
        }];
    });
}
- (void)selectFolder {
    UIDocumentPickerViewController *picker = [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[UTTypeFolder] asCopy:NO];
    picker.delegate = self;
    picker.title = gameName(self.pickerGame);
    picker.modalPresentationStyle = UIModalPresentationFullScreen;
    picker.overrideUserInterfaceStyle = UIUserInterfaceStyleLight;
    picker.view.tintColor = ink();
    void (^present)(void) = ^{ [self presentViewController:picker animated:YES completion:nil]; };
    if (self.presentedViewController) [self afterControllerCloses:self.presentedViewController perform:present];
    else present();
}
- (BOOL)folderMatchesBackups:(NSURL *)folder game:(NSString *)game {
    for (NSString *feature in features()) {
        NSString *key = gameKey(game, feature);
        if (EXHasBackup(key) && !EXActive(folder, key)) return NO;
    }
    return YES;
}
- (void)toggle:(UISwitch *)sender {
    BOOL enable = sender.on;
    NSString *feature = features()[sender.tag];
    NSDictionary *release = [self releaseFor:feature];
    if (self.busy || self.checkingStates || (enable && !release)) {
        [self.tableView reloadData];
        return;
    }
    self.pendingFeature = feature;
    self.pendingEnable = enable;
    self.pendingRelease = release;
    self.pickerGame = self.game;
    NSString *game = self.game;
    [self setWorking:YES];
    dispatch_async(self.workQueue, ^{
        NSURL *folder = folderURL(game);
        BOOL access = [folder startAccessingSecurityScopedResource];
        BOOL usable = access && [self folderMatchesBackups:folder game:game];
        if (access) [folder stopAccessingSecurityScopedResource];
        // Camada 3106: resolve o container do jogo automaticamente
        // (sem o seletor de pasta) quando o acesso está disponível.
        NSString *container = EXContainerPathForGame(game.UTF8String);
        NSURL *autoFolder = container.length
            ? [NSURL fileURLWithPath:container isDirectory:YES] : nil;
        BOOL autoUsable = autoFolder != nil && [self folderMatchesBackups:autoFolder game:game];
        dispatch_async(dispatch_get_main_queue(), ^{
            if (usable) [self executePending:folder];
            else if (autoUsable) [self executePending:autoFolder];
            else [self selectFolder];
        });
    });
}
- (void)executePending:(NSURL *)folder {
    BOOL enable = self.pendingEnable;
    NSString *key = gameKey(self.pickerGame, self.pendingFeature);
    NSDictionary *release = self.pendingRelease;
    void (^perform)(NSData *, NSError *) = ^(NSData *bytes, NSError *error) {
        dispatch_async(self.workQueue, ^{
            NSError *failure = error;
            BOOL success = NO;
            if (!failure) {
                if (enable) success = EXApply(folder, key, release[@"filename"], bytes, release[@"sha256"], &failure);
                else success = EXRestore(folder, key, &failure);
            }
            [self finish:success enabling:enable error:failure];
        });
    };
    if (!enable) {
        perform(nil, nil);
        return;
    }
    NSURL *base = EXCatalogOrigin();
    NSURL *url = [NSURL URLWithString:release[@"url"] relativeToURL:base].absoluteURL;
    if (!sameOrigin(base, url)) {
        [self finish:NO enabling:YES error:uiError(T(@"Endereço de download inválido.", @"Invalid download address.", @"Dirección de descarga inválida."))];
        return;
    }
    [[self.session downloadTaskWithURL:url completionHandler:^(NSURL *file, NSURLResponse *response, NSError *error) {
        NSData *data = nil;
        if (!error && [(NSHTTPURLResponse *)response statusCode] != 200)
            error = uiError([NSString stringWithFormat:@"HTTP %ld", (long)[(NSHTTPURLResponse *)response statusCode]]);
        if (!error) {
            NSNumber *size = nil;
            [file getResourceValue:&size forKey:NSURLFileSizeKey error:&error];
            if (!error && size.unsignedLongLongValue > 64ULL*1024*1024)
                error = uiError(T(@"O arquivo excede 64 MiB.", @"The file exceeds 64 MiB.", @"El archivo supera los 64 MiB."));
            if (!error) data = [NSData dataWithContentsOfURL:file options:NSDataReadingMappedIfSafe error:&error];
        }
        perform(data, error);
    }] resume];
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return 2; }
- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)section {
    if (self.account) return section == 0 ? 1 : 5;
    return section == 0 ? 2 : features().count;
}
- (NSString *)tableView:(UITableView *)tv titleForHeaderInSection:(NSInteger)section {
    if (self.account) {
        if (section == 0) return nil;
        return T(@"Sistema", @"System", @"Sistema");
    }
    return section == 0 ? T(@"Jogo",@"Game",@"Juego") : T(@"Funções",@"Features",@"Funciones");
}
- (NSString *)tableView:(UITableView *)tv titleForFooterInSection:(NSInteger)section {
    if (self.account) return section == 1 ? @"© ruanwq. All rights reserved." : nil;
    if (section == 0) return self.message ?: (self.version ? nil : T(@"Nenhuma versão publicada.",@"No published versions.",@"Ninguna versión publicada."));
    if (self.busy) return T(@"Operação em andamento…",@"Operation in progress…",@"Operación en curso…");
    return nil;
}
- (void)changeGame:(UISegmentedControl *)sender {
    self.game = sender.selectedSegmentIndex == 1 ? @"ffmax" : @"ff";
    [self selectVersion];
    [self.tableView reloadData];
}
- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)p {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    cell.backgroundColor = cardColor();
    cell.tintColor = ink();
    UIListContentConfiguration *row = [UIListContentConfiguration valueCellConfiguration];
    row.textProperties.color = ink();
    row.secondaryTextProperties.color = secondaryInk();
    row.textProperties.numberOfLines = 0;
    row.secondaryTextProperties.numberOfLines = 0;
    row.imageProperties.tintColor = ink();
    row.imageProperties.reservedLayoutSize = CGSizeMake(26, 24);
    row.imageToTextPadding = 12;
    row.directionalLayoutMargins = NSDirectionalEdgeInsetsMake(14, 16, 14, 16);
    if (!self.account && p.section == 0 && p.row == 0) {
        UISegmentedControl *seg = [[UISegmentedControl alloc] initWithItems:@[@"Free Fire", @"Free Fire MAX"]];
        seg.selectedSegmentIndex = [self.game isEqual:@"ff"] ? 0 : 1;
        seg.enabled = !self.busy;
        seg.backgroundColor = [UIColor colorWithWhite:0.91 alpha:1];
        seg.selectedSegmentTintColor = UIColor.whiteColor;
        [seg setTitleTextAttributes:@{NSForegroundColorAttributeName:secondaryInk()} forState:UIControlStateNormal];
        [seg setTitleTextAttributes:@{NSForegroundColorAttributeName:ink()} forState:UIControlStateSelected];
        [seg addTarget:self action:@selector(changeGame:) forControlEvents:UIControlEventValueChanged];
        seg.translatesAutoresizingMaskIntoConstraints = NO;
        [cell.contentView addSubview:seg];
        UILayoutGuide *g = cell.contentView.layoutMarginsGuide;
        [NSLayoutConstraint activateConstraints:@[[seg.leadingAnchor constraintEqualToAnchor:g.leadingAnchor],
            [seg.trailingAnchor constraintEqualToAnchor:g.trailingAnchor], [seg.topAnchor constraintEqualToAnchor:g.topAnchor],
            [seg.bottomAnchor constraintEqualToAnchor:g.bottomAnchor]]];
        return cell;
    } else if (!self.account && p.section == 0) {
        row.image = symbol(@"square.stack.3d.up", 18, UIImageSymbolWeightMedium);
        row.text = T(@"Versão publicada",@"Published version",@"Versión publicada");
        row.secondaryText = self.version ?: @"—";
        cell.accessoryType = self.versions.count ? UITableViewCellAccessoryDisclosureIndicator : UITableViewCellAccessoryNone;
    } else if (!self.account) {
        NSString *feature = features()[p.row];
        NSString *key = gameKey(self.game, feature);
        BOOL active = self.states[key].boolValue;
        row.image = symbol(@[@"scope", @"antenna.radiowaves.left.and.right", @"scope", @"scope"][p.row], 18, UIImageSymbolWeightMedium);
        row.text = featureName(p.row);
        UISwitch *toggle = [UISwitch new];
        toggle.onTintColor = ink();
        toggle.on = active;
        toggle.tag = p.row;
        toggle.enabled = !self.busy && !self.checkingStates && (active || [self releaseFor:feature] != nil);
        toggle.accessibilityLabel = row.text;
        [toggle addTarget:self action:@selector(toggle:) forControlEvents:UIControlEventValueChanged];
        cell.accessoryView = toggle;
    } else if (p.section == 0) {
        row = [UIListContentConfiguration subtitleCellConfiguration];
        row.directionalLayoutMargins = NSDirectionalEdgeInsetsMake(20, 18, 20, 18);
        row.imageToTextPadding = 16;
        row.image = symbol(@"iphone", 36, UIImageSymbolWeightRegular);
        row.imageProperties.tintColor = ink();
        row.textProperties.font = [UIFont preferredFontForTextStyle:UIFontTextStyleTitle2];
        row.textProperties.color = ink();
        row.textProperties.numberOfLines = 0;
        row.secondaryTextProperties.color = secondaryInk();
        row.secondaryTextProperties.numberOfLines = 0;
        row.text = UIDevice.currentDevice.name;
        row.secondaryText = [NSString stringWithFormat:@"%@ · %@", T(@"Modelo", @"Model", @"Modelo"), systemValue("hw.machine")];
    } else if (p.section == 1) {
        row.image = symbol(@[@"battery.100", @"square.stack.3d.up", @"number", @"checkmark.seal", @"key.icloud"][p.row], 17, UIImageSymbolWeightMedium);
        row.text = @[T(@"Bateria",@"Battery",@"Batería"), @"iOS", @"Build", T(@"Compatibilidade",@"Compatibility",@"Compatibilidad"), T(@"Acesso",@"Access",@"Acceso")][p.row];
        float level = UIDevice.currentDevice.batteryLevel;
        NSString *battery = level < 0 ? @"—" : [NSString stringWithFormat:@"%.0f%%",level*100];
        BOOL compatible = EXAccessAvailable() && !EXAppGroupMissing();
        const char *kind = EXAccessKind();
        NSString *accessText = [NSString stringWithFormat:@"%s", kind];
        if ([accessText isEqual:@"kernel"]) accessText = T(@"kernel · toque para ativar", @"kernel · tap to activate", @"kernel · toca para activar");
        row.secondaryText = @[battery, UIDevice.currentDevice.systemVersion, systemValue("kern.osversion"), compatible ?
            T(@"Compatível",@"Compatible",@"Compatible") : T(@"Requer iOS 17–27",@"Requires iOS 17–27",@"Requiere iOS 17–27"), accessText][p.row];
        if (p.row == 4) cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    }
    cell.contentConfiguration = row;
    return cell;
}
- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)p {
    [tv deselectRowAtIndexPath:p animated:YES];
    if (self.busy) return;
    if (self.account && p.section == 1 && p.row == 4) {
        [self activateAccess];
        return;
    }
    if (!self.account && p.section == 0 && p.row == 1 && self.versions.count) {
        UIAlertController *a = [UIAlertController alertControllerWithTitle:gameName(self.game) message:nil preferredStyle:UIAlertControllerStyleActionSheet];
        for (NSString *version in self.versions) {
            [a addAction:[UIAlertAction actionWithTitle:version style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
                self.version = version;
                save(version,[@"version." stringByAppendingString:self.game]);
                [tv reloadData];
            }]];
        }
        [a addAction:[UIAlertAction actionWithTitle:T(@"Cancelar",@"Cancel",@"Cancelar") style:UIAlertActionStyleCancel handler:nil]];
        a.popoverPresentationController.sourceView = tv;
        a.popoverPresentationController.sourceRect = [tv rectForRowAtIndexPath:p];
        styleAlert(a);
        [self presentViewController:a animated:YES completion:nil];
    }
}
- (void)activateAccess {
    [self setWorking:YES];
    dispatch_async(self.workQueue, ^{
        BOOL ok = EXActivateAccess();
        dispatch_async(dispatch_get_main_queue(), ^{
            [self setWorking:NO];
            [self alert:T(@"Acesso",@"Access",@"Acceso")
                 detail:ok ? T(@"Acesso ativado com sucesso.",@"Access activated successfully.",@"Acceso activado con éxito.")
                           : T(@"Não foi possível ativar o acesso. Tente novamente.",@"Could not activate access. Try again.",@"No se pudo activar el acceso. Inténtalo de nuevo.")];
            [self.tableView reloadData];
        });
    });
}
- (void)afterControllerCloses:(UIViewController *)controller perform:(void (^)(void))completion {
    if (controller.isBeingDismissed && controller.transitionCoordinator) {
        BOOL scheduled = [controller.transitionCoordinator animateAlongsideTransition:nil completion:^(id<UIViewControllerTransitionCoordinatorContext> context) {
            completion();
        }];
        if (scheduled) return;
    }
    if (controller.presentingViewController) [controller dismissViewControllerAnimated:YES completion:completion];
    else completion();
}
- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    NSURL *url = urls.firstObject;
    NSString *game = self.pickerGame;
    [self afterControllerCloses:controller perform:^{
        dispatch_async(self.workQueue, ^{
            NSError *error = nil;
            NSData *bookmark = nil;
            BOOL access = [url startAccessingSecurityScopedResource];
            if (access) {
                if ([self folderMatchesBackups:url game:game]) {
                    bookmark = [url bookmarkDataWithOptions:NSURLBookmarkCreationMinimalBookmark includingResourceValuesForKeys:nil relativeToURL:nil error:&error];
                } else {
                    error = uiError(T(@"Selecione a pasta original para restaurar as funções ativas.", @"Select the original folder to restore active features.", @"Selecciona la carpeta original para restaurar las funciones activas."));
                }
                [url stopAccessingSecurityScopedResource];
            } else {
                error = uiError(T(@"A pasta selecionada está indisponível. Tente novamente.", @"The selected folder is unavailable. Try again.", @"La carpeta seleccionada no está disponible. Inténtalo de nuevo."));
            }
            dispatch_async(dispatch_get_main_queue(), ^{
                if (bookmark) {
                    save(bookmark, folderKey(game));
                    [self executePending:url];
                } else {
                    [self finish:NO enabling:self.pendingEnable error:error];
                }
            });
        });
    }];
}
- (void)documentPickerWasCancelled:(UIDocumentPickerViewController *)controller {
    [self afterControllerCloses:controller perform:^{
        [self clearPending];
        [self setWorking:NO];
    }];
}

@end

// Selector checks below guard the iOS 15 setters on older systems.
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wunguarded-availability-new"
UIViewController *ExternalRoot(void) {
    UITabBarController *tabs = EXCreateTabController();
    tabs.overrideUserInterfaceStyle = UIUserInterfaceStyleLight;
    tabs.view.tintColor = ink();
    UITabBarAppearance *bar = [UITabBarAppearance new];
    [bar configureWithOpaqueBackground];
    bar.backgroundColor = UIColor.whiteColor;
    bar.shadowColor = [UIColor colorWithWhite:0.88 alpha:1];
    for (UITabBarItemAppearance *layout in @[bar.stackedLayoutAppearance, bar.inlineLayoutAppearance, bar.compactInlineLayoutAppearance]) {
        layout.normal.iconColor = secondaryInk();
        layout.normal.titleTextAttributes = @{NSForegroundColorAttributeName: secondaryInk()};
        layout.selected.iconColor = ink();
        layout.selected.titleTextAttributes = @{NSForegroundColorAttributeName: ink()};
    }
    tabs.tabBar.standardAppearance = bar;
    tabs.tabBar.tintColor = ink();
    tabs.tabBar.unselectedItemTintColor = secondaryInk();
    if ([tabs.tabBar respondsToSelector:@selector(setScrollEdgeAppearance:)]) {
        tabs.tabBar.scrollEdgeAppearance = bar;
    }

    UINavigationBarAppearance *navigation = [UINavigationBarAppearance new];
    [navigation configureWithOpaqueBackground];
    navigation.backgroundColor = UIColor.whiteColor;
    navigation.shadowColor = UIColor.clearColor;
    navigation.titleTextAttributes = @{NSForegroundColorAttributeName: ink()};
    navigation.largeTitleTextAttributes = @{NSForegroundColorAttributeName: ink()};

    NSMutableArray *controllers = [NSMutableArray array];
    for (NSUInteger i = 0; i < 2; ++i) {
        EXScreen *screen = [[EXScreen alloc] initWithStyle:UITableViewStyleInsetGrouped];
        screen.account = i == 1;
        NSString *title = i ? T(@"Conta",@"Account",@"Cuenta") : T(@"Início",@"Home",@"Inicio");
        screen.title = i ? title : @"External iOS";
        UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:screen];
        nav.navigationBar.prefersLargeTitles = NO;
        nav.navigationBar.tintColor = ink();
        nav.navigationBar.standardAppearance = navigation;
        nav.navigationBar.compactAppearance = navigation;
        nav.navigationBar.scrollEdgeAppearance = navigation;
        if ([nav.navigationBar respondsToSelector:@selector(setCompactScrollEdgeAppearance:)]) {
            nav.navigationBar.compactScrollEdgeAppearance = navigation;
        }
        NSString *normal = i ? @"person" : @"house";
        NSString *selected = i ? @"person" : @"house";
        nav.tabBarItem = [[UITabBarItem alloc] initWithTitle:title image:symbol(normal, 20, UIImageSymbolWeightMedium)
            selectedImage:symbol(selected, 20, UIImageSymbolWeightSemibold)];
        [controllers addObject:nav];
    }
    tabs.viewControllers = controllers;
    return tabs;
}
#pragma clang diagnostic pop
