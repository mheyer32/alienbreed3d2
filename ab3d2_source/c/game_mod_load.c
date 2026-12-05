#include <stdio.h>
#include "game_mod.h"
#include "devmode.h"
#include <proto/exec.h>
#include "system.h"
#include "game.h"
#include "alien_defs.h"
#include "anim_defs.h"

/**
 * game_mod_load.c
 *
 * Code for loading and parsing the main game modification files and associated game progress.
 *
 */

extern char const GMod_PropertiesFile[];
extern char const GMod_ProgressFile[];

#if defined(DEV)
static char const* aRuleNames[] = {
    "KillCount",      // 0
    "GroupKillCount", // 1
    "ZoneFound",      // 2
    "TimeImproved",   // 3
    "PlayerDied",     // 4
    "Collected",      // 5
};
#endif

/**
 * For every rule type, there are game event signal bits that should be set before we bother wasting
 * time checking achievements.
 */
static UWORD gmod_AchievementRuleSignalMask[] = {
    1 << GAME_EVENTBIT_KILL,
    1 << GAME_EVENTBIT_KILL,
    1 << GAME_EVENTBIT_ZONE_CHANGE,
    1 << GAME_EVENTBIT_LEVEL_START,
    1 << GAME_EVENTBIT_LEVEL_START,
    1 << GAME_EVENTBIT_ADD_INVENTORY,
};

/**********************************************************************************************************************/

/**
 * gmod_ResolveReward()
 *
 * For a given initial reward reference, resolves an offset to the actual in memory location of the GMod_Reward
 * instance.
 */
static GMod_Reward* gmod_ResolveReward(GMod_Reward const* rewardPtr, GMF_ChunkHeader const* rewardChunkPtr)
{
    return (GMod_Reward*)((UBYTE*)rewardPtr + (size_t)rewardChunkPtr);
}

/**
 * gmod_ParseSpecialAmmoBonuses()
 *
 * Parser for the Special Ammo Bonuses Chunk
 *
 * Parser is only called if the chunk exists, so assumptions about the pointer are safe.
 */
BOOL gmod_ParseSpecialAmmoBonuses(GMF_ChunkHeader const* chunkHeaderPtr, GMF_Data* GMFDataPtr)
{
//     dprintf(
//         "\tgmod_ParseSpecialAmmoBonuses() %.*s\n",
//         4, chunkHeaderPtr->ch_Ident.id_Text
//     );
    GMF_ChunkHeader const* rewardChunkPtr = GMF_LocateChunk(GMFDataPtr, IDENT_RWRD);
    GMod_SpecialAmmoBonus* pSPAB = (GMod_SpecialAmmoBonus*)GMF_ChunkData(chunkHeaderPtr);
    while (pSPAB->spab_Index != 0xFFFF) {
        if (pSPAB->spab_RewardPtr != NULL) {
//             dprintf(
//                 "\t\tResolving SPAB %d [%d]\n\t\t\tReward [%p + %zu] ",
//                 (int)pSPAB->spab_Index,
//                 (int)pSPAB->spab_AmmoID,
//                 rewardChunkPtr,
//                 (size_t)pSPAB->spab_RewardPtr
//             );
            GMod_Reward* rewardPtr   = gmod_ResolveReward(pSPAB->spab_RewardPtr, rewardChunkPtr);
            rewardPtr->rwrd_DescriptionPtr = GMF_ResolveString(rewardPtr->rwrd_DescriptionPtr, GMFDataPtr);
            pSPAB->spab_RewardPtr     = rewardPtr;
//            dputs(rewardPtr->rwrd_DescriptionPtr);
        }
        ++pSPAB;
    }
    return TRUE;
}

/**
 * gmod_ParseAchievements()
 *
 * Parser for the Achievements Chunk
 *
 * Parser is only called if the chunk exists, so assumptions about the pointer are safe.
 */
