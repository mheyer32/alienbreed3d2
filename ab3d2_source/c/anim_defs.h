#ifndef ANIM_DEFS_H
#define ANIM_DEFS_H

#include "defs.h"

#define NUM_ALIEN_ANIM_FRAMES_CYCLE 20

enum {
    ALIEN_ANIM_CYCLE_FRONT = 0,
    ALIEN_ANIM_CYCLE_FRONT_RIGHT,
    ALIEN_ANIM_CYCLE_RIGHT,
    ALIEN_ANIM_CYCLE_BACK_RIGHT,
    ALIEN_ANIM_CYCLE_BACK,
    ALIEN_ANIM_CYCLE_BACK_LEFT,
    ALIEN_ANIM_CYCLE_LEFT,
    ALIEN_ANIM_CYCLE_FRONT_LEFT,
    ALIEN_ANIM_CYCLE_ATTACK,
    ALIEN_ANIM_CYCLE_DAMAGE,
    ALIEN_ANIM_CYCLE_DYING,
    NUM_ALIEN_ANIM_CYCLES
};

/**
 * AlienAnimFrame
 *
 * This structure defines the per-frame properties
 */
typedef struct {
    UBYTE aaf_GraphicFile;
    UBYTE aaf_FrameNumber;
    UBYTE aaf_ScaledWidth;
    UBYTE aaf_ScaledHeight;
    BYTE  aaf_VerticalOffset;
    UBYTE aaf_SoundEffect;
    UBYTE aaf_Action;
    UBYTE aaf_AnimationInstruction;
    UBYTE aaf_AuxObjectFrame;
    BYTE  aaf_AuxObjectXOffset;
    BYTE  aaf_AuxObjectYOffset;
} ASM_ALIGN(sizeof(BYTE)) AlienAnimFrame; // 11 bytes... I feel ill.

#define ALIEN_ANIM_STRIDE (NUM_ALIEN_ANIM_CYCLES * NUM_ALIEN_ANIM_FRAMES_CYCLE)
#define ALIEN_ANIM_SIZE (ALIEN_ANIM_STRIDE * sizeof(AlienAnimFrame))

extern AlienAnimFrame* GLF_GetAlienAnimFrameSet(void);

/**
 * ObjectAnimFrame
 *
 * This structure defines the per-frame properties
 */
typedef struct {
    UBYTE oaf_GraphicFile;
    UBYTE oaf_FrameNumber;
    UBYTE oaf_ScaledWidth;
    UBYTE oaf_ScaledHeight;
    BYTE  oaf_VerticalOffset;
    UBYTE oaf_NextFrameNumber;
} ASM_ALIGN(sizeof(BYTE)) ObjectAnimFrame;

// TBC
#define OBJECT_ANIM_STRIDE 20
#define OBJECT_ANIM_SIZE (OBJECT_ANIM_STRIDE * sizeof(ObjectAnimFrame));

extern ObjectAnimFrame* GLF_GetObjectDefaultAnimFrameSet(void);
extern ObjectAnimFrame* GLF_GetObjectActiveAnimFrameSet(void);

#endif // ANIM_DEFS_H
