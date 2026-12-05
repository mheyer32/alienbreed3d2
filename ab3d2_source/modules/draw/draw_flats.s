* floor polygon

;numsidestd:		dc.w	0
bottomline:		dc.w	0

checkforwater:
				tst.b	draw_UseWater_b
				beq.s	.notwater

				move.l	ZonePtr_l,a1
				move.w	(a1),d7
				cmp.w	Draw_CurrentZone_w,d7
				bne.s	.notwater

				move.b	#$f,fillscrnwater

.notwater:
				move.w	(a0)+,d6				; # sides-1
;				add.w	d6,d6
;				add.w	d6,a0					; a0 + (sides-1)*2
;				add.w	#4+6,a0					; a0 + (sides-1)*2 + 10
				lea		10(a0,d6.w*2),a0
;nofloor:
				rts

;CLRNOFLOOR:		dc.w	0

Draw_Flats:
; a5
* If D0 =1 then its a floor otherwise (=2) it's
* a roof.
				sf      df_FlatIsAbove_w   ; Reset
				move.w	(a0)+,d6           ; floorY of floor/ceiling?

				tst.b	draw_UseWater_b
				beq.s	.oknon
				tst.b	DOANYWATER
				beq		dontdrawreturn

.oknon:
				move.w	d6,d7
				ext.l	d7
				asl.l	#6,d7					; floorY << 6?

				cmp.l	Draw_TopOfRoom_l,d7
				blt		checkforwater			;

				cmp.l	Draw_BottomOfRoom_l,d7
				bgt.s	dontdrawreturn

				move.w	Draw_LeftClip_w,d7
				cmp.w	Draw_RightClip_w,d7
				bge.s	dontdrawreturn			; don't draw if there's no room betwen left and Draw_RightClip_w

				sub.w	flooryoff,d6			; (floorY - viewerY)

				bgt.s	below					; floor is below
				blt.s	aboveplayer				; floor is above

				tst.b	draw_UseWater_b
				beq.s	.notwater

				move.l	ZonePtr_l,a1
				move.w	(a1),d7
				cmp.w	Draw_CurrentZone_w,d7

				bne.s	.notwater

				st		fillscrnwater

.notwater:
dontdrawreturn:
				move.w	(a0)+,d6				; sides-1
				lea		10(a0,d6.w*2),a0		; skip sides
				rts

aboveplayer:
				tst.b	draw_UseWater_b
				beq.s	.notwater

				move.l	ZonePtr_l,a1
				move.w	(a1),d7
				cmp.w	Draw_CurrentZone_w,d7
				bne.s	.notwater

				move.b	#$f,fillscrnwater

				; Is above camera
.notwater:
                btst	#1,d0					; If its above the player and if its not a ceiling (a floor?), skip it
				beq.s	dontdrawreturn

				; its a ceiling
				move.w	Vid_ViewHorizonY_w,d7
				sub.w	draw_TopClip_w,d7
				ble.s	dontdrawreturn

				move.w	#1,d0
				st      df_FlatIsAbove_w

				neg.w	d6
				bra.s	notbelow

				; is below camera
below:
				move.w	draw_BottomClip_w,d7
				sub.w	Vid_ViewHorizonY_w,d7
				ble.s	dontdrawreturn			; don't draw if no room between screen center amd bottom clip


notbelow:
				btst	#0,d0					; if its below the player and is not a floor, skip it
				beq.s	dontdrawreturn

				move.w	d6,df_ViewToFloorDist_w		; (floorY - ViewerY) in worldspace
				;		|
				;-------+---------------------- Vid_ViewHorizonY_w
				;***    |
				;   *** |
				;      *** clipY
				;       |  ***
				;-------------***----------------FloorDist from Viewer
				;>   minZ		<
				;
				; clip Y =  FloorDist/minZ
				; minZ = FloorDist / clipY

				move	d6,d5
				ext.l	d5
				asl.l	#6,d5					; df_ViewToFloorDist_w << 6
				move.l	d5,ypos					; ypos = df_ViewToFloorDist_w * 64

				;ext.l	d7
				;divs.l	d7,d6					; d6 = (floorY - ViewerY) / (Y-clip to middleY)?
												; projects the Y-clip screen coordinate to Z in the world
												; it thus

				mulu.w	OneOverN_vw(pc,d7.w*2),d6
				lsr.l	#8,d6

; visible line

				beq		dontdrawreturn

				cmp.l	#32767,d6
				bgt		dontdrawreturn

				move.w	d6,minz
				move.w	d7,bottomline

; Go round each point finding out
; if it should be visible or not.

				move.l	a0,-(a7)

				move.w	(a0)+,d7				; number of sides
				move.l	#Rotated_vl,a1
				move.l	#OnScreen_vl,a2
; move.l #NewCornerBuff,a3
				moveq	#0,d4					; some points left to left clip
				moveq	#0,d5					; some points fully between left and right clip
				moveq	#0,d6					; some points right of right clip
				sf		df_ClippingRequired_b				; some clipping will be necessary?


.corner_process_loop:
				; figure out if any left/right clipping is necessary
				; this also helps rejecting whole floors, almost in a portal-engine fashion

				move.w	(a0)+,d0				; point index
				and.w	#$fff,d0
				move.w	6(a1,d0.w*8),d1			; fetch prerotated point Z fractional part?
				ble		.canttell

				move.w	(a2,d0.w*2),d3			; fetch projected X coordinate
				cmp.w	Draw_LeftClip_w,d3
				bgt.s	.nol					; right of left clip
				st		d4
				st		df_ClippingRequired_b
				bra.s	.nos
.nol:
				cmp.w	Draw_RightClip_w,d3
				blt.s	.nor					; left of right clip
				st		d6
				st		df_ClippingRequired_b
				bra.s	.nos
.nor:
				st		d5
.nos:
				bra		.cantell

.canttell:
				st		d5
				st		df_ClippingRequired_b

.cantell:
				dbra	d7,.corner_process_loop

				move.l	(a7)+,a0
				tst.b	d5						; if this is 0, none of the corner points were inside the clip region
				bne.s	somefloortodraw
				eor.b	d4,d6					; if some were left of left clip and the others right of right clip
											; some floor covers the clip region
											; only if they are all left or all right, nothing needs to be drawn
				bne		dontdrawreturn

somefloortodraw:
				DEV_CHECK_SET	SKIP_FLATS,dontdrawreturn
				DEV_INC.w	VisibleFlats
				tst.b	draw_UseGouraudFlats_b
				bne		goursides

				move.w	#300,top				; running top clip
				move.w	#-1,bottom				; running bottom clip
				move.w	#0,drawit
				move.l	#Rotated_vl,a1
				move.l	#OnScreen_vl,a2
				move.w	(a0)+,d7				; no of sides

; clip floor polygon against closest possible visible z (due to bottom/top clipping) "minz"
sideloop:
				move.w	minz,d6
				move.w	(a0)+,d1				; floor line point indices
				move.w	(a0),d3
				and.w	#$fff,d1				; mod 4096 , why?
				and.w	#$fff,d3				; mod 4096

				move.w	6(a1,d1*8),d4			; first z
				cmp.w	d6,d4
				bgt		firstinfront

				move.w	6(a1,d3*8),d5			; sec z
				cmp.w	d6,d5
				ble		bothbehind

** line must be on left and partially behind.
				sub.w	d5,d4					; dz
				move.l	(a1,d1*8),d0			; first x
				sub.l	(a1,d3*8),d0			; dx = first x - second x

				asr.l	#7,d0					; dx << 9

				sub.w	d5,d6					; distMinz = minz - z
												; (projecting onto nearplane)

				muls	d6,d0					; x' = dist * dx
				divs	d4,d0					; x' = distMinz * dx/dz
				ext.l	d0
				asl.l	#7,d0

				add.l	(a1,d3*8),d0			; x' = x + distMinz * dx/dz
				move.w	minz,d4					; z' = minZ
				move.w	(a2,d3*2),d2
				divs.w	d4,d0					; x' - x' / minz
				add.w	Vid_CentreX_w,d0

				move.l	ypos,d3
				divs	d5,d3					; y2' = y2 / z2

				move.w	bottomline,d1
				bra		lineclipped

firstinfront:
				move.w	6(a1,d3*8),d5			; sec z
				cmp.w	d6,d5
				bgt		bothinfront