BOOL gmod_ParseAchievements(GMF_ChunkHeader const* chunkHeaderPtr, GMF_Data* GMFDataPtr)
{
//     dprintf(
//         "\tgmod_ParseAchievements() %.*s\n",
//         4, chunkHeaderPtr->ch_Ident.id_Text
//     );
    GMF_ChunkHeader const* rewardChunkPtr = GMF_LocateChunk(GMFDataPtr, IDENT_RWRD);
    GMod_Achievement*      achievementPtr = (GMod_Achievement*)GMF_ChunkData(chunkHeaderPtr);

    int numEntries = (chunkHeaderPtr->ch_Length - sizeof(GMF_ChunkHeader)) / sizeof(GMod_Achievement);

    for (int i = 0; i < numEntries; ++i) {
        achievementPtr->achv_DescriptionPtr = GMF_ResolveString(achievementPtr->achv_DescriptionPtr, GMFDataPtr);
        if (achievementPtr->achv_RewardPtr != NULL) {
//             dprintf(
//                 "\t\tResolving ACHV %d [Rule %d %s] [Name %s]\n\t\t\tReward [%p + %zu] ",
//                 i,
//                 (int)achievementPtr->achv_RuleType,
//                 aRuleNames[achievementPtr->achv_RuleType],
//                 achievementPtr->achv_DescriptionPtr,
//                 rewardChunkPtr,
//                 (size_t)achievementPtr->achv_RewardPtr
//             );
            GMod_Reward* rewardPtr      = gmod_ResolveReward(achievementPtr->achv_RewardPtr, rewardChunkPtr);
            rewardPtr->rwrd_DescriptionPtr = GMF_ResolveString(rewardPtr->rwrd_DescriptionPtr, GMFDataPtr);
            achievementPtr->achv_RewardPtr = rewardPtr;
            //dputs(rewardPtr->rwrd_DescriptionPtr);
        } /*else {
            dprintf(
                "\t\tResolving ACHV %d [Rule %d %s] [Name %s]\n",
                i,
                (int)achievementPtr->achv_RuleType,
                aRuleNames[achievementPtr->achv_RuleType],
                achievementPtr->achv_DescriptionPtr
            );
        }*/

        // Set the event signal mask from the rule type.
        achievementPtr->achv_EventMask = gmod_AchievementRuleSignalMask[achievementPtr->achv_RuleType];
/*
        // Verbose
        switch (achievementPtr->achv_RuleType) {
            case AR_KILL_COUNT:
                dprintf(
                    "\t\t\t{ uCount: %lu, uAlienType: %d }\n",
                    achievementPtr->achv_Param.oKillCount.uCount,
                    (int)achievementPtr->achv_Param.oKillCount.uAlienType
                );
                break;

            case AR_GROUP_KILL_COUNT:
                dprintf(
                    "\t\t\t{ uCount: %lu, uAlienMask: 0x%08X }\n",
                    achievementPtr->achv_Param.oGroupKillCount.uCount,
                    achievementPtr->achv_Param.oGroupKillCount.uAlienMask
                );
                break;

            case AR_ZONE_FOUND:
                dprintf(
                    "\t\t\t{ uLevel: %d, uZoneID: %d }\n",
                    (int)achievementPtr->achv_Param.oZoneFound.uLevel,
                    (int)achievementPtr->achv_Param.oZoneFound.uZoneID
                );
                break;

            case AR_TIME_IMPROVED:
                dprintf(
                    "\t\t\t{ uCount: %d, bOverall: %d, uLevelMask: 0x%04X }\n",
                    achievementPtr->achv_Param.oMaskedLevelCount.uCount,
                    (int)achievementPtr->achv_Param.oMaskedLevelCount.bOverall,
                    achievementPtr->achv_Param.oMaskedLevelCount.uLevelMask
                );
                break;

            case AR_PLAYER_DIED:
                dprintf(
                    "\t\t\t{ uCount: %d, bOverall: %d, uLevelMask: 0x%04X }\n",
                    achievementPtr->achv_Param.oMaskedLevelCount.uCount,
                    (int)achievementPtr->achv_Param.oMaskedLevelCount.bOverall,
                    achievementPtr->achv_Param.oMaskedLevelCount.uLevelMask
                );
                break;

            case AR_COLLECTED:
                dprintf(
                    "\t\t\t{ uCount: %lu, uConsumable: %d }\n",
                    achievementPtr->achv_Param.oCollected.uCount,
                    achievementPtr->achv_Param.oCollected.uConsumable
                );
                break;

            default:
                break;
        }
*/
        ++achievementPtr;
    }

    return TRUE;
}

