#include "game.h"
#include "game_mod.h"
extern void game_LoadPreferences(void);
extern void game_SavePreferences(void);

extern void Res_InitGameLink(void);
extern void Res_FreeGameLink(void);

/**
 * Startup
 *
 * Load the mod properties, progress and prefs
 */
void Game_Init(void) {
    Res_InitGameLink();
    GMod_Init();
    game_LoadPreferences();
}

/**
 * Shutdown
 *
 * Persist progress and prefs, then free up any loaded stuff
 */
void Game_Done(void) {
    game_SavePreferences();
    GMod_Done();
    Res_FreeGameLink();
}