** line must be on right and partially behind.
				sub.w	d4,d5					; dz
				move.l	(a1,d3*8),d2
				sub.l	(a1,d1*8),d2			; dx
				sub.w	d4,d6					; minz - z

				asr.l	#7,d2
				muls	d6,d2					; new x coord
				divs	d5,d2					; x ' = (dx >> 7) * (minz - z) / dz
				ext.l	d2

				asl.l	#7,d2					; x' >> 7
				add.l	(a1,d1*8),d2			; x ' = x1 + x'

				move.w	minz,d5
				move.w	(a2,d1*2),d0
				divs	d5,d2
				add.w	Vid_CentreX_w,d2
				move.l	ypos,d1
				divs	d4,d1
				move.w	bottomline,d3
				bra		lineclipped

bothinfront:

* Also, usefully enough, both are on-screen
* so no bottom clipping is needed.

				move.w	(a2,d1*2),d0			; first x
				move.w	(a2,d3*2),d2			; second x
				move.l	ypos,d1
				move.l	d1,d3
				divs	d4,d1					; ypos / first z
				divs	d5,d3					; ypos / second z

				; line is  now in (d0/d1 )(d2/d3)  x/y
				; now "draw" the projected line into the line buffer which stores X
				; values
lineclipped:
				move.l	#RightSideTable_vw,a3
				cmp.w	d1,d3
				beq		lineflat				; if line is flat, skip

				st		drawit
				bgt		lineonright
				move.l	#LeftSideTable_vw,a3

				; switch points to make line sloped downwards
				exg		d1,d3
				exg		d0,d2

				lea		(a3,d1*2),a3			; start of left side buffer

				cmp.w	top(pc),d1
				bge.s	.no_new_top
				move.w	d1,top
.no_new_top:
				cmp.w	bottom(pc),d3
				ble.s	.no_new_bottom
				move.w	d3,bottom
.no_new_bottom:

				sub.w	d1,d3					; dy
				sub.w	d0,d2					; dx

				blt		.linegoingleft

				ext.l	d2
				divs	d3,d2
				move.w	d2,d6					; dx/dy
				swap	d2						; dx mod dy

				move.w	d3,d4					; dy
				move.w	d3,d5
				subq	#1,d5					; dy - 1   loop counter
				move.w	d6,d1
				addq	#1,d1					; dx/dy + 1

				; Is this "drawing" left line into a buffer, using bresenham, storing the X values into a3
.pixlopright:
				move.w	d0,(a3)+				; store x in left side entry buffer
				sub.w	d2,d4					; dy - (dx mod dy)
				bge.s	.nobigstep
				add.w	d1,d0
				add.w	d3,d4
				dbra	d5,.pixlopright
				bra		lineflat

.nobigstep:
				add.w	d6,d0
				dbra	d5,.pixlopright
				bra		lineflat

			; line is  now in (d0/d1 )(d2/d3)  x/y
			; now "draw" the projected line into the line buffer which stores X
			; values
.linegoingleft:

				neg.w	d2						; dx = -dx

				ext.l	d2
				divs	d3,d2					; dx/dy
				move.w	d2,d6
				swap	d2						; dx mod dy

				move.w	d3,d4
				move.w	d3,d5
				subq	#1,d5

				move.w	d6,d1
				addq	#1,d1

.pixlopleft:
				sub.w	d2,d4
				bge.s	.nobigstepl
				sub.w	d1,d0
				add.w	d3,d4
				move.w	d0,(a3)+				;  store left side entry
				dbra	d5,.pixlopleft
				bra		lineflat

.nobigstepl:
				sub.w	d6,d0
				move.w	d0,(a3)+				; store left side entry
				dbra	d5,.pixlopleft
				bra		lineflat

; Is this "drawing" right line into a buffer, storing the X values into a3
lineonright:
				lea		(a3,d1*2),a3			;right line entry start

				cmp.w	top(pc),d1
				bge.s	.no_new_top
				move.w	d1,top
.no_new_top:
				cmp.w	bottom(pc),d3
				ble.s	.no_new_bottom
				move.w	d3,bottom

.no_new_bottom:
				sub.w	d1,d3					; dy
				sub.w	d0,d2					; dx
				blt		.linegoingleft
; addq #1,d0
				ext.l	d2
				divs	d3,d2
				move.w	d2,d6
				swap	d2

				move.w	d3,d4
				move.w	d3,d5
				subq	#1,d5
				move.w	d6,d1
				addq	#1,d1

.pixlopright:
				sub.w	d2,d4
				bge.s	.nobigstep
				add.w	d1,d0
				add.w	d3,d4
				move.w	d0,(a3)+				; store right entry
				dbra	d5,.pixlopright
				bra		lineflat

.nobigstep:
				add.w	d6,d0
				move.w	d0,(a3)+				; store right entry
				dbra	d5,.pixlopright
				bra		lineflat

.linegoingleft:
; addq #1,d0
				neg.w	d2

				ext.l	d2
				divs	d3,d2
				move.w	d2,d6
				swap	d2

				move.w	d3,d4
				move.w	d3,d5
				subq	#1,d5
				move.w	d6,d1
				addq	#1,d1

.pixlopleft:
				move.w	d0,(a3)+
				sub.w	d2,d4
				bge.s	.nobigstepl
				sub.w	d1,d0
				add.w	d3,d4
				dbra	d5,.pixlopleft
				bra		lineflat

.nobigstepl:
				sub.w	d6,d0
				dbra	d5,.pixlopleft

lineflat:

bothbehind:
				dbra	d7,sideloop
				bra		pastsides

				align 4
fbr:			dc.w	0
sbr:			dc.w	0
FloorPtBrightsPtr_l:	dc.l	0

goursides:
				move.w	#300,top
				move.w	#-1,bottom
				move.w	#0,drawit
				move.l	#Rotated_vl,a1
				move.l	#OnScreen_vl,a2
				move.w	(a0)+,d7				; no of sides

sideloopGOUR:
				move.w	minz,d6
				move.w	(a0)+,d1
				move.w	(a0),d3

				move.w	d1,d4
				move.w	d3,d5
				and.w	#$0fff,d1
				and.w	#$0fff,d3

				rol.w	#4,d4
				rol.w	#4,d5
				and.w	#$f,d4
				and.w	#$f,d5

				move.l	FloorPtBrightsPtr_l,a4
				move.w	(a4,d4.w*8),d4
				bge.s	.okpos1
				neg.w	d4

.okpos1:
				sub.w	#300,d4
				move.w	d4,fbr
				move.w	(a4,d5.w*8),d4
				bge.s	.okpos2
				neg.w	d4

.okpos2:
				sub.w	#300,d4
				move.w	d4,sbr

				move.w	6(a1,d1*8),d4			;first z
				cmp.w	d6,d4
				bgt		firstinfrontGOUR

				move.w	6(a1,d3*8),d5			; sec z
				cmp.w	d6,d5
				ble		bothbehindGOUR
** line must be on left and partially behind.
				sub.w	d5,d4

				move.w	fbr,d0
				sub.w	sbr,d0
				sub.w	d5,d6
				muls	d6,d0

				divs	d4,d0
				add.w	sbr,d0
				move.w	d0,fbr

				move.l	(a1,d1*8),d0
				sub.l	(a1,d3*8),d0
				asr.l	#7,d0
				muls	d6,d0					; new x coord
				divs	d4,d0

				ext.l	d0
				asl.l	#7,d0

				add.l	(a1,d3*8),d0
				move.w	minz,d4
				move.w	(a2,d3*2),d2
				divs	d4,d0
				add.w	Vid_CentreX_w,d0
				move.l	ypos,d3
				divs	d5,d3

				move.w	bottomline,d1
				bra		lineclippedGOUR

firstinfrontGOUR:
				move.w	6(a1,d3*8),d5			; sec z
				cmp.w	d6,d5
				bgt		bothinfrontGOUR
** line must be on right and partially behind.
				sub.w	d4,d5					; dz

				move.w	sbr,d2
				sub.w	fbr,d2
				sub.w	d4,d6
				muls	d6,d2
				divs	d5,d2
				add.w	fbr,d2
				move.w	d2,sbr

				move.l	(a1,d3*8),d2
				sub.l	(a1,d1*8),d2			; dx
				asr.l	#7,d2
				muls	d6,d2					; new x coord
				divs	d5,d2

				ext.l	d2
				asl.l	#7,d2
				add.l	(a1,d1*8),d2
				move.w	minz,d5					; minz = nearclip distance?
				move.w	(a2,d1*2),d0
				divs	d5,d2
				add.w	Vid_CentreX_w,d2
				move.l	ypos,d1
				divs	d4,d1
				move.w	bottomline,d3
				bra		lineclippedGOUR