static BYTE applyAdjustmentSASParameter(BYTE source, UWORD param) {
    switch (param & AADJ_MODE_MASK) {
        // Apply 6.8 scaling.
        case AADJ_MODE_MUL:
            return (((WORD)param * (WORD)source) >> 8) & 0xFF;

        case AADJ_MODE_ADD:
            return (source + param) & 0xFF;

        case AADJ_MODE_SET:
            return param & 0xFF;

        default:
            return source;
    }
}

static LONG applyAdjustmentSASParameterToLong(LONG source, UWORD param) {
    switch (param & AADJ_MODE_MASK) {
        // Apply 6.8 scaling.
        case AADJ_MODE_MUL:
            return ((LONG)param * source) >> 8;

        case AADJ_MODE_ADD: {
            return source + (LONG)((BYTE)(param & 0xFF));
        }

        case AADJ_MODE_SET:
            return (LONG)((BYTE)(param & 0xFF));

        default:
            return source;
    }
    return source;
}

BOOL gmod_ParseAlienAnimAdjustments(GMF_ChunkHeader const* chunkHeaderPtr, GMF_Data* GMFDataPtr) {

    GMod_AlienAnimAdjustment const* adjustmentPtr = (GMod_AlienAnimAdjustment*)GMF_ChunkData(chunkHeaderPtr);
    AlienAnimFrame* alienAnimPtr = GLF_GetAlienAnimFrameSet();
    AlienShot*      alienShotPtr = GLF_GetAlienShotDefs();
    int numEntries = (chunkHeaderPtr->ch_Length - sizeof(GMF_ChunkHeader)) / sizeof(GMod_AlienAnimAdjustment);

    // Step through the adjustments and update the animation frames accordingly
    for (int i = 0; i < numEntries; ++i, ++adjustmentPtr) {

        // Get the frame set for the current alien
        AlienAnimFrame* animPtr = &alienAnimPtr[adjustmentPtr->aadj_AlienID * ALIEN_ANIM_STRIDE];
/*
        if (adjustmentPtr->aadj_BulletXOffset & AADJ_PARAM_MASK_14) {
            alienShotPtr[adjustmentPtr->aadj_AlienID].as_XOffset = applyAdjustmentSASParameterToLong(
                alienShotPtr[adjustmentPtr->aadj_AlienID].as_XOffset,
                adjustmentPtr->aadj_BulletXOffset
            );
        }
        if (adjustmentPtr->aadj_BulletYOffset & AADJ_PARAM_MASK_14) {
            dprintf("Adjust AlienShot.as_YOffset for Alien %d\n", (int)adjustmentPtr->aadj_AlienID);
            alienShotPtr[adjustmentPtr->aadj_AlienID].as_YOffset = applyAdjustmentSASParameterToLong(
                alienShotPtr[adjustmentPtr->aadj_AlienID].as_YOffset,
                adjustmentPtr->aadj_BulletYOffset
            );
        }
*/
        for (int j = 0; j < ALIEN_ANIM_STRIDE; ++j, ++animPtr) {

            animPtr->aaf_ScaledWidth = applyAdjustmentSASParameter(
                animPtr->aaf_ScaledWidth,
                adjustmentPtr->aadj_Width
            );

            animPtr->aaf_ScaledHeight = applyAdjustmentSASParameter(
                animPtr->aaf_ScaledHeight,
                adjustmentPtr->aadj_Height
            );

            animPtr->aaf_VerticalOffset = applyAdjustmentSASParameter(
                animPtr->aaf_VerticalOffset,
                adjustmentPtr->aadj_VerticalOffset
            );

            animPtr->aaf_AuxObjectXOffset = applyAdjustmentSASParameter(
                animPtr->aaf_AuxObjectXOffset,
                adjustmentPtr->aadj_AuxXOffset
            );

            animPtr->aaf_AuxObjectYOffset = applyAdjustmentSASParameter(
                animPtr->aaf_AuxObjectYOffset,
                adjustmentPtr->aadj_AuxYOffset
            );

        }
    }
    return TRUE;
}

