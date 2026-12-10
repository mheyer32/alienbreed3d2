#ifndef ALIEN_DEFS_H
#define ALIEN_DEFS_H

#include "defs.h"


typedef struct {
    LONG as_YOffset;
    LONG as_XOffset;
} ASM_ALIGN(sizeof(LONG)) AlienShot;

extern AlienShot* GLF_GetAlienShotDefs(void);


#endif // ALIEN_DEFS_H