bothinfrontGOUR:

* Also, usefully enough, both are on-screen
* so no bottom clipping is needed.

				move.w	(a2,d1*2),d0			; first x
				move.w	(a2,d3*2),d2			; second x
				move.l	ypos,d1
				move.l	d1,d3
				divs	d4,d1					; first y
				divs	d5,d3					; second y


lineclippedGOUR:
				move.l	#RightSideTable_vw,a3
				cmp.w	d1,d3
				bne		linenotflatGOUR

				bra		lineflatGOUR

linenotflatGOUR:
				st		drawit
				bgt		lineonrightGOUR
				move.l	#LeftSideTable_vw,a3
				exg		d1,d3
				exg		d0,d2

				lea		(a3,d1*2),a3			; left side entry
				lea		LeftBrightTable_vw-LeftSideTable_vw(a3),a4 ; left side brightness entry

				cmp.w	top(pc),d1
				bge.s	.no_new_top

				move.w	d1,top

.no_new_top:
				cmp.w	bottom(pc),d3
				ble.s	.no_new_bottom

				move.w	d3,bottom

.no_new_bottom:
				sub.w	d1,d3					; dy
				sub.w	d0,d2					; dx

				blt		.linegoingleft

				ext.l	d2
				divs	d3,d2
				move.w	d2,d6					; dx/dy
				swap	d2						; dx mod dy?
				move.w	d2,a5
				move.w	d3,d4					; dy
				move.w	d3,d5					; dy
				subq	#1,d5					; dy-1
				move.w	d6,d1
				addq	#1,d1
				move.w	d1,a6
				moveq	#0,d1
				move.w	sbr,d1
				move.w	fbr,d2
				sub.w	d1,d2
				ext.l	d2
				asl.w	#8,d2					; is this some gouraud math?
				asl.w	#2,d2
				divs	d3,d2
				ext.l	d2
				asl.l	#6,d2
				swap	d1

.pixlopright:
				move.w	d0,(a3)+				; store left side entry
				swap	d1
				move.w	d1,(a4)+				; store left side entry brightness
				swap	d1
				add.l	d2,d1
				sub.w	a5,d4
				bge.s	.nobigstep
				add.w	a6,d0
				add.w	d3,d4
				dbra	d5,.pixlopright
				bra		lineflatGOUR

.nobigstep:
				add.w	d6,d0
				dbra	d5,.pixlopright
				bra		lineflatGOUR

.linegoingleft:
				neg.w	d2
				ext.l	d2
				divs	d3,d2
				move.w	d2,d6
				swap	d2
				move.w	d3,d4
				move.w	d3,d5
				subq	#1,d5
				move.w	d6,d1
				addq	#1,d1
				move.w	d1,a6
				move.w	d2,a5
				moveq	#0,d1
				move.w	sbr,d1
				move.w	fbr,d2
				sub.w	d1,d2
				ext.l	d2
				asl.w	#8,d2
				asl.w	#2,d2
				divs	d3,d2
				ext.l	d2
				asl.l	#6,d2
				swap	d1

.pixlopleft:
				swap	d1
				move.w	d1,(a4)+				; store right side entry brightness
				swap	d1
				add.l	d2,d1
				sub.w	a5,d4
				bge.s	.nobigstepl
				sub.w	a6,d0
				add.w	d3,d4
				move.w	d0,(a3)+				; store left side entry
				dbra	d5,.pixlopleft
				bra		lineflatGOUR

.nobigstepl:
				sub.w	d6,d0
				move.w	d0,(a3)+				; store left side entry
				dbra	d5,.pixlopleft
				bra		lineflatGOUR

lineonrightGOUR:
				lea		(a3,d1*2),a3			; left side entry
				lea		RightBrightTable_vw-RightSideTable_vw(a3),a4 ; right brightness entry
				cmp.w	top(pc),d1
				bge.s	.no_new_top

				move.w	d1,top

.no_new_top:
				cmp.w	bottom(pc),d3
				ble.s	.no_new_bottom

				move.w	d3,bottom

.no_new_bottom:
				sub.w	d1,d3					; dy
				sub.w	d0,d2					; dx
				blt		.linegoingleft
; addq #1,d0
				ext.l	d2
				divs	d3,d2
				move.w	d2,d6
				swap	d2
				move.w	d3,d4
				move.w	d3,d5
				subq	#1,d5
				move.w	d6,d1
				addq	#1,d1
				move.w	d1,a6
				move.w	d2,a5
				moveq	#0,d1
				move.w	fbr,d1
				move.w	sbr,d2
				sub.w	d1,d2
				ext.l	d2
				asl.w	#8,d2
				asl.w	#2,d2
				divs	d3,d2
				ext.l	d2
				asl.l	#6,d2
				swap	d1

.pixlopright:
				swap	d1
				move.w	d1,(a4)+				; store right side brightness entry
				swap	d1
				add.l	d2,d1
				sub.w	a5,d4
				bge.s	.nobigstep
				add.w	a6,d0
				add.w	d3,d4
				move.w	d0,(a3)+				; store right side entry
				dbra	d5,.pixlopright
				bra		lineflatGOUR

.nobigstep:
				add.w	d6,d0
				move.w	d0,(a3)+				;  store right side entry
				dbra	d5,.pixlopright
				bra		lineflatGOUR

.linegoingleft:
; addq #1,d0
				neg.w	d2
				ext.l	d2
				divs	d3,d2
				move.w	d2,d6
				swap	d2
				move.w	d3,d4
				move.w	d3,d5
				subq	#1,d5
				move.w	d6,d1
				addq	#1,d1
				move.w	d1,a6
				move.w	d2,a5
				moveq	#0,d1
				move.w	fbr,d1
				move.w	sbr,d2
				sub.w	d1,d2
				ext.l	d2
				asl.w	#8,d2
				asl.w	#2,d2
				divs	d3,d2
				ext.l	d2
				asl.l	#6,d2
				swap	d1

.pixlopleft:
				swap	d1
				move.w	d1,(a4)+				; store left entry brightness
				swap	d1
				add.l	d2,d1
				move.w	d0,(a3)+				; store left entry x
				sub.w	a5,d4
				bge.s	.nobigstepl

				sub.w	a6,d0
				add.w	d3,d4
				dbra	d5,.pixlopleft
				bra		lineflatGOUR

.nobigstepl:
				sub.w	d6,d0
				dbra	d5,.pixlopleft

lineflatGOUR:
bothbehindGOUR:
				dbra	d7,sideloopGOUR


; I think wwhat happens is that the above code records lots of left/right pixel
; pairs in lefttab, leftbrightab, righttab and RightBrightTable_vw by edge-walking the floor polygon.
; Each entry's offset in the tables are hard0-wired to a specific Y position in the rendered
; image. I.e. lighttab[5] is the leftmost X coordinate of the floor on line 5 of the screen.

; Here we setup the actual line drawing
pastsides:

				addq	#2,a0
				move.w	#SCREEN_WIDTH,draw_ScanlineStep_w	; moving from one horizontal line to the next
												; floors walk downwards

; move.l FASTBUFFER2,a6
; add.l BIGMIDDLEY,a6
; move.l a6,REFPTR

				move.l	Vid_FastBufferPtr_l,a6
				add.l	BIGMIDDLEY,a6			; pointer to middle line of screen
				move.w	(a0)+,d6				; floor scale?
				add.w	SMALLIT,d6
				move.w	d6,scaleval
				move.w	(a0)+,d6
				move.w	d6,whichtile
				move.w	(a0)+,d6
				add.w	Zone_Bright_w,d6
				move.w	d6,lighttype
				tst.b   df_FlatIsAbove_w
				beq		groundfloor

; on ceiling:
				move.w	#-SCREEN_WIDTH,draw_ScanlineStep_w	; ceilings are walked bottom to top
				suba.w	#SCREEN_WIDTH,a6

groundfloor:
				move.w	Plr_XOff_l,d6
				move.w	Plr_ZOff_l,d7
				; add.w	xwobxoff,d6				; this was adding xwobxoff to d7, was this a bug?
				add.w	xwobxoff,d7
				add.w	xwobzoff,d6
