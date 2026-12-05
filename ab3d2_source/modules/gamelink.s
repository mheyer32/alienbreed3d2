				align 4
	DCLC GLF_DatabasePtr_l
				dc.l  0

; Return the address of the alien definitions
	DCLC GLF_GetAlienDefinitions
				move.l	GLF_DatabasePtr_l,d0
				add.l	#GLFT_AlienDefs_l,d0
				rts

; Return the address of the alien definitions
	DCLC GLF_GetAlienShotDefs
				move.l	GLF_DatabasePtr_l,d0
				add.l	#GLFT_AlienShootDefs_l,d0
				rts


; Returns the address of the alien animation frames
	DCLC GLF_GetAlienAnimFrameSet
				move.l	GLF_DatabasePtr_l,d0
				add.l	#GLFT_AlienAnims_l,d0
				rts

; Returns the address of the default object animation frames
	DCLC GLF_GetObjectDefaultAnimFrameSet
				move.l	GLF_DatabasePtr_l,d0
				add.l	#GLFT_ObjectDefAnims_l,d0
				rts

; Returns the address of the active/destroyed object animation frames
	DCLC GLF_GetObjectActiveAnimFrameSet
				move.l	GLF_DatabasePtr_l,d0
				add.l	#GLFT_ObjectActAnims_l,d0
				rts
