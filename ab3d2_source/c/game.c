#include "game.h"
#include "game_mod.h"
#include "devmode.h"

extern void game_LoadPreferences(void);
extern void game_SavePreferences(void);

extern void Res_InitGameLink(void);
extern void Res_FreeGameLink(void);

extern void* GLF_DatabasePtr_l;

//#include <stdio.h>

/**
 * Startup
 *
 * Load the mod properties, progress and prefs
 */
void Game_Init(void) {
    Res_InitGameLink();
    GMod_Init();
    game_LoadPreferences();

//     dprintf("Gamelink loaded at %p\n", GLF_DatabasePtr_l);
//
//     FILE *dump = fopen("T:patched_test.lnk", "wb");
//     if (dump) {
//         fwrite(GLF_DatabasePtr_l, 1, 86268, dump);
//         fclose(dump);
//         dprintf("Saved patched link file data\n");
//     }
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