***************************************************************remove later
				; tst.b	Vid_FullScreen_b
				; bra.s	.shiftit

				; ;ext.l	d6
				; ;ext.l	d7
				; ;asl.l	#2,d6		; Fullscreen : scale world by *4/3,
				; ;asl.l	#2,d7
				; ;divs	#3,d6
				; ;divs	#3,d7
				; ;swap	d6
				; ;swap	d7
				; ;clr.w	d6
				; ;clr.w	d7
				; ;asr.l	#2,d6
				; ;asr.l	#2,d7

				; ; stll don't really understand why the render aspect ratio gets rolled into here
				; ; as these are supposed to be the viewer/s position in the world
				; ;muls.w	#21845,d6				; (4/3<<16)/4
				; ;muls.w	#21845,d7

				; ; Change suggestion by AL
				; muls.w	#19661,d6				; (5/6<<16)/4
				; muls.w	#19661,d7

				; bra.s	.donsht

; .shiftit:

***************************************************************
; divs #3,d6
; divs #3,d7
				swap	d6
				swap	d7
				clr.w	d6
				clr.w	d7
				asr.l	#1,d6
				asr.l	#1,d7


.donsht:
				move.w	scaleval(pc),d3			; FIMXE: is this an opportunity to scale for Vid_DoubleWidth_b/Vid_DoubleHeight_b?
				beq.s	.samescale
				bgt.s	.scaledown

				neg.w	d3
				asr.l	d3,d7
				asr.l	d3,d6
				bra.s	.samescale

.scaledown:
				asl.l	d3,d6
				asl.l	d3,d7

.samescale:
				move.l	d6,sxoff
				move.l	d7,szoff
				bra		pastscale

; TODO figure out these fellers

				align 4
ypos:			dc.l	0
minz:			dc.l	0

top:			dc.w	0
bottom:			dc.w	0

nfloors:		dc.w	0
lighttype:		dc.w	0

df_FlatIsAbove_w:
				dc.w	0

draw_ScanlineStep_w:
				dc.w	0
df_ViewToFloorDist_w:
				dc.w	0

df_DistToBottom_w:
				dc.w	0

				align 4
OneOverN_vw:		; 1/N	* 16384
				dc.w	0						;16384/0 not defined
val				SET		1
				REPT	MAX_ONE_OVER_N
				dc.w	16384/val
val				SET		val+1
				ENDR


********************************************************************************

				; Walk the stored lines and draw them
pastscale:
				tst.b	drawit(pc)
				beq		dont_draw_floor

				tst.b	Vid_DoubleHeight_b
				beq		pix1h

				; Vid_DoubleHeight_b rendering
				move.l	a0,-(a7)
				move.w	draw_ScanlineStep_w,d1				; line to line in screen
				add.w	d1,draw_ScanlineStep_w				; x2
				move.l	#LeftSideTable_vw,a4
				move.w	top(pc),d1
				tst.b	df_FlatIsAbove_w					; is above camera?
				beq.s	.clipfloor				; no, its a floor!

; Its a ceiling, clip it to top/bottom
; For ceilings, the top and bottom have reversed roles
; The ceiling's +Y goes "up" on the screen, with Vid_ViewHorizonY_w of screen mapping to 0.
; That's why there's the gymnastics with ; (Vid_ViewHorizonY_w - N) to transform the
; screen clipping coordinates into "ceiling coordinates"
; This turns the 'top' variable actually into the bottommost Y of the ceiling.

				move.w	Vid_ViewHorizonY_w,d7
				btst	#0,d7
				bne.s	.evenMiddleRoof

				sub.w	#SCREEN_WIDTH,a6			; with regular nx1 rendering, we usually start at an odd line for ceiling rendering

.evenMiddleRoof:
				subq	#1,d7
				sub.w	d1,d7
				move.w	d7,df_DistToBottom_w
				move.w	bottom(pc),d7			; bottom of floor
				move.w	Vid_ViewHorizonY_w,d3
				move.w	d3,d4
				sub.w	draw_TopClip_w,d3
				sub.w	draw_BottomClip_w,d4
				cmp.w	d3,d1
				bge		predontdrawfloor		; top_of_floor >= (Vid_ViewHorizonY_w-draw_TopClip_w)

				cmp.w	d4,d7
				blt		predontdrawfloor		; bottom_of_floor < (Vid_ViewHorizonY_w-draw_BottomClip_w) ?

				cmp.w	d4,d1
				bge.s	.nocliptoproof			; top_of_floor >= (Vid_ViewHorizonY_w-draw_BottomClip_w)  ?

				move.w	d4,d1					; clip top_of_floor to (Vid_ViewHorizonY_w-draw_BottomClip_w)

.nocliptoproof:
				cmp.w	d3,d7
				blt		.doneclip

				move.w	d3,d7
				bra		.doneclip

; Its a floor, clip it to top/bottom
; FIXME: didn't we already clip to the bottom clip (minZ) ?

.clipfloor:
				move.w	Vid_BottomY_w,d7
				move.w	Vid_ViewHorizonY_w,d4
				btst	#0,d4
				beq.s	.evenMiddleFloor

				add.w	#SCREEN_WIDTH,a6

.evenMiddleFloor:
				sub.w	d4,d7
				subq	#1,d7
				sub.w	d1,d7
				move.w	d7,df_DistToBottom_w
				move.w	bottom(pc),d7
				move.w	draw_BottomClip_w,d4
				sub.w	Vid_ViewHorizonY_w,d4
				cmp.w	d4,d1
				bge		predontdrawfloor		; top >= (draw_BottomClip_w - Vid_ViewHorizonY_w)

				move.w	draw_TopClip_w,d3
				sub.w	Vid_ViewHorizonY_w,d3
				cmp.w	d3,d1
				bge.s	.nocliptopfloor			; top >= (draw_TopClip_w - Vid_ViewHorizonY_w)

				move.w	d3,d1					; clip top_of_floor to (draw_TopClip_w - Vid_ViewHorizonY_w)

.nocliptopfloor:
				cmp.w	d3,d7
				ble		predontdrawfloor		; (bottom) <= (draw_TopClip_w - Vid_ViewHorizonY_w) : bottom <= draw_TopClip_w (bottom of floor above draw_TopClip_w)

				cmp.w	d4,d7
				blt.s	.noclipbotfloor			; (bottom) < (draw_BottomClip_w)

				move.w	d4,d7					; bottom = draw_BottomClip_w

.noclipbotfloor:
.doneclip:
				;addq.w	#1,d1					; snap start of floor to even line - needed?!
				;and.w	#~1,d1

				lea		(a4,d1*2),a4			; adress of first floor/roof line
				addq	#1,d7
				sub.w	d1,d7					; number of lines
				asr.w	#1,d7					; number of lines /2 for Vid_DoubleHeight_b
				ble		predontdrawfloor		; nothing left?

				asr.w	#1,d1					; top line/2 for Vid_DoubleHeight_b
				move.w	df_ViewToFloorDist_w,d0		; ydist<<6 to floor/ceiling	; distance of viewer to floor
;***************************************************************
;could this be screen width * 0.33333 ?
				tst.b	Vid_FullScreen_b
				beq.s .smallscreen

				muls	#107,d0
				bra	.fullscreen

.smallscreen:
				; FIXME: why muls here? Is this addressing the floor tile row?
				IFD OPT060
				muls.w	#64,d0
				ELSE
				ext.l	d0
				lsl.l	#6,d0
				ENDC

.fullscreen:
;***************************************************************
				move.l	d0,a2					; a2
				move.w	d1,d0
				bne.s	.notzero

				moveq	#1,d0					; always start at line 1?

.notzero:
				add.w	d0,d0					; start line# *2 Vid_DoubleHeight_b
				muls.w	draw_ScanlineStep_w,d1				; top line in screen times renderwidth (typical 320)
				add.l	d1,a6					; this is where we start writing?
				move.l	Draw_PaletteShadeTablePtr_l,a1
				add.l	#256*32,a1
				lea		draw_FloorLine,a5
				move.w	#4,tonextline			; line tab advance
				bra		pix2h

				; Regular Nx1 line rendering
pix1h:
				move.l	a0,-(a7)
				move.l	#LeftSideTable_vw,a4
				move.w	top(pc),d1
				tst.b	df_FlatIsAbove_w
				beq.s	clipfloor

				; clip roof?
				move.w	Vid_ViewHorizonY_w,d7
				subq	#1,d7
				sub.w	d1,d7
				move.w	d7,df_DistToBottom_w
				move.w	bottom(pc),d7
				move.w	Vid_ViewHorizonY_w,d3
				move.w	d3,d4
				sub.w	draw_TopClip_w,d3
				sub.w	draw_BottomClip_w,d4
				cmp.w	d3,d1
				bge		predontdrawfloor		; top >= Vid_ViewHorizonY_w - draw_TopClip_w

				cmp.w	d4,d7
				blt		predontdrawfloor		; bottom >= Vid_ViewHorizonY_w - bottomclip

				cmp.w	d4,d1
				bge.s	.nocliptoproof			F; top >= Vid_ViewHorizonY_w - bottomclip

				move.w	d4,d1					; top = Vid_ViewHorizonY_w - bottomclip

