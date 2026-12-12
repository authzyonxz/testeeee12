#import <Foundation/Foundation.h>

#ifdef __cplusplus
extern "C" {
#endif

// Camada de acesso herdada do 3106 (sem jailbreak):
//   kernel    : iOS 17.0–18.7.1 (ativação manual)
//   bad_query : iOS 26.0–26.6.1
//   worse_query: iOS 26.7–27.2.1 (+27.3.x experimental, exige App Group)
const char *EXAccessKind(void);
BOOL EXAccessAvailable(void);
BOOL EXActivateAccess(void);        // cadeia kernel (10–30s; chame fora da main thread)
BOOL EXAppGroupMissing(void);

// Sandbox grant de um caminho (handle >= 0 = ok). Kernel escapado retorna 1.
int64_t EXGrantPath(const char *path);
void EXReleaseHandle(int64_t handle);

// Container de dados do jogo: "ff" -> com.dts.freefireth · "ffmax" -> com.dts.freefiremax
NSString *EXContainerPathForGame(const char *gameId);

#ifdef __cplusplus
}
#endif