BOOL gmod_ParseObjectAnimAdjustments(GMF_ChunkHeader const* chunkHeaderPtr, GMF_Data* GMFDataPtr) {
    dprintf(
        "gmod_ParseObjectAnimAdjustments(%p, %p)\n",
        chunkHeaderPtr,
        GMFDataPtr
    );

    ObjectAnimFrame* defAnimPtr = GLF_GetObjectDefaultAnimFrameSet();
    ObjectAnimFrame* actAnimPtr = GLF_GetObjectActiveAnimFrameSet();

    GMod_ObjectAnimAdjustment const* adjustmentPtr = (GMod_ObjectAnimAdjustment*)GMF_ChunkData(chunkHeaderPtr);
    int numEntries = (chunkHeaderPtr->ch_Length - sizeof(GMF_ChunkHeader)) / sizeof(GMod_ObjectAnimAdjustment);

    for (int i = 0; i < numEntries; ++i, ++adjustmentPtr) {

        // Top bit of the frame mask defines whether or not we are in the active or default frame set
        ObjectAnimFrame* animFramePtr = &(
            adjustmentPtr->oadj_FrameMask & OADJ_CYCLE ?
            actAnimPtr : defAnimPtr
        )[adjustmentPtr->oadj_ObjectID * OBJECT_ANIM_STRIDE];

//         dprintf(
//             "Object ID: %d\n"
//             "FrameMask: 0x%08X\n",
//             (int)adjustmentPtr->oadj_ObjectID,
//             adjustmentPtr->oadj_FrameMask
//         );

        for (int frameBit = 1; frameBit < OADJ_FRAME_MASK; frameBit <<= 1, ++animFramePtr) {
            if (adjustmentPtr->oadj_FrameMask & frameBit) {
                //dprintf("Frame %p [%d]\n", animFramePtr, (int)animFramePtr->oaf_FrameNumber);

                animFramePtr->oaf_ScaledWidth = applyAdjustmentSASParameter(
                    animFramePtr->oaf_ScaledWidth,
                    adjustmentPtr->oadj_Width
                );

                animFramePtr->oaf_ScaledHeight = applyAdjustmentSASParameter(
                    animFramePtr->oaf_ScaledHeight,
                    adjustmentPtr->oadj_Height
                );

                animFramePtr->oaf_VerticalOffset = applyAdjustmentSASParameter(
                    animFramePtr->oaf_VerticalOffset,
                    adjustmentPtr->oadj_VerticalOffset
                );
            }
        }

    }
    return TRUE;
}

/**********************************************************************************************************************/
/**
 * Zero terminated list of custom parser functions for specific idents
 */
static GMF_ParserEntry gmod_Parsers[] = {
    { IDENT_SPAB, gmod_ParseSpecialAmmoBonuses },
    { IDENT_ACHV, gmod_ParseAchievements },
    //{ IDENT_AADJ, gmod_ParseAlienAnimAdjustments },
    //{ IDENT_OADJ, gmod_ParseObjectAnimAdjustments },
    { 0, NULL },
};

/**
 * Main Game Modification File, GMOD
 */
static GMF_Header const gmod_Header = {
    .h_Ident.id_Value     = IDENT_TKGD,
    .h_SubFormat.id_Value = IDENT_GMOD,
    .h_Version            = {TKG_VERSION, TKG_REVISION}
};


/**
 * Player Progression File, GPRG.
 * Also referenced from the save code.
 */