.nocliptoproof:
				cmp.w	d3,d7
				blt		doneclip

				move.w	d3,d7
				bra		doneclip

clipfloor:
				move.w	Vid_BottomY_w,d7
				sub.w	Vid_ViewHorizonY_w,d7
				subq	#1,d7
				sub.w	d1,d7
				move.w	d7,df_DistToBottom_w
				move.w	bottom(pc),d7
				move.w	draw_BottomClip_w,d4
				sub.w	Vid_ViewHorizonY_w,d4
				cmp.w	d4,d1
				bge		predontdrawfloor		; top >= (draw_BottomClip_w - Vid_ViewHorizonY_w)

				move.w	draw_TopClip_w,d3
				sub.w	Vid_ViewHorizonY_w,d3
				cmp.w	d3,d1
				bge.s	.nocliptopfloor			; top >= (draw_TopClip_w - Vid_ViewHorizonY_w)

				move.w	d3,d1					; top =  (draw_TopClip_w - Vid_ViewHorizonY_w)

.nocliptopfloor:
				cmp.w	d3,d7
				ble		predontdrawfloor		; bottom <=  (draw_TopClip_w - Vid_ViewHorizonY_w)

				cmp.w	d4,d7
				blt.s	.noclipbotfloor			; bottom <= (draw_BottomClip_w - Vid_ViewHorizonY_w)

				move.w	d4,d7					; botom = (draw_BottomClip_w - Vid_ViewHorizonY_w)

.noclipbotfloor:

doneclip:
				lea		(a4,d1*2),a4			; go to top linetab
				move.w	df_ViewToFloorDist_w,d0
;***************************************************************
;could this be screen width * 0.33333 ?
				tst.b	Vid_FullScreen_b
				beq.s .smallscreen

				muls	#107,d0
				bra	.fullscreen

.smallscreen:
				; FIXME: why muls here? Is this addressing the floor tile row?
				IFD OPT060
				muls	#64,d0
				ELSE
				ext.l	d0
				lsl.l	#6,d0
				ENDC
.fullscreen:
;***************************************************************

				move.l	d0,a2
; muls #25,d0
; adda.w d0,a2
; lea (a2,d1*2),a2
				sub.w	d1,d7					;  number of lines to draw
				ble		predontdrawfloor

				move.w	d1,d0					; current line
				bne.s	.notzero

				moveq	#1,d0					; at least start at line 1 ?!
												; We later divide  by d0, so make sure its not 0
.notzero:
				muls	draw_ScanlineStep_w,d1
				add.l	d1,a6					; renderbuffer start address
; sub.l d1,REFPTR
				move.l	Draw_PaletteShadeTablePtr_l,a1
				add.l	#256*32,a1
;				move.l	LineToUse,a5			; This function ptr has been stored by the very outermost
				lea		draw_FloorLine,a5
				move.w	#2,tonextline			; lefttab/righttab advance?

				;double height rendering
pix2h:
				tst.b	draw_UseGouraudFlats_b
				bne		dogourfloor

				tst.b	df_ClippingRequired_b
				beq		dofloornoclip

dofloor:
; move.w (a2)+,d0
				move.w	Draw_LeftClip_w,d3
				move.w	Draw_RightClip_w,d4
				move.w	RightSideTable_vw-LeftSideTable_vw(a4),d2 ; get rightside of line
				addq	#1,d2					; why? Is the right side X not inclusive?
				cmp.w	d3,d2					; does this make sense?
				ble.s	nodrawline				; rightside <= Draw_LeftClip_w?

				cmp.w	d4,d2
				ble.s	noclipright				; Draw_RightClip_w <= rightside?

				move.w	d4,d2					; clip rightside to Draw_RightClip_w

noclipright:
				move.w	(a4),d1					; leftside x
				cmp.w	d4,d1
				bge.s	nodrawline				; leftside >= Draw_RightClip_w?

				cmp.w	d3,d1
				bge.s	noclipleft				; leftside >= Draw_LeftClip_w

				move.w	d3,d1					; leftside = Draw_LeftClip_w

noclipleft:
				cmp.w	d1,d2
				ble.s	nodrawline				; rightside <= leftside?

				move.w	d1,leftedge
				move.w	d2,rightedge
				move.l	a6,a3
				movem.l	d0/d7/a2/a4/a5/a6,-(a7)

				; perspective correct interpolation of Z over the floor by just looking at
				; the screenspace coordinate and the floor height
				; https://youtu.be/2ZAIIDXoBis?t=1385

				move.l	a2,d7					; df_ViewToFloorDist_w*64 (distance of viewer Y to floor in worldspace)
				;asl.l	#2,d7		; *4 = * 256
				;ext.l	d0
				;divs.w	d0,d7		; df_ViewToFloorDist_w * 256 / currentline
				;ext.l	d7

				lsr.l	#4,d7
				mulu.w	OneOverN_vw(pc,d0.w*2),d7	;  df_ViewToFloorDist_w * 64 * 16384 / currentline
				lsr.l	#8,d7

				; for some reason important to write.l here
				move.l	d7,d0					; Z of current screen line projected to floor

				jsr		(a5)					; Call the horizontal line drawing routine!

				movem.l	(a7)+,d0/d7/a2/a4/a5/a6

nodrawline:
				sub.w	#1,df_DistToBottom_w
				move.w	draw_ScanlineStep_w(pc),d3
				adda.w	d3,a6

; ext.l d3
; sub.l d3,REFPTR
				move.w	tonextline,d3
				add.w	d3,a4
				asr.w	#1,d3
				add.w	d3,d0
				subq	#1,d7
				bgt		dofloor

predontdrawfloor:
				move.l	(a7)+,a0

dont_draw_floor:
				rts

tonextline:		dc.w	0
df_ClippingRequired_b:	dc.w	0

dofloornoclip:
; move.w (a2)+,d0
				move.w	RightSideTable_vw-LeftSideTable_vw(a4),d2 ;offset from leftside table entry to right side table entry
				addq	#1,d2					;
				move.w	(a4),d1
				move.w	d1,leftedge
				move.w	d2,rightedge
				move.l	a6,a3
				movem.l	d0/d7/a2/a4/a5/a6,-(a7)

				;move.l	a2,d7
				;asl.l	#2,d7
				;ext.l	d0
				;divs.l	d0,d7

				move.l	 a2,d7
				lsr.l	#4,d7
				mulu.w	OneOverN_vw(pc,d0.w*2),d7	;
				lsr.l	#8,d7
				move.l	d7,d0
				jsr		(a5)

				movem.l	(a7)+,d0/d7/a2/a4/a5/a6
				sub.w	#1,df_DistToBottom_w
				move.w	draw_ScanlineStep_w(pc),d3
				adda.w	d3,a6
; ext.l d3
; sub.l d3,REFPTR
				move.w	tonextline,d3
				add.w	d3,a4
				asr.w	#1,d3
				add.w	d3,d0
				subq	#1,d7
				bgt		dofloornoclip

				bra		predontdrawfloor

dogourfloor:
				tst.b	df_ClippingRequired_b
				beq		dofloornoclipGOUR

dofloorGOUR:
; move.w (a2)+,d0
				move.w	Draw_LeftClip_w,d3
				move.w	Draw_RightClip_w,d4
				move.w	RightSideTable_vw-LeftSideTable_vw(a4),d2
				move.w	d2,d5
				sub.w	(a4),d5
				addq	#1,d5
				moveq	#0,d6
				addq	#1,d2
				cmp.w	d3,d2
				ble		nodrawlineGOUR

				cmp.w	d4,d2
				ble.s	nocliprightGOUR

				move.w	d4,d2

nocliprightGOUR:
				move.w	(a4),d1
				cmp.w	d4,d1
				bge		nodrawlineGOUR

				cmp.w	d3,d1
				bge.s	noclipleftGOUR

				move.w	d3,d6
				subq	#1,d6
				sub.w	d1,d6
				move.w	d3,d1

noclipleftGOUR:
				cmp.w	d1,d2
				ble		nodrawlineGOUR

				move.w	d1,leftedge
				move.w	d2,rightedge

				move.l	a2,d2

				;asl.l	#2,d2
				;ext.l	d0
				;divs.l	d0,d2
				;move.l	d2,draw_Distance_l
				;asr.l	#7,d2
				;asr.l	#2,d2

				lsr.l	#4,d2
				mulu.w	OneOverN_vw(pc,d0.w*2),d2	;
				lsr.l	#8,d2

				move.l	d2,draw_Distance_l
				asr.l	#7,d2
				asr.l	#2,d2

; addq #5,d2
; add.w lighttype,d2

				moveq	#0,d1
				moveq	#0,d3
				move.w	LeftBrightTable_vw-LeftSideTable_vw(a4),d1
				add.w	d2,d1
				bge.s	.okbl
				moveq	#0,d1
.okbl:
; asr.w #1,d1
				cmp.w	#30,d1
				ble.s	.okdl
				move.w	#30,d1
.okdl:

				move.w	RightBrightTable_vw-LeftSideTable_vw(a4),d3
				add.w	d2,d3
				bge.s	.okbr

				moveq	#0,d3

.okbr:
; asr.w #1,d3
				cmp.w	#30,d3
				ble.s	.okdr

				move.w	#30,d3
.okdr:
				sub.w	d1,d3
				asl.w	#8,d1
				move.w	d1,leftbright
				swap	d3
				tst.l	d3
				bgt.s	.OKITSPOSALREADY

				neg.l	d3
				asr.l	#6,d3
				divs	d5,d3 ; ??
				neg.w	d3
				bra.s	.OKNOWITSNEG

.OKITSPOSALREADY:
				asr.l	#6,d3
				divs	d5,d3

.OKNOWITSNEG:
				muls	d3,d6
				add.w	#256*4,d6
				asr.w	#2,d6
				sf		d6
				add.w	leftbright,d6
				bge.s	.oklbnn

				moveq	#0,d6

.oklbnn:
				move.w	d6,leftbright
				ext.l	d3
				asr.l	#2,d3
; swap d3
; asl.w #8,d3
				move.w	d3,brightspd
				move.l	a6,a3
				movem.l	d0/d7/a2/a4/a5/a6,-(a7)
				move.l	draw_Distance_l,d0
				move.l	Draw_PaletteShadeTablePtr_l,a1
				add.l	#256*32,a1
				move.l	Draw_FloorTexturesPtr_l,a0
				adda.w	whichtile,a0
				jsr		pastfloorbright

				movem.l	(a7)+,d0/d7/a2/a4/a5/a6

nodrawlineGOUR:
				sub.w	#1,df_DistToBottom_w
				move.w	draw_ScanlineStep_w(pc),d3
				adda.w	d3,a6
; ext.l d3
; sub.l d3,REFPTR
				move.w	tonextline,d3
				add.w	d3,a4
				asr.w	#1,d3
				add.w	d3,d0
				subq	#1,d7
				bgt		dofloorGOUR

predontdrawfloorGOUR:
				move.l	(a7)+,a0

dontdrawfloorGOUR:
				rts

;REFPTR:			dc.l	0


; Gouraud floor line drawing

dofloornoclipGOUR:
; move.w (a2)+,d0
				move.w	RightSideTable_vw-LeftSideTable_vw(a4),d2
				addq	#1,d2
				move.w	(a4),d1
				move.w	d1,leftedge
				move.w	d2,rightedge
				sub.w	d1,d2
				move.l	a2,d6

;				asl.l	#2,d6
;				ext.l	d0
;				divs.l	d0,d6

				asr.l	#4,d6
				mulu.w	OneOverN_vw(pc,d0.w*2),d6
				asr.l	#8,d6	; from n << 20 down to n << 8

				move.l	d6,d5
				asr.l	#7,d5
				asr.l	#2,d5
; addq #5,d5
; add.w lighttype,d5

				moveq	#0,d1
				moveq	#0,d3
				move.w	LeftBrightTable_vw-LeftSideTable_vw(a4),d1
				add.w	d5,d1
				bge.s	.okbl

				moveq	#0,d1
.okbl:
; asr.w #1,d1
				cmp.w	#30,d1
				ble.s	.okdl

				move.w	#30,d1

.okdl:
				move.w	RightBrightTable_vw-LeftSideTable_vw(a4),d3
				add.w	d5,d3
				bge.s	.okbr
				moveq	#0,d3
.okbr:
; asr.w #1,d3
				cmp.w	#30,d3
				ble.s	.okdr

				move.w	#30,d3

.okdr:
				sub.w	d1,d3
				asl.w	#8,d1
				move.w	d1,leftbright
				swap	d3
				ext.l	d2
				divs.l	d2,d3
				asr.l	#8,d3
				move.w	d3,brightspd
				move.l	a6,a3
				movem.l	d0/d7/a2/a4/a5/a6,-(a7)
				move.l	d6,d0
				move.l	d0,draw_Distance_l
				move.l	Draw_PaletteShadeTablePtr_l,a1
				add.l	#256*32,a1
				move.l	Draw_FloorTexturesPtr_l,a0
				adda.w	whichtile,a0
				jsr		pastfloorbright

				movem.l	(a7)+,d0/d7/a2/a4/a5/a6
				sub.w	#1,df_DistToBottom_w
				move.w	draw_ScanlineStep_w(pc),d3
				adda.w	d3,a6
; ext.l d3
; sub.l d3,REFPTR

				move.w	tonextline,d3
				add.w	d3,a4
				asr.w	#1,d3
				add.w	d3,d0
				subq	#1,d7
				bgt		dofloornoclipGOUR
				bra		predontdrawfloorGOUR

drawit:
                dc.w	0

				align 4

***************************
* Right then, time for the floor
* routine...
* For test purposes, give it
* a3 = point to screen
* d0= z distance away
* and Vis_SinVal_w+Vis_CosVal_w must be set up.
***************************


tstwhich:		dc.w	0
whichtile:		dc.w	0
leftedge:		dc.w	0
rightedge:		dc.w	0

;rndpt:			dc.l	rndtab

draw_Distance_l:			dc.l	0

********************************************************************************
				; Draw one floor line
draw_FloorLine:
				move.l	Draw_FloorTexturesPtr_l,a0
				adda.w	whichtile,a0
				move.w	lighttype,d1
				move.l	d0,draw_Distance_l					; df_ViewToFloorDist_w*64 * 256 / firstline
				move.l	d0,d2					;
				********************
;* Old version
				asr.l	#2,d2
				asr.l	#8,d2					; df_ViewToFloorDist_w / 1024
				add.w	#5,d1					; add 5 to lighttype?!
				add.w	d2,d1					; clamp lighting on the line
				bge.s	.fixedbright

				moveq	#0,d1					; low clamp

.fixedbright:
				cmp.w	#28,d1
				ble.s	.smallbright

				move.w	#28,d1					; high clamp

.smallbright:
				move.l	Draw_PaletteShadeTablePtr_l,a1
				add.l	#256*32,a1

				; todo - is this used?
				add.w	.floorbright(pc,d1.w*2),a1 ; adjust brightness of line
				bra		pastfloorbright

				align 4
.floorbright:
				dc.w	512*0
				dc.w	512*1
				dc.w	512*2
				dc.w	512*3
				dc.w	512*4
				dc.w	512*5
				dc.w	512*6
				dc.w	512*7
				dc.w	512*8
				dc.w	512*9
				dc.w	512*10
				dc.w	512*11
				dc.w	512*12
				dc.w	512*13
				dc.w	512*14
				dc.w	512*15
				dc.w	512*16
				dc.w	512*17
				dc.w	512*18
				dc.w	512*19
				dc.w	512*20
				dc.w	512*21
				dc.w	512*22
				dc.w	512*23
				dc.w	512*24
				dc.w	512*25
				dc.w	512*26
				dc.w	512*27
				dc.w	512*28
				dc.w	512*29
				dc.w	512*30
				dc.w	512*31

widthleft:		dc.w	0
scaleval:		dc.w	0
sxoff:			dc.l	0						; viewer position in floor texture space?
szoff:			dc.l	0
xoff34:			dc.w	0
zoff34:			dc.w	0
scosval:		dc.w	0
ssinval:		dc.w	0

			; Floor drawing
pastfloorbright:

				; these directly determine the texture gradients
				; as function of the player view direction
				; d0 = distance of line to viewer along Z axis
				move.l	d0,d1					; distance of line to viewer along Z axis
				muls	Vis_CosVal_w,d1				; cos * dist
				move.l	d0,d2
				muls	Vis_SinVal_w,d2				;
				neg.l	d2						; -sin * width
				asr.l	#2,d2
				asr.l	#2,d1