GMF_Header const gprg_Header = {
    .h_Ident.id_Value     = IDENT_TKGD,
    .h_SubFormat.id_Value = IDENT_GPRG,
    .h_Version            = {TKG_VERSION, TKG_REVISION}
};


/**********************************************************************************************************************/

static inline UWORD clamp(UWORD val, UWORD max)
{
    return val < max ? val : max;
}

/**
 * Helper function, sets the active inventory limits according to some source. Caller bears responsibility
 * for ensuring source is valid.
 */
static void gmod_SetInventoryLimitsFrom(GMod_InventoryLimits const* restrict sourceLimitsPtr)
{
    GMod_Progress.pprg_InventoryLimits.ic_Health = clamp(
        sourceLimitsPtr->ic_Health,
        INVENTORY_UNCAPPED_LIMIT
    );
    GMod_Progress.pprg_InventoryLimits.ic_JetpackFuel = clamp(
        sourceLimitsPtr->ic_JetpackFuel,
        INVENTORY_UNCAPPED_LIMIT
    );
    for (WORD i = 0; i < NUM_BULLET_DEFS; ++i) {
        GMod_Progress.pprg_InventoryLimits.ic_AmmoCounts[i] = clamp(
            sourceLimitsPtr->ic_AmmoCounts[i],
            INVENTORY_UNCAPPED_LIMIT
        );
    }
}

/**
 * Helper function, sets the active weaoin adjustments limits according to some source. Caller bears responsibility
 * for ensuring source is valid.
 */
static void gmod_SetWeaponAdjustmentsFrom(GMod_WeaponAdjustment const* sourceLimitsPtr, ULONG iNum)
{
    while (iNum--) {
        UWORD slotID = sourceLimitsPtr->wadj_SlotID;
        // TODO - when we add these for real, this is where to sanity check the field rather than just
        // copying
        CopyMem(
            sourceLimitsPtr,
            &GMod_Progress.pprg_WeaponAdjustments[slotID],
            sizeof(GMod_WeaponAdjustment)
        );
        ++sourceLimitsPtr;
    }
}

/**********************************************************************************************************************/

/**
 * Set all mod defined defaults
 */
static void gmod_SetModDefaults(void)
{
    // Global defaults (if any)
    if (GMod_Defaults.gmod_DefaultGlobalsPtr) {
        for (ULONG i = 0; i < GMod_Defaults.gmod_NumDefaultGlobals; ++i) {
            Gmod_ProcessGlobalHKV(&GMod_Defaults.gmod_DefaultGlobalsPtr[i]);
        }
    }

    // If we have defined limits, apply those.
    if (GMod_Defaults.gmod_DefinedInventoryLimitsPtr) {
        gmod_SetInventoryLimitsFrom(GMod_Defaults.gmod_DefinedInventoryLimitsPtr);
        //dputs("Set modification default inventory limits");
    }

    // If we have weapon adjustments, apply those
    if (GMod_Defaults.gmod_DefinedWeaponAdjustmentsPtr && GMod_Defaults.gmod_NumDefinedWeaponAdjustments > 0) {
        gmod_SetWeaponAdjustmentsFrom(
            GMod_Defaults.gmod_DefinedWeaponAdjustmentsPtr,
            GMod_Defaults.gmod_NumDefinedWeaponAdjustments
        );
    }

    // Allocate the dynamic achievements data here.
    if (GMod_Defaults.gmod_DefinedAchievementsPtr && GMod_Defaults.gmod_NumDefinedAchievements > 0) {
        ULONG allocSize =
            (GMod_Defaults.gmod_NumDefinedAchievements * sizeof(ShortDate)) + // Unlock Date buffer
            ((GMod_Defaults.gmod_NumDefinedAchievements + 7) >> 3);           // Bitmap
        UWORD* pData = (UWORD*)AllocVec(allocSize, MEMF_ANY|MEMF_CLEAR);
        if (pData) {
            //dprintf("Allocated %lu bytes for achievement unlock tracking\n", allocSize);
            GMod_Progress.pprg_UnlockedPtr    = pData;
            GMod_Progress.pprg_UnlockedMapPtr = (UBYTE*)(&pData[GMod_Defaults.gmod_NumDefinedAchievements]);
        } else {
            dprintf("WARNING: Failed to allocate %lu bytes for achievement tracking!", allocSize);
            // As a precaution set these to null. They only point at resources that we manage via a different
            // pointer
            GMod_Defaults.gmod_DefinedAchievementsPtr = NULL;
            GMod_Defaults.gmod_NumDefinedAchievements = 0;
            GMod_Progress.pprg_UnlockedPtr    = NULL;
            GMod_Progress.pprg_UnlockedMapPtr = NULL;
        }
    }
}

/**********************************************************************************************************************/

/**
 * Load and apply any the defaults defined by the game modification.
 */
BOOL GMod_LoadModDefaults(void)
{
    dputs("GMod_LoadModDefaults()");
    GMod_Defaults.gmod_LoadedPtr = GMF_LoadFile(GMod_PropertiesFile, &gmod_Header, gmod_Parsers);
    if (NULL == GMod_Defaults.gmod_LoadedPtr) {
        dputs("No game modification properties loaded");
        return FALSE;
    }

    GMF_ChunkHeader const* chunkPtr;

    // Global defaults
    if ( (chunkPtr = GMF_LocateChunk(GMod_Defaults.gmod_LoadedPtr, IDENT_GBDF)) ) {
        GMod_Defaults.gmod_DefaultGlobalsPtr = (GMod_HashKeyValue const*)GMF_ChunkData(chunkPtr);
        GMod_Defaults.gmod_NumDefaultGlobals = GMF_ChunkRecordCount(chunkPtr, GMod_HashKeyValue);
    }

    // Inventory limits (size is fixed)
    if ( (chunkPtr = GMF_LocateChunk(GMod_Defaults.gmod_LoadedPtr, IDENT_INVL)) ) {
        // Fixed size
        GMod_Defaults.gmod_DefinedInventoryLimitsPtr = (GMod_InventoryLimits const*)GMF_ChunkData(chunkPtr);
    }

    // Special Ammo Bonuses
    if ( (chunkPtr = GMF_LocateChunk(GMod_Defaults.gmod_LoadedPtr, IDENT_SPAB)) ) {
        GMod_Defaults.gmod_DefinedSpecialAmmoBonusesPtr = (GMod_SpecialAmmoBonus const*)GMF_ChunkData(chunkPtr);
        GMod_Defaults.gmod_NumDefinedSpecialAmmoBonuses = GMF_ChunkRecordCount(chunkPtr, GMod_SpecialAmmoBonus);
    }

    // Weapon Adjustments
    if ( (chunkPtr = GMF_LocateChunk(GMod_Defaults.gmod_LoadedPtr, IDENT_WADJ)) ) {
        GMod_Defaults.gmod_DefinedWeaponAdjustmentsPtr = (GMod_WeaponAdjustment const*)GMF_ChunkData(chunkPtr);
        GMod_Defaults.gmod_NumDefinedWeaponAdjustments = GMF_ChunkRecordCount(chunkPtr, GMod_WeaponAdjustment);
    }

    // Achievements
    if ( (chunkPtr = GMF_LocateChunk(GMod_Defaults.gmod_LoadedPtr, IDENT_ACHV)) ) {
        GMod_Defaults.gmod_DefinedAchievementsPtr = (GMod_Achievement const*)GMF_ChunkData(chunkPtr);
        GMod_Defaults.gmod_NumDefinedAchievements = GMF_ChunkRecordCount(chunkPtr, GMod_Achievement);
    }


    dprintf(
        "GMod_LoadModDefaults()\n"
        "\tgmod_LoadedPtr:                    %p\n"
        "\tgmod_DefaultGlobalsPtr:            %p %lu\n"
        "\tgmod_DefinedInventoryLimitsPtr:    %p\n"
        "\tgmod_DefinedSpecialAmmoBonusesPtr: %p %lu\n"
        "\tgmod_DefinedWeaponAdjustmentsPtr:  %p %lu\n"
        "\tgmod_DefinedAchievementsPtr:       %p %lu\n",
        GMod_Defaults.gmod_LoadedPtr,
        GMod_Defaults.gmod_DefaultGlobalsPtr,
        GMod_Defaults.gmod_NumDefaultGlobals,
        GMod_Defaults.gmod_DefinedInventoryLimitsPtr,
        GMod_Defaults.gmod_DefinedSpecialAmmoBonusesPtr,
        GMod_Defaults.gmod_NumDefinedSpecialAmmoBonuses,
        GMod_Defaults.gmod_DefinedWeaponAdjustmentsPtr,
        GMod_Defaults.gmod_NumDefinedWeaponAdjustments,
        GMod_Defaults.gmod_DefinedAchievementsPtr,
        GMod_Defaults.gmod_NumDefinedAchievements
    );
    gmod_SetModDefaults();
    return TRUE;
}