scaleprog:
				move.w	scaleval(pc),d3
				beq.s	.samescale
				bgt.s	.scaledown
				; scale up
				neg.w	d3
				asr.l	d3,d1
				asr.l	d3,d2
				bra.s	.samescale
.scaledown:
				asl.l	d3,d1					; cos * dist * scale	step size of line through texture at distance 'dist'
				asl.l	d3,d2					; -sin * dist * scale


				; view vector R * (-ViewDist*.75 , ViewDist)^T
				; I think the 0.75 related to the field of view
				; It is supposed to produce left left start coordinate
				; of the line in floor texture coordinates
.samescale
				move.l	d1,d3					; dist * cos * scale
				move.l	d3,d6					; dist * cos * scale
				move.l	d3,d5					; dist * cos * scale
				asr.l	#1,d6					; dist * cos * scale * 0.5
				add.l	d6,d3					; dist * cos * scale * 1.5
				asr.l	#1,d3					; dist * cos * scale * 0.75

				move.l	d2,d4					; -dist * sin * scale
				move.l	d4,d6					; -dist * sin * scale
				asr.l	#1,d6					; -dist * sin * scale * 0.5
				add.l	d4,d6					; -dist * sin * scale * 1.5
				asr.l	#1,d6					; -dist * sin * scale * 0.75

				add.l	d3,d4					; left t = (dist * cos * scale * 0.75) - (dist * sin * scale)
				neg.l	d4						; - start x

				sub.l	d6,d5					; left s= -1 * -1 * (dist * sin * scale * 0.75) + (dist * cos * scale)

				add.l	sxoff,d4				; d4/d5 is the texture starting position?
				add.l	szoff,d5

				tst.b	Vid_FullScreen_b
				beq.s	.nob

				moveq	#0,d6
				move.w	leftedge(pc),d6			; left edge of clipped floor line in screenspace
				beq.s	.nomultleftB

				; if the clipped left edge of the floor line is > 0,
				; need  to inset the start of the floorspace coordinate accordingly

				; 0xABADCAFE - Apply fullscreen multiplier (3/5)), approximating as 1229/2048
				muls	#1229,d6
				asr.l	#8,d6
				asr.l	#3,d6

				move.l	d1,a4					; save width * cos * scale
				move.l	d2,a5					; save width * sin * scale

				muls.l	d6,d1					; ds/dx  * left start
				asr.l	#7,d1					; sin/cos are << 15; this shifts it down to << 8
				add.l	d1,d4					; current floor line start texel s

				muls.l	d6,d2					; dt/dx * left start
				asr.l	#7,d2					; sin/cos are << 15; this shifts it down to << 8
				add.l	d2,d5					; current floor line start texel t

				move.l	a4,d1					; restore
				move.l	a5,d2

				move.w	leftedge(pc),d6

.nomultleftB:

				move.w	d4,startsmoothx
				move.w	d5,startsmoothz

				asr.l	#8,d4
				asl.l	#8,d5

				move.w	d4,d5

				; multiply floor space step ds/dx and dt/dx by Fullscreen multiplier
				asr.l	#6,d1					; don't shift by 7, but 6, to achieve 2/3
				asr.l	#6,d2

				; 0xABADCAFE - Apply fullscreen multiplier (uses 3/5 here)
				; Pipper's fullscreen: Scale factor is 192/320
				; Use quicker evaluation of 3/10, 77/256 => 0.30078125
				muls.l  #77,d1
				muls.l  #77,d2
				asr.l	#8,d1
				asr.l	#8,d2

				bra.s	doneallmult

.nob			;		smallscreen				left edge insetting
				moveq	#0,d6
				move.w	leftedge(pc),d6
				beq.s	nomultleft				; skip if at left screen edge already

				move.l	d1,a4					; save  width * cos * scale
				move.l	d2,a5					; save width * sin * scale

				muls.l	d6,d1					; left start * ds/dx
				asr.l	#7,d1
				add.l	d1,d4					; start texel x

				muls.l	d6,d2					; left start * dt/dx
				asr.l	#7,d2
				add.l	d2,d5					; start texel y

				move.l	a4,d1					; restore
				move.l	a5,d2					; restore

				move.w	leftedge(pc),d6

nomultleft:		;		final					start coordinate in floor texture space
				move.w	d4,startsmoothx
				move.w	d5,startsmoothz

				asr.l	#8,d4					;  s / 256
				asl.l	#8,d5					;  t * 256

				move.w	d4,d5					; move s into lower half of t

				asr.l	#7,d1					; ds/dx / 128 = ds/dx << 8
				asr.l	#7,d2					; dt/dx / 128 = dt/dx << 8
; divs.l #3,d1
; divs.l #3,d2

doneallmult:

				move.w	d1,a4					; save ds/dx and dt/dx
				move.w	d2,a5

				asl.l	#8,d2					;  dt/dx << 16
; and.w #%0011111100000000,d2
				asr.l	#8,d1					;  ds/dx
				move.w	d1,d2					;  move ds/dx into lower half of dt/dx

				move.l	#$3fff3fff,d1
				and.l	d1,d5

				;tst.b	Vid_DoubleWidth_b
				;beq.s	.nodoub
				bra.s	.nodoub

				; old doublewidth rendering
				and.b	#$fe,d6					; remove LSB in lower 8 bit, only draw even columns?

				move.w	d6,a2
				moveq	#0,d0
				move.w	rightedge(pc),d3
				lea		(a3,a2.w),a3
				move.w	d3,d7
				sub.w	a2,d7
				asr.w	#1,d7
				move.w	startsmoothx,d3

				tst.b	draw_UseWater_b
				bne		draw_WaterSurfaceDouble
		; tst.b draw_UseGouraudFlats_b
				bra		gouraudfloorDOUB

.nodoub:
				move.w	d6,a2					; left start X
				moveq	#0,d0
				move.w	rightedge(pc),d3
				lea		(a3,a2.w),a3			; start adress in screen
				move.w	d3,d7
				sub.w	a2,d7					; end X - start X : line width

intofirststrip:
allintofirst:

				move.w	startsmoothx,d3

tstwat:

				tst.b	draw_UseWater_b
				bne		draw_WaterSurface
; tst.b draw_UseGouraudFlats_b					; FIXME: this effectively disables bumpmapped floors...
												; opportunity to reenable and see what happens

				bra		draw_GoraudFloor

ordinary:
				moveq	#0,d0

				dbra	d7,acrossscrn
				rts

draw_UseGouraudFlats_b:		dc.w	0

				align 4
backbefore:
				and.w	d1,d5
				move.b	(a0,d5.w*4),d0
				add.w	a4,d3
				addx.l	d6,d5
				move.w	(a1,d0.w*2),(a3)
				addq	#4,a3
				dbcs	d7,acrossscrn
				dbcc	d7,backbefore
				bra.s	past1

acrossscrn:
				and.w	d1,d5
				move.b	(a0,d5.w*4),d0
				add.w	a4,d3
				addx.l	d2,d5
				move.w	(a1,d0.w*2),(a3)
				addq	#4,a3
				dbcs	d7,acrossscrn
				dbcc	d7,backbefore
past1:
				bcc.s	gotoacross

				move.w	d4,d7
				bne.s	.notdoneyet
				rts

.notdoneyet:
				cmp.w	#32,d7
				ble.s	.notoowide
				move.w	#32,d7
.notoowide:
				sub.w	d7,d4
				addq	#4,a3

				dbra	d7,backbefore
				rts


gotoacross:
				move.w	d4,d7
				bne.s	.notdoneyet
				rts
.notdoneyet:

				cmp.w	#32,d7
				ble.s	.notoowide
				move.w	#32,d7
.notoowide
				sub.w	d7,d4
				addq	#4,a3

				dbra	d7,acrossscrn
				rts

				align 4
leftbright:		dc.l  0
brightspd:		dc.l  0

				IFD OPT060
				include "modules/draw/draw_floor_060.s"
				ELSE
				include "modules/draw/draw_floor.s"
				ENDC

				align 4

gouraudfloorDOUB:
				move.w	leftbright,d0
				move.l	d1,d4
				move.w	brightspd,d1
				add.w	d1,d1
				add.l	d2,d2

				move.w	d7,d3
				asr.w	#1,d7
				btst	#0,d3
				beq.s	.nosingle1
				move.w	d5,d3
				move.l	d5,d6
				lsr.w	#8,d3
				swap	d6
				move.b	d3,d6
				move.w	d0,d3
				move.b	(a0,d6.w*4),d3
				add.w	d1,d0
				add.l	d2,d5
				and.l	d4,d5
				move.w	(a1,d3.w),(a3)+