/**********************************************************************************************************************/

void GMod_LoadPlayerProgress(void)
{
    dputs("GMod_LoadPlayerProgress()");
    GMF_Data const* loadedPtr = GMF_LoadFile(GMod_ProgressFile, &gprg_Header, NULL);
    if (loadedPtr) {
        GMF_ChunkHeader const* chunkPtr;

        // Current Inventory Limits
        if ( (chunkPtr = GMF_LocateChunk(loadedPtr, IDENT_INVL)) ) {
            // Fixed size
            gmod_SetInventoryLimitsFrom(
                (GMod_InventoryLimits const *)GMF_ChunkData(chunkPtr)
            );
        }

        // Current Weapon Adjustments
        if ( (chunkPtr = GMF_LocateChunk(loadedPtr, IDENT_WADJ)) ) {
            ULONG numAdjustments = GMF_ChunkRecordCount(chunkPtr, GMod_WeaponAdjustment);
            if (numAdjustments > 0) {
                gmod_SetWeaponAdjustmentsFrom(
                    (GMod_WeaponAdjustment const *)GMF_ChunkData(chunkPtr),
                    numAdjustments
                );
            }
        }

        // Counters
        if ( (chunkPtr = GMF_LocateChunk(loadedPtr, IDENT_CTRS)) ) {
            CopyMem(
                GMF_ChunkData(chunkPtr),
                &GMod_Progress.pprg_Counters,
                sizeof(GMod_ProgressCounters)
            );
        }

        // Current unlocked achievements
        if (
            GMod_Defaults.gmod_DefinedAchievementsPtr &&
            GMod_Progress.pprg_UnlockedPtr &&
            (chunkPtr = GMF_LocateChunk(loadedPtr, IDENT_UNLK))
        ) {
            ULONG numUnlocked = GMF_ChunkRecordCount(chunkPtr, GMod_Unlocked);
            GMod_Unlocked const* restrict pUnlocked = (GMod_Unlocked const *)GMF_ChunkData(chunkPtr);
            while (numUnlocked--) {
                // Sanity check here.
                if (pUnlocked->gpc_ID < GMod_Defaults.gmod_NumDefinedAchievements) {
                    //dprintf("Unlocked %d [0x%04X]\n", (int)pUnlocked->gpc_ID, (unsigned)pUnlocked->gpc_Awarded);

                    GMod_Progress.pprg_UnlockedPtr[pUnlocked->gpc_ID] = pUnlocked->gpc_Awarded;
                    UWORD byte = pUnlocked->gpc_ID >> 3;
                    UBYTE bit  = (1 << (pUnlocked->gpc_ID  & 7));
                    GMod_Progress.pprg_UnlockedMapPtr[byte] |= bit;
                } else {
                    dprintf("Unrecognised achievement ID %d\n", (int)pUnlocked->gpc_ID);
                }
                ++pUnlocked;
            }
        }

        // We're done here. Free the temporary.
        FreeVec((void*)loadedPtr);
    } else {
        dputs("Failed to process player progress");
    }
}