.nosingle1:
				move.w	d7,d3
				asr.w	#1,d7
				btst	#0,d3
				beq.s	.nosingle2
				move.w	d5,d3
				move.l	d5,d6
				lsr.w	#8,d3
				swap	d6
				move.b	d3,d6
				move.w	d0,d3
				move.b	(a0,d6.w*4),d3
				add.w	d1,d0
				add.l	d2,d5
				and.l	d4,d5
				move.l	d5,d6
				swap	d6
				move.w	(a1,d3.w),(a3)+
				move.w	d5,d3
				lsr.w	#8,d3
				move.b	d3,d6
				move.w	d0,d3
				move.b	(a0,d6.w*4),d3
				add.w	d1,d0
				add.l	d2,d5
				and.l	d4,d5
				move.w	(a1,d3.w),(a3)+

.nosingle2:
				move.l	d5,d6
				swap	d6
				dbra	d7,acrossscrngourD
				rts

				align 4
acrossscrngourD:
				move.w	d5,d3
				lsr.w	#8,d3
				move.b	d3,d6
				move.w	d0,d3
				move.b	(a0,d6.w*4),d3
				add.w	d1,d0
				add.l	d2,d5
				and.l	d4,d5
				move.l	d5,d6
				swap	d6
				move.w	(a1,d3.w),(a3)+
				move.w	d5,d3
				lsr.w	#8,d3
				move.b	d3,d6
				move.w	d0,d3
				move.b	(a0,d6.w*4),d3
				add.w	d1,d0
				add.l	d2,d5
				and.l	d4,d5
				move.l	d5,d6
				swap	d6
				move.w	(a1,d3.w),(a3)+
				move.w	d5,d3
				lsr.w	#8,d3
				move.b	d3,d6
				move.w	d0,d3
				move.b	(a0,d6.w*4),d3
				add.w	d1,d0
				add.l	d2,d5
				and.l	d4,d5
				move.l	d5,d6
				swap	d6
				move.w	(a1,d3.w),(a3)+
				move.w	d5,d3
				lsr.w	#8,d3
				move.b	d3,d6
				move.w	d0,d3
				move.b	(a0,d6.w*4),d3
				add.w	d1,d0
				add.l	d2,d5
				and.l	d4,d5
				move.l	d5,d6
				swap	d6
				move.w	(a1,d3.w),(a3)+
				dbra	d7,acrossscrngourD
				rts

				move.w	d4,d7
				bne.s	.notdoneyet
				move.l	d0,leftbright

				rts

.notdoneyet:
				cmp.w	#32,d7
				ble.s	.notoowide
				move.w	#32,d7
.notoowide
				sub.w	d7,d4
				addq	#4,a3

; dbra d7,backbeforegour
				rts

				align 4
draw_LastWaterFramePtr_l:
				dc.l	draw_WaterFramePtrs_vl

draw_WaterFramePtrs_vl:
				dc.l	draw_WaterFrames_vb
				dc.l	draw_WaterFrames_vb+2
				dc.l	draw_WaterFrames_vb+256
				dc.l	draw_WaterFrames_vb+256+2
				dc.l	draw_WaterFrames_vb+512
				dc.l	draw_WaterFrames_vb+512+2
				dc.l	draw_WaterFrames_vb+768
				dc.l	draw_WaterFrames_vb+768+2
draw_EndWaterFramePtrs_l:

draw_WaterFramePtr_l:		dc.l	draw_WaterFrames_vb


wateroff:		dc.l	0

wtan:			dc.w	0

draw_WaterSurface:
				move.l	d1,d4

				add.l	wateroff,d5

				move.l	Draw_PaletteShadeTablePtr_l,a1
				add.l	#256*16,a1 ; halfway into the glare shade table
				move.l	draw_Distance_l,d0

;				asr.l	#2,d0 ; 0xABADCAFE - this seems to affect the opacity
				;sf		d0

				and.l	#$3f00,d0

				add.w	d0,d0
				cmp.w	#5*512,d0
				blt.s	.notoowater

				move.w	#5*512,d0

.notoowater:
				adda.w	d0,a1
				move.l	draw_Distance_l,d0
				asl.w	#7,d0
				add.w	wtan,d0
				AMOD_I	d0
				move.l	#SinCosTable_vw,a0
				move.w	(a0,d0.w),d0
				ext.l	d0
				move.l	draw_Distance_l,d3
				add.w	#300,d3
				divs	d3,d0
				asr.w	#5,d0
				addq	#4,d0
				cmp.w	df_DistToBottom_w,d0
				blt.s	oknotoffbototot
				move.w	df_DistToBottom_w,d0
				subq	#1,d0

oknotoffbototot:

; move.w draw_Distance_l,d3
; asr.w #7,d3
; add.w d3,d0

				tst.b	Vid_DoubleHeight_b
				beq.s	.nodoub
				and.b	#$fe,d0
.nodoub:

				muls	#SCREEN_WIDTH,d0
				tst.b	df_FlatIsAbove_w
				beq.s	nonnnnneg
				neg.l	d0

nonnnnneg:

				move.l	d0,a6
				move.l	draw_WaterFramePtr_l,a0
				move.w	startsmoothx,d3
				dbra	d7,acrossscrnw
				rts

backbeforew:
				and.w	d1,d5
				move.w	(a0,d5.w*4),d0
				add.w	d0,d0
				move.b	(a3,a6.w),d0
				move.b	(a1,d0.w),(a3)+
				add.w	a4,d3
				addx.l	d6,d5
				dbcs	d7,acrossscrnw
				dbcc	d7,backbeforew
				rts

acrossscrnw:
				move.w	d5,d3
				move.l	d5,d6
				lsr.w	#8,d3
				swap	d6
				move.b	d3,d6
				move.w	(a0,d6.w*4),d0
				add.w	d0,d0
				add.l	d2,d5
				move.b	(a3,a6.w),d0
				and.l	d4,d5
				move.b	(a1,d0.w),(a3)+
				dbra	d7,acrossscrnw
				rts


draw_WaterSurfaceDouble:
				move.l	d1,d4
				add.l	wateroff,d5
				move.l	Draw_PaletteShadeTablePtr_l,a1
				add.l	#256*16,a1
				move.l	draw_Distance_l,d0
				asr.l	#2,d0
				sf		d0

				add.w	d0,d0
				cmp.w	#9*512,d0
				blt.s	.notoowater
				move.w	#9*512,d0
.notoowater:

				adda.w	d0,a1

				move.l	draw_Distance_l,d0
				asl.w	#7,d0
				add.w	wtan,d0
				AMOD_I	d0
				move.l	#SinCosTable_vw,a0
				move.w	(a0,d0.w),d0
				ext.l	d0

				move.l	draw_Distance_l,d3
				add.w	#300,d3
				divs	d3,d0
				asr.w	#5,d0
				addq	#4,d0
				cmp.w	df_DistToBottom_w,d0
				blt.s	.oknotoffbototot

				move.w	df_DistToBottom_w,d0
				subq	#1,d0

.oknotoffbototot:

; move.w draw_Distance_l,d3
; asr.w #7,d3
; add.w d3,d0

				tst.b	Vid_DoubleHeight_b
				beq.s	.nodoub
				and.b	#$fe,d0
.nodoub:

				muls	#SCREEN_WIDTH,d0
				tst.b	df_FlatIsAbove_w
				beq.s	.nonnnnneg
				neg.l	d0

.nonnnnneg:
				move.l	d0,a6
				move.l	draw_WaterFramePtr_l,a0
				add.l	d2,d2
				move.w	startsmoothx,d3
				dbra	d7,acrossscrnwD
				rts


acrossscrnwD:
				move.w	d5,d3
				move.l	d5,d6
				lsr.w	#8,d3
				swap	d6
				move.b	d3,d6
				move.w	(a0,d6.w*4),d0
				add.w	d0,d0
				add.l	d2,d5
				move.b	(a3,a6.w),d0
				and.l	d4,d5
				move.w	(a1,d0.w),(a3)+
				dbra	d7,acrossscrnwD
				rts


draw_UseWater_b:		dc.w	0
				dc.w	0
startsmoothx:	dc.w	0
				dc.w	0
startsmoothz:	dc.w	0
