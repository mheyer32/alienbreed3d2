* floor polygon

;numsidestd:		dc.w	0
df_BottomLine_w:
				dc.w	0

df_check_for_water:
				tst.b	draw_UseWater_b
				beq.s	.not_water

				move.l	ZonePtr_l,a1
				move.w	(a1),d7
				cmp.w	Draw_CurrentZone_w,d7
				bne.s	.not_water

				;move.b	#$f,draw_FillScreenWater_b
				st      draw_FillScreenWater_b

.not_water:
				move.w	(a0)+,d6		 ; # sides-1
				lea		10(a0,d6.w*2),a0 ; 2*(sides-1) + 10
				rts

; Main Entry Point
Draw_Flats:
				; d0 contains the type (floor/roof)
				; If f0 = 1 then its a floor otherwise (=2) it's a roof.
				sf      df_FlatIsAbove_w   ; Reset
				move.w	(a0)+,d6           ; floorY of floor/ceiling?

				tst.b	draw_UseWater_b
				beq.s	.oknon

				tst.b	draw_DoAnyWater_b
				beq		.df_nothing_to_draw

.oknon:
				move.w	d6,d7
				ext.l	d7
				asl.l	#6,d7					; floorY << 6?

				cmp.l	Draw_TopOfRoom_l,d7
				blt		df_check_for_water			;

				cmp.l	Draw_BottomOfRoom_l,d7
				bgt.s	.df_nothing_to_draw

				move.w	Draw_LeftClip_w,d7
				cmp.w	Draw_RightClip_w,d7
				bge.s	.df_nothing_to_draw			; don't draw if there's no room betwen left and Draw_RightClip_w

				sub.w	flooryoff,d6			; (floorY - viewerY)

				bgt.s	.df_below_player				; floor is df_below_player
				blt.s	.df_above_player				; floor is above

				tst.b	draw_UseWater_b
				beq.s	.df_nothing_to_draw

				move.l	ZonePtr_l,a1
				move.w	(a1),d7
				cmp.w	Draw_CurrentZone_w,d7

				bne.s	.df_nothing_to_draw

				st		draw_FillScreenWater_b

.df_nothing_to_draw:
				move.w	(a0)+,d6				; sides-1
				lea		10(a0,d6.w*2),a0		; 2*(sides-1) + 10 skip sides
				rts

.df_above_player:
				tst.b	draw_UseWater_b
				beq.s	.not_water

				move.l	ZonePtr_l,a1
				move.w	(a1),d7
				cmp.w	Draw_CurrentZone_w,d7
				bne.s	.not_water

				st      draw_FillScreenWater_b

				; Is above camera
.not_water:
                btst	#1,d0					; If its above the player and if its not a ceiling (a floor?), skip it
				beq.s	.df_nothing_to_draw

				; its a ceiling
				move.w	Vid_ViewHorizonY_w,d7
				sub.w	draw_TopClip_w,d7
				ble.s	.df_nothing_to_draw

				move.w	#1,d0
				st      df_FlatIsAbove_w

				neg.w	d6
				bra.s	.df_not_below

				; is below camera
.df_below_player:
				move.w	draw_BottomClip_w,d7
				sub.w	Vid_ViewHorizonY_w,d7
				ble.s	.df_nothing_to_draw		; don't draw if no room between screen center amd bottom clip

.df_not_below:
				btst	#0,d0					; if its below the player and is not a floor, skip it
				beq.s	.df_nothing_to_draw

				move.w	d6,df_ViewToFloorDist_w	; (floorY - ViewerY) in worldspace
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
				move.l	d5,df_YPos_l			; df_YPos_l = df_ViewToFloorDist_w * 64

				;ext.l	d7
				;divs.l	d7,d6					; d6 = (floorY - ViewerY) / (Y-clip to middleY)?
												; projects the Y-clip screen coordinate to Z in the world
												; it thus

				mulu.w	OneOverN_vw(pc,d7.w*2),d6
				lsr.l	#8,d6

; visible line
				beq		.df_nothing_to_draw

				cmp.l	#32767,d6
				bgt		.df_nothing_to_draw

				move.w	d6,df_MinZ_w
				move.w	d7,df_BottomLine_w

; Go round each point finding out
; if it should be visible or not.

				move.l	a0,-(a7)
				move.w	(a0)+,d7				; number of sides
				move.l	#Rotated_vl,a1
				move.l	#OnScreen_vl,a2
				moveq	#0,d4					; some points left to left clip
				moveq	#0,d5					; some points fully between left and right clip
				moveq	#0,d6					; some points right of right clip
				sf		df_ClippingRequired_b	; some clipping will be necessary?


.corner_process_loop:
				; figure out if any left/right clipping is necessary
				; this also helps rejecting whole floors, almost in a portal-engine fashion

				move.w	(a0)+,d0				; point index
				and.w	#$fff,d0
				move.w	6(a1,d0.w*8),d1			; fetch prerotated point Z fractional part?
				ble		.cant_tell

				move.w	(a2,d0.w*2),d3			; fetch projected X coordinate
				cmp.w	Draw_LeftClip_w,d3
				bgt.s	.no_left_clip_needed	; right of left clip

				st		d4
				st		df_ClippingRequired_b
				bra.s	.nos

.no_left_clip_needed:
				cmp.w	Draw_RightClip_w,d3
				blt.s	.no_right_clip_needed	; left of right clip

				st		d6
				st		df_ClippingRequired_b
				bra.s	.nos

.no_right_clip_needed:
				st		d5

.nos:
				bra		.can_tell

.cant_tell:
				st		d5
				st		df_ClippingRequired_b

.can_tell:
				dbra	d7,.corner_process_loop

				move.l	(a7)+,a0
				tst.b	d5						; if this is 0, none of the corner points were inside the clip region
				bne.s	.df_some_floor_to_draw

				eor.b	d4,d6					; if some were left of left clip and the others right of right clip
												; some floor covers the clip region
												; only if they are all left or all right, nothing needs to be drawn
				bne		.df_nothing_to_draw

.df_some_floor_to_draw:
				DEV_CHECK_SET	SKIP_FLATS,.df_nothing_to_draw
				DEV_INC.w	VisibleFlats
				tst.b	draw_UseGouraudFlats_b
				bne		df_gouraud_sides

				move.w	#300,df_TopClip_w				; running top clip
				move.w	#-1,df_BottomClip_w				; running bottom clip
				sf		draw_DoDraw_b
				move.l	#Rotated_vl,a1
				move.l	#OnScreen_vl,a2
				move.w	(a0)+,d7				; no of sides

; clip floor polygon against closest possible visible z (due to bottom/top clipping) "df_MinZ_w"
.sideloop:
				move.w	df_MinZ_w,d6
				move.w	(a0)+,d1				; floor line point indices
				move.w	(a0),d3
				and.w	#$fff,d1				; mod 4096 , why?
				and.w	#$fff,d3				; mod 4096

				move.w	6(a1,d1*8),d4			; first z
				cmp.w	d6,d4
				bgt		.df_first_in_front

				move.w	6(a1,d3*8),d5			; sec z
				cmp.w	d6,d5
				ble		.df_both_behind

				; line must be on left and partially behind.
				sub.w	d5,d4					; dz
				move.l	(a1,d1*8),d0			; first x
				sub.l	(a1,d3*8),d0			; dx = first x - second x

				asr.l	#7,d0					; dx << 9

				sub.w	d5,d6					; distMinz = MinZ - z
												; (projecting onto nearplane)

				muls	d6,d0					; x' = dist * dx
				divs	d4,d0					; x' = distMinz * dx/dz
				ext.l	d0
				asl.l	#7,d0

				add.l	(a1,d3*8),d0			; x' = x + distMinz * dx/dz
				move.w	df_MinZ_w,d4					; z' = MinZ
				move.w	(a2,d3*2),d2
				divs.w	d4,d0					; x' - x' / MinZ
				add.w	Vid_CentreX_w,d0

				move.l	df_YPos_l,d3
				divs	d5,d3					; y2' = y2 / z2

				move.w	df_BottomLine_w,d1
				bra		.df_line_clipped

.df_first_in_front:
				move.w	6(a1,d3*8),d5			; sec z
				cmp.w	d6,d5
				bgt		.df_both_in_front

				; line must be on right and partially behind.
				sub.w	d4,d5					; dz
				move.l	(a1,d3*8),d2
				sub.l	(a1,d1*8),d2			; dx
				sub.w	d4,d6					; df_MinZ_w - z

				asr.l	#7,d2
				muls	d6,d2					; new x coord
				divs	d5,d2					; x ' = (dx >> 7) * (MinZ - z) / dz
				ext.l	d2

				asl.l	#7,d2					; x' >> 7
				add.l	(a1,d1*8),d2			; x ' = x1 + x'

				move.w	df_MinZ_w,d5
				move.w	(a2,d1*2),d0
				divs	d5,d2
				add.w	Vid_CentreX_w,d2
				move.l	df_YPos_l,d1
				divs	d4,d1
				move.w	df_BottomLine_w,d3
				bra		.df_line_clipped

.df_both_in_front:
				; Also, usefully enough, both are on-screen
				; so no bottom clipping is needed.
				move.w	(a2,d1*2),d0			; first x
				move.w	(a2,d3*2),d2			; second x
				move.l	df_YPos_l,d1
				move.l	d1,d3
				divs	d4,d1					; YPos / first z
				divs	d5,d3					; YPos / second z

				; line is  now in (d0/d1 )(d2/d3)  x/y
				; now "draw" the projected line into the line buffer which stores X
				; values
.df_line_clipped:
				move.l	#RightSideTable_vw,a3
				cmp.w	d1,d3
				beq		.df_line_flat				; if line is flat, skip

				st		draw_DoDraw_b
				bgt		.df_line_on_right
				move.l	#LeftSideTable_vw,a3

				; switch points to make line sloped downwards
				exg		d1,d3
				exg		d0,d2
				lea		(a3,d1*2),a3			; start of left side buffer
				cmp.w	df_TopClip_w(pc),d1
				bge.s	.no_new_top
				move.w	d1,df_TopClip_w

.no_new_top:
				cmp.w	df_BottomClip_w(pc),d3
				ble.s	.no_new_bottom

				move.w	d3,df_BottomClip_w

.no_new_bottom:
				sub.w	d1,d3					; dy
				sub.w	d0,d2					; dx

				blt		.line_going_left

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
.pixel_loop_right:
				move.w	d0,(a3)+				; store x in left side entry buffer
				sub.w	d2,d4					; dy - (dx mod dy)
				bge.s	.no_big_step_right
				add.w	d1,d0
				add.w	d3,d4
				dbra	d5,.pixel_loop_right
				bra		.df_line_flat

.no_big_step_right:
				add.w	d6,d0
				dbra	d5,.pixel_loop_right
				bra		.df_line_flat

			; line is  now in (d0/d1 )(d2/d3)  x/y
			; now "draw" the projected line into the line buffer which stores X
			; values
.line_going_left:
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

.pixel_loop_left:
				sub.w	d2,d4
				bge.s	.no_big_step_left
				sub.w	d1,d0
				add.w	d3,d4
				move.w	d0,(a3)+				;  store left side entry
				dbra	d5,.pixel_loop_left
				bra		.df_line_flat

.no_big_step_left:
				sub.w	d6,d0
				move.w	d0,(a3)+				; store left side entry
				dbra	d5,.pixel_loop_left
				bra		.df_line_flat

; Is this "drawing" right line into a buffer, storing the X values into a3
.df_line_on_right:
				lea		(a3,d1*2),a3			;right line entry start

				cmp.w	df_TopClip_w(pc),d1
				bge.s	.no_new_top_2
				move.w	d1,df_TopClip_w
.no_new_top_2:
				cmp.w	df_BottomClip_w(pc),d3
				ble.s	.no_new_bottom_2
				move.w	d3,df_BottomClip_w

.no_new_bottom_2:
				sub.w	d1,d3					; dy
				sub.w	d0,d2					; dx
				blt		.line_going_left_2

				ext.l	d2
				divs	d3,d2
				move.w	d2,d6
				swap	d2
				move.w	d3,d4
				move.w	d3,d5
				subq	#1,d5
				move.w	d6,d1
				addq	#1,d1

.pixel_loop_right_2:
				sub.w	d2,d4
				bge.s	.no_big_step_right_2
				add.w	d1,d0
				add.w	d3,d4
				move.w	d0,(a3)+				; store right entry
				dbra	d5,.pixel_loop_right_2
				bra		.df_line_flat

.no_big_step_right_2:
				add.w	d6,d0
				move.w	d0,(a3)+				; store right entry
				dbra	d5,.pixel_loop_right_2
				bra		.df_line_flat

.line_going_left_2:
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

.pixel_loop_left_2:
				move.w	d0,(a3)+
				sub.w	d2,d4
				bge.s	.no_big_step_left_2
				sub.w	d1,d0
				add.w	d3,d4
				dbra	d5,.pixel_loop_left_2
				bra		.df_line_flat

.no_big_step_left_2:
				sub.w	d6,d0
				dbra	d5,.pixel_loop_left

.df_line_flat:
.df_both_behind:
				dbra	d7,.sideloop
				bra		df_past_sides

				align 4
df_fbr_w:				dc.w	0 ; TODO - what are these?
df_sbr_w:				dc.w	0 ; TODO
FloorPtBrightsPtr_l:	dc.l	0

df_gouraud_sides:
				move.w	#300,df_TopClip_w
				move.w	#-1,df_BottomClip_w
				sf		draw_DoDraw_b
				move.l	#Rotated_vl,a1
				move.l	#OnScreen_vl,a2
				move.w	(a0)+,d7				; no of sides

df_side_loop_gouraud:
				move.w	df_MinZ_w,d6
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
				move.w	d4,df_fbr_w
				move.w	(a4,d5.w*8),d4
				bge.s	.okpos2
				neg.w	d4

.okpos2:
				sub.w	#300,d4
				move.w	d4,df_sbr_w

				move.w	6(a1,d1*8),d4			;first z
				cmp.w	d6,d4
				bgt		df_first_in_front_gouraud

				move.w	6(a1,d3*8),d5			; sec z
				cmp.w	d6,d5
				ble		df_both_behind_gouraud

				;** line must be on left and partially behind.
				sub.w	d5,d4

				move.w	df_fbr_w,d0
				sub.w	df_sbr_w,d0
				sub.w	d5,d6
				muls	d6,d0

				divs	d4,d0
				add.w	df_sbr_w,d0
				move.w	d0,df_fbr_w

				move.l	(a1,d1*8),d0
				sub.l	(a1,d3*8),d0
				asr.l	#7,d0
				muls	d6,d0					; new x coord
				divs	d4,d0

				ext.l	d0
				asl.l	#7,d0

				add.l	(a1,d3*8),d0
				move.w	df_MinZ_w,d4
				move.w	(a2,d3*2),d2
				divs	d4,d0
				add.w	Vid_CentreX_w,d0
				move.l	df_YPos_l,d3
				divs	d5,d3

				move.w	df_BottomLine_w,d1
				bra		df_line_clipped_gouraud

df_first_in_front_gouraud:
				move.w	6(a1,d3*8),d5			; sec z
				cmp.w	d6,d5
				bgt		df_both_in_front_gouraud

;** line must be on right and partially behind.
				sub.w	d4,d5					; dz

				move.w	df_sbr_w,d2
				sub.w	df_fbr_w,d2
				sub.w	d4,d6
				muls	d6,d2
				divs	d5,d2
				add.w	df_fbr_w,d2
				move.w	d2,df_sbr_w

				move.l	(a1,d3*8),d2
				sub.l	(a1,d1*8),d2			; dx
				asr.l	#7,d2
				muls	d6,d2					; new x coord
				divs	d5,d2

				ext.l	d2
				asl.l	#7,d2
				add.l	(a1,d1*8),d2
				move.w	df_MinZ_w,d5					; MinZ = nearclip distance?
				move.w	(a2,d1*2),d0
				divs	d5,d2
				add.w	Vid_CentreX_w,d2
				move.l	df_YPos_l,d1
				divs	d4,d1
				move.w	df_BottomLine_w,d3
				bra		df_line_clipped_gouraud

df_both_in_front_gouraud:
;* Also, usefully enough, both are on-screen
;* so no bottom clipping is needed.

				move.w	(a2,d1*2),d0			; first x
				move.w	(a2,d3*2),d2			; second x
				move.l	df_YPos_l,d1
				move.l	d1,d3
				divs	d4,d1					; first y
				divs	d5,d3					; second y


df_line_clipped_gouraud:
				move.l	#RightSideTable_vw,a3
				cmp.w	d1,d3
				bne		df_line_not_flat_gouraud

				bra		df_line_flat_gouraud

df_line_not_flat_gouraud:
				st		draw_DoDraw_b
				bgt		df_line_on_right_gouraud
				move.l	#LeftSideTable_vw,a3
				exg		d1,d3
				exg		d0,d2

				lea		(a3,d1*2),a3			; left side entry
				lea		LeftBrightTable_vw-LeftSideTable_vw(a3),a4 ; left side brightness entry

				cmp.w	df_TopClip_w(pc),d1
				bge.s	.no_new_top

				move.w	d1,df_TopClip_w

.no_new_top:
				cmp.w	df_BottomClip_w(pc),d3
				ble.s	.no_new_bottom

				move.w	d3,df_BottomClip_w

.no_new_bottom:
				sub.w	d1,d3					; dy
				sub.w	d0,d2					; dx

				blt		.line_going_left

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
				move.w	df_sbr_w,d1
				move.w	df_fbr_w,d2
				sub.w	d1,d2
				ext.l	d2
				asl.w	#8,d2					; is this some gouraud math?
				asl.w	#2,d2
				divs	d3,d2
				ext.l	d2
				asl.l	#6,d2
				swap	d1

.pixel_loop_right:
				move.w	d0,(a3)+				; store left side entry
				swap	d1
				move.w	d1,(a4)+				; store left side entry brightness
				swap	d1
				add.l	d2,d1
				sub.w	a5,d4
				bge.s	.no_big_step_right
				add.w	a6,d0
				add.w	d3,d4
				dbra	d5,.pixel_loop_right
				bra		df_line_flat_gouraud

.no_big_step_right:
				add.w	d6,d0
				dbra	d5,.pixel_loop_right
				bra		df_line_flat_gouraud

.line_going_left:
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
				move.w	df_sbr_w,d1
				move.w	df_fbr_w,d2
				sub.w	d1,d2
				ext.l	d2
				asl.w	#8,d2
				asl.w	#2,d2
				divs	d3,d2
				ext.l	d2
				asl.l	#6,d2
				swap	d1

.pixel_loop_left:
				swap	d1
				move.w	d1,(a4)+				; store right side entry brightness
				swap	d1
				add.l	d2,d1
				sub.w	a5,d4
				bge.s	.no_big_step_left
				sub.w	a6,d0
				add.w	d3,d4
				move.w	d0,(a3)+				; store left side entry
				dbra	d5,.pixel_loop_left
				bra		df_line_flat_gouraud

.no_big_step_left:
				sub.w	d6,d0
				move.w	d0,(a3)+				; store left side entry
				dbra	d5,.pixel_loop_left
				bra		df_line_flat_gouraud

df_line_on_right_gouraud:
				lea		(a3,d1*2),a3			; left side entry
				lea		RightBrightTable_vw-RightSideTable_vw(a3),a4 ; right brightness entry
				cmp.w	df_TopClip_w(pc),d1
				bge.s	.no_new_top

				move.w	d1,df_TopClip_w

.no_new_top:
				cmp.w	df_BottomClip_w(pc),d3
				ble.s	.no_new_bottom

				move.w	d3,df_BottomClip_w

.no_new_bottom:
				sub.w	d1,d3					; dy
				sub.w	d0,d2					; dx
				blt		.line_going_left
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
				move.w	df_fbr_w,d1
				move.w	df_sbr_w,d2
				sub.w	d1,d2
				ext.l	d2
				asl.w	#8,d2
				asl.w	#2,d2
				divs	d3,d2
				ext.l	d2
				asl.l	#6,d2
				swap	d1

.pixel_loop_right:
				swap	d1
				move.w	d1,(a4)+				; store right side brightness entry
				swap	d1
				add.l	d2,d1
				sub.w	a5,d4
				bge.s	.no_big_step_right
				add.w	a6,d0
				add.w	d3,d4
				move.w	d0,(a3)+				; store right side entry
				dbra	d5,.pixel_loop_right
				bra		df_line_flat_gouraud

.no_big_step_right:
				add.w	d6,d0
				move.w	d0,(a3)+				;  store right side entry
				dbra	d5,.pixel_loop_right
				bra		df_line_flat_gouraud

.line_going_left:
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
				move.w	df_fbr_w,d1
				move.w	df_sbr_w,d2
				sub.w	d1,d2
				ext.l	d2
				asl.w	#8,d2
				asl.w	#2,d2
				divs	d3,d2
				ext.l	d2
				asl.l	#6,d2
				swap	d1

.pixel_loop_left:
				swap	d1
				move.w	d1,(a4)+				; store left entry brightness
				swap	d1
				add.l	d2,d1
				move.w	d0,(a3)+				; store left entry x
				sub.w	a5,d4
				bge.s	.no_big_step_left

				sub.w	a6,d0
				add.w	d3,d4
				dbra	d5,.pixel_loop_left
				bra		df_line_flat_gouraud

.no_big_step_left:
				sub.w	d6,d0
				dbra	d5,.pixel_loop_left

df_line_flat_gouraud:
df_both_behind_gouraud:
				dbra	d7,df_side_loop_gouraud


; I think wwhat happens is that the above code records lots of left/right pixel
; pairs in lefttab, leftbrightab, righttab and RightBrightTable_vw by edge-walking the floor polygon.
; Each entry's offset in the tables are hard0-wired to a specific Y position in the rendered
; image. I.e. lighttab[5] is the leftmost X coordinate of the floor on line 5 of the screen.

; Here we setup the actual line drawing
df_past_sides:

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
				move.w	d6,df_FloorTextureIndex_w
				move.w	(a0)+,d6
				add.w	Zone_Bright_w,d6
				move.w	d6,df_LightType_w
				tst.b   df_FlatIsAbove_w
				beq		.df_ground_floor

; on ceiling:
				move.w	#-SCREEN_WIDTH,draw_ScanlineStep_w	; ceilings are walked bottom to top
				suba.w	#SCREEN_WIDTH,a6

.df_ground_floor:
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

;.donsht:
				move.w	scaleval(pc),d3			; FIMXE: is this an opportunity to scale for Vid_DoubleWidth_b/Vid_DoubleHeight_b?
				beq.s	.same_scale
				bgt.s	.scale_down

				neg.w	d3
				asr.l	d3,d7
				asr.l	d3,d6
				bra.s	.same_scale

.scale_down:
				asl.l	d3,d6
				asl.l	d3,d7

.same_scale:
				move.l	d6,sxoff
				move.l	d7,szoff
				bra		df_past_scale


				align 4
df_YPos_l:				dc.l	0
df_MinZ_w:				dc.w	0
df_TopClip_w:			dc.w	0 ; Running top clip extent
df_BottomClip_w:		dc.w	0 ; Running bottom clip extent
df_LightType_w:			dc.w	0
df_FlatIsAbove_w:		dc.w	0
df_ViewToFloorDist_w:	dc.w	0
df_DistToBottom_w:		dc.w	0
draw_ScanlineStep_w:	dc.w	0 ; Stride to next scanline (can be down or up)

				align 4
OneOverN_vw:							; 1/N	* 16384
				dc.w	0				; 16384/0 not defined
val				SET		1
				REPT	MAX_ONE_OVER_N
				dc.w	16384/val
val				SET		val+1
				ENDR


********************************************************************************

				; Walk the stored lines and draw them
df_past_scale:
				tst.b	draw_DoDraw_b(pc)
				beq		df_dont_draw_floor

				tst.b	Vid_DoubleHeight_b
				beq		df_SingleHeightPixels

				; Vid_DoubleHeight_b rendering
				move.l	a0,-(a7)
				move.w	draw_ScanlineStep_w,d1				; line to line in screen
				add.w	d1,draw_ScanlineStep_w				; x2
				move.l	#LeftSideTable_vw,a4
				move.w	df_TopClip_w(pc),d1
				tst.b	df_FlatIsAbove_w					; is above camera?
				beq.s	.df_clip_floor				; no, its a floor!

; Its a ceiling, clip it to top/bottom
; For ceilings, the top and bottom have reversed roles
; The ceiling's +Y goes "up" on the screen, with Vid_ViewHorizonY_w of screen mapping to 0.
; That's why there's the gymnastics with ; (Vid_ViewHorizonY_w - N) to transform the
; screen clipping coordinates into "ceiling coordinates"
; This turns the 'top' variable actually into the bottommost Y of the ceiling.

				move.w	Vid_ViewHorizonY_w,d7
				btst	#0,d7
				bne.s	.even_middle_roof

				sub.w	#SCREEN_WIDTH,a6			; with regular nx1 rendering, we usually start at an odd line for ceiling rendering

.even_middle_roof:
				subq	#1,d7
				sub.w	d1,d7
				move.w	d7,df_DistToBottom_w
				move.w	df_BottomClip_w(pc),d7			; bottom of floor
				move.w	Vid_ViewHorizonY_w,d3
				move.w	d3,d4
				sub.w	draw_TopClip_w,d3
				sub.w	draw_BottomClip_w,d4
				cmp.w	d3,d1
				bge		df_pre_dont_draw_floor		; top_of_floor >= (Vid_ViewHorizonY_w-draw_TopClip_w)

				cmp.w	d4,d7
				blt		df_pre_dont_draw_floor		; bottom_of_floor < (Vid_ViewHorizonY_w-draw_BottomClip_w) ?

				cmp.w	d4,d1
				bge.s	.no_clip_top_roof			; top_of_floor >= (Vid_ViewHorizonY_w-draw_BottomClip_w)  ?

				move.w	d4,d1					; clip top_of_floor to (Vid_ViewHorizonY_w-draw_BottomClip_w)

.no_clip_top_roof:
				cmp.w	d3,d7
				blt		.df_done_clip

				move.w	d3,d7
				bra		.df_done_clip

; Its a floor, clip it to top/bottom
; FIXME: didn't we already clip to the bottom clip (minZ) ?

.df_clip_floor:
				move.w	Vid_BottomY_w,d7
				move.w	Vid_ViewHorizonY_w,d4
				btst	#0,d4
				beq.s	.even_middle_floor

				add.w	#SCREEN_WIDTH,a6

.even_middle_floor:
				sub.w	d4,d7
				subq	#1,d7
				sub.w	d1,d7
				move.w	d7,df_DistToBottom_w
				move.w	df_BottomClip_w(pc),d7
				move.w	draw_BottomClip_w,d4
				sub.w	Vid_ViewHorizonY_w,d4
				cmp.w	d4,d1
				bge		df_pre_dont_draw_floor		; top >= (draw_BottomClip_w - Vid_ViewHorizonY_w)

				move.w	draw_TopClip_w,d3
				sub.w	Vid_ViewHorizonY_w,d3
				cmp.w	d3,d1
				bge.s	.no_clip_top_floor			; top >= (draw_TopClip_w - Vid_ViewHorizonY_w)

				move.w	d3,d1					; clip top_of_floor to (draw_TopClip_w - Vid_ViewHorizonY_w)

.no_clip_top_floor:
				cmp.w	d3,d7
				ble		df_pre_dont_draw_floor		; (bottom) <= (draw_TopClip_w - Vid_ViewHorizonY_w) : bottom <= draw_TopClip_w (bottom of floor above draw_TopClip_w)

				cmp.w	d4,d7
				blt.s	.df_done_clip			; (bottom) < (draw_BottomClip_w)

				move.w	d4,d7					; bottom = draw_BottomClip_w

.df_done_clip:
				;addq.w	#1,d1					; snap start of floor to even line - needed?!
				;and.w	#~1,d1

				lea		(a4,d1*2),a4			; adress of first floor/roof line
				addq	#1,d7
				sub.w	d1,d7					; number of lines
				asr.w	#1,d7					; number of lines /2 for Vid_DoubleHeight_b
				ble		df_pre_dont_draw_floor		; nothing left?

				asr.w	#1,d1					; top line/2 for Vid_DoubleHeight_b
				move.w	df_ViewToFloorDist_w,d0		; ydist<<6 to floor/ceiling	; distance of viewer to floor
;***************************************************************
;could this be screen width * 0.33333 ?
				tst.b	Vid_FullScreen_b
				beq.s .small_screen

				muls	#107,d0
				bra	.full_screen

.small_screen:
				; FIXME: why muls here? Is this addressing the floor tile row?
				IFD OPT060
				muls.w	#64,d0
				ELSE
				ext.l	d0
				lsl.l	#6,d0
				ENDC

.full_screen:
;***************************************************************
				move.l	d0,a2					; a2
				move.w	d1,d0
				bne.s	.not_zero

				moveq	#1,d0					; always start at line 1?

.not_zero:
				add.w	d0,d0					; start line# *2 Vid_DoubleHeight_b
				muls.w	draw_ScanlineStep_w,d1				; top line in screen times renderwidth (typical 320)
				add.l	d1,a6					; this is where we start writing?
				move.l	Draw_PaletteShadeTablePtr_l,a1
				add.l	#256*32,a1
				lea		draw_FloorLine,a5
				move.w	#4,draw_ToNextLine_w			; line tab advance
				bra		df_DoubleHeightPixels

df_SingleHeightPixels:
				; Regular Nx1 line rendering
				move.l	a0,-(a7)
				move.l	#LeftSideTable_vw,a4
				move.w	df_TopClip_w(pc),d1
				tst.b	df_FlatIsAbove_w
				beq.s	.df_clip_floor

				; clip roof?
				move.w	Vid_ViewHorizonY_w,d7
				subq	#1,d7
				sub.w	d1,d7
				move.w	d7,df_DistToBottom_w
				move.w	df_BottomClip_w(pc),d7
				move.w	Vid_ViewHorizonY_w,d3
				move.w	d3,d4
				sub.w	draw_TopClip_w,d3
				sub.w	draw_BottomClip_w,d4
				cmp.w	d3,d1
				bge		df_pre_dont_draw_floor		; top >= Vid_ViewHorizonY_w - draw_TopClip_w

				cmp.w	d4,d7
				blt		df_pre_dont_draw_floor		; bottom >= Vid_ViewHorizonY_w - bottomclip

				cmp.w	d4,d1
				bge.s	.no_clip_top_roof			; top >= Vid_ViewHorizonY_w - bottomclip

				move.w	d4,d1					; top = Vid_ViewHorizonY_w - bottomclip

.no_clip_top_roof:
				cmp.w	d3,d7
				blt		.df_done_clip

				move.w	d3,d7
				bra		.df_done_clip

.df_clip_floor:
				move.w	Vid_BottomY_w,d7
				sub.w	Vid_ViewHorizonY_w,d7
				subq	#1,d7
				sub.w	d1,d7
				move.w	d7,df_DistToBottom_w
				move.w	df_BottomClip_w(pc),d7
				move.w	draw_BottomClip_w,d4
				sub.w	Vid_ViewHorizonY_w,d4
				cmp.w	d4,d1
				bge		df_pre_dont_draw_floor		; top >= (draw_BottomClip_w - Vid_ViewHorizonY_w)

				move.w	draw_TopClip_w,d3
				sub.w	Vid_ViewHorizonY_w,d3
				cmp.w	d3,d1
				bge.s	.no_clip_top_floor			; top >= (draw_TopClip_w - Vid_ViewHorizonY_w)

				move.w	d3,d1					; top =  (draw_TopClip_w - Vid_ViewHorizonY_w)

.no_clip_top_floor:
				cmp.w	d3,d7
				ble		df_pre_dont_draw_floor		; bottom <=  (draw_TopClip_w - Vid_ViewHorizonY_w)

				cmp.w	d4,d7
				blt.s	.df_done_clip			; bottom <= (draw_BottomClip_w - Vid_ViewHorizonY_w)

				move.w	d4,d7					; botom = (draw_BottomClip_w - Vid_ViewHorizonY_w)

.df_done_clip:
				lea		(a4,d1*2),a4			; go to top linetab
				move.w	df_ViewToFloorDist_w,d0
;***************************************************************
;could this be screen width * 0.33333 ?
				tst.b	Vid_FullScreen_b
				beq.s .small_screen

				muls	#107,d0
				bra	.full_screen

.small_screen:
				; FIXME: why muls here? Is this addressing the floor tile row?
				IFD OPT060
				muls	#64,d0
				ELSE
				ext.l	d0
				lsl.l	#6,d0
				ENDC
.full_screen:
;***************************************************************

				move.l	d0,a2
				sub.w	d1,d7					;  number of lines to draw
				ble		df_pre_dont_draw_floor

				move.w	d1,d0					; current line
				bne.s	.not_zero

				moveq	#1,d0					; at least start at line 1 ?!
												; We later divide  by d0, so make sure its not 0
.not_zero:
				muls	draw_ScanlineStep_w,d1
				add.l	d1,a6					; renderbuffer start address
				move.l	Draw_PaletteShadeTablePtr_l,a1
				add.l	#256*32,a1
				lea		draw_FloorLine,a5 ; This function ptr has been stored by the very outermost
				move.w	#2,draw_ToNextLine_w			; lefttab/righttab advance?

df_DoubleHeightPixels:
				; Low res Nx2 line rendering
				tst.b	draw_UseGouraudFlats_b
				bne		df_do_gouraud_floor

				tst.b	df_ClippingRequired_b
				beq		df_do_floor_no_clip

df_do_floor:
; move.w (a2)+,d0
				move.w	Draw_LeftClip_w,d3
				move.w	Draw_RightClip_w,d4
				move.w	RightSideTable_vw-LeftSideTable_vw(a4),d2 ; get rightside of line
				addq	#1,d2					; why? Is the right side X not inclusive?
				cmp.w	d3,d2					; does this make sense?
				ble.s	.df_no_draw_line				; rightside <= Draw_LeftClip_w?

				cmp.w	d4,d2
				ble.s	.df_no_clip_right				; Draw_RightClip_w <= rightside?

				move.w	d4,d2					; clip rightside to Draw_RightClip_w

.df_no_clip_right:
				move.w	(a4),d1					; leftside x
				cmp.w	d4,d1
				bge.s	.df_no_draw_line				; leftside >= Draw_RightClip_w?

				cmp.w	d3,d1
				bge.s	.df_no_clip_left				; leftside >= Draw_LeftClip_w

				move.w	d3,d1					; leftside = Draw_LeftClip_w

.df_no_clip_left:
				cmp.w	d1,d2
				ble.s	.df_no_draw_line				; rightside <= leftside?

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

.df_no_draw_line:
				sub.w	#1,df_DistToBottom_w
				move.w	draw_ScanlineStep_w(pc),d3
				adda.w	d3,a6
				move.w	draw_ToNextLine_w,d3
				add.w	d3,a4
				asr.w	#1,d3
				add.w	d3,d0
				subq	#1,d7
				bgt		df_do_floor

df_pre_dont_draw_floor:
				move.l	(a7)+,a0

df_dont_draw_floor:
				rts

draw_ToNextLine_w:		dc.w	0
df_ClippingRequired_b:	dc.w	0

df_do_floor_no_clip:
; move.w (a2)+,d0
				move.w	RightSideTable_vw-LeftSideTable_vw(a4),d2 ;offset from leftside table entry to right side table entry
				addq	#1,d2					;
				move.w	(a4),d1
				move.w	d1,leftedge
				move.w	d2,rightedge
				move.l	a6,a3
				movem.l	d0/d7/a2/a4/a5/a6,-(a7)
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
				move.w	draw_ToNextLine_w,d3
				add.w	d3,a4
				asr.w	#1,d3
				add.w	d3,d0
				subq	#1,d7
				bgt		df_do_floor_no_clip

				bra		df_pre_dont_draw_floor

df_do_gouraud_floor:
				tst.b	df_ClippingRequired_b
				beq		df_do_floor_no_clip_gouraud

df_do_floor_gouraud:
				move.w	Draw_LeftClip_w,d3
				move.w	Draw_RightClip_w,d4
				move.w	RightSideTable_vw-LeftSideTable_vw(a4),d2
				move.w	d2,d5
				sub.w	(a4),d5
				addq	#1,d5
				moveq	#0,d6
				addq	#1,d2
				cmp.w	d3,d2
				ble		.df_no_draw_line_gouraud

				cmp.w	d4,d2
				ble.s	.df_no_clip_right_gouraud

				move.w	d4,d2

.df_no_clip_right_gouraud:
				move.w	(a4),d1
				cmp.w	d4,d1
				bge		.df_no_draw_line_gouraud

				cmp.w	d3,d1
				bge.s	.df_no_clip_left_gouraud

				move.w	d3,d6
				subq	#1,d6
				sub.w	d1,d6
				move.w	d3,d1

.df_no_clip_left_gouraud:
				cmp.w	d1,d2
				ble		.df_no_draw_line_gouraud

				move.w	d1,leftedge
				move.w	d2,rightedge
				move.l	a2,d2
				lsr.l	#4,d2
				mulu.w	OneOverN_vw(pc,d0.w*2),d2	;
				lsr.l	#8,d2

				move.l	d2,draw_Distance_l
				asr.l	#7,d2
				asr.l	#2,d2
				moveq	#0,d1
				moveq	#0,d3
				move.w	LeftBrightTable_vw-LeftSideTable_vw(a4),d1
				add.w	d2,d1
				bge.s	.okbl

				moveq	#0,d1

.okbl:
				cmp.w	#30,d1
				ble.s	.okdl
				move.w	#30,d1
.okdl:

				move.w	RightBrightTable_vw-LeftSideTable_vw(a4),d3
				add.w	d2,d3
				bge.s	.okbr

				moveq	#0,d3

.okbr:
				cmp.w	#30,d3
				ble.s	.okdr

				move.w	#30,d3

.okdr:
				sub.w	d1,d3
				asl.w	#8,d1
				move.w	d1,df_LeftBright_w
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
				add.w	df_LeftBright_w,d6
				bge.s	.oklbnn

				moveq	#0,d6

.oklbnn:
				move.w	d6,df_LeftBright_w
				ext.l	d3
				asr.l	#2,d3
				move.w	d3,df_BrightStep_w
				move.l	a6,a3
				movem.l	d0/d7/a2/a4/a5/a6,-(a7)
				move.l	draw_Distance_l,d0
				move.l	Draw_PaletteShadeTablePtr_l,a1
				add.l	#256*32,a1
				move.l	Draw_FloorTexturesPtr_l,a0
				adda.w	df_FloorTextureIndex_w,a0
				jsr		df_past_floor_bright

				movem.l	(a7)+,d0/d7/a2/a4/a5/a6

.df_no_draw_line_gouraud:
				sub.w	#1,df_DistToBottom_w
				move.w	draw_ScanlineStep_w(pc),d3
				adda.w	d3,a6
				move.w	draw_ToNextLine_w,d3
				add.w	d3,a4
				asr.w	#1,d3
				add.w	d3,d0
				subq	#1,d7
				bgt		df_do_floor_gouraud

df_pre_dont_draw_floor_gouraud:
				move.l	(a7)+,a0
				rts


; Gouraud floor line drawing

df_do_floor_no_clip_gouraud:
				move.w	RightSideTable_vw-LeftSideTable_vw(a4),d2
				addq	#1,d2
				move.w	(a4),d1
				move.w	d1,leftedge
				move.w	d2,rightedge
				sub.w	d1,d2
				move.l	a2,d6

				asr.l	#4,d6
				mulu.w	OneOverN_vw(pc,d0.w*2),d6
				asr.l	#8,d6	; from n << 20 down to n << 8

				move.l	d6,d5
				asr.l	#7,d5
				asr.l	#2,d5
				moveq	#0,d1
				moveq	#0,d3
				move.w	LeftBrightTable_vw-LeftSideTable_vw(a4),d1
				add.w	d5,d1
				bge.s	.okbl

				moveq	#0,d1
.okbl:
				cmp.w	#30,d1
				ble.s	.okdl

				move.w	#30,d1

.okdl:
				move.w	RightBrightTable_vw-LeftSideTable_vw(a4),d3
				add.w	d5,d3
				bge.s	.okbr
				moveq	#0,d3

.okbr:
				cmp.w	#30,d3
				ble.s	.okdr

				move.w	#30,d3

.okdr:
				sub.w	d1,d3
				asl.w	#8,d1
				move.w	d1,df_LeftBright_w
				swap	d3
				ext.l	d2
				divs.l	d2,d3
				asr.l	#8,d3
				move.w	d3,df_BrightStep_w
				move.l	a6,a3
				movem.l	d0/d7/a2/a4/a5/a6,-(a7)
				move.l	d6,d0
				move.l	d0,draw_Distance_l
				move.l	Draw_PaletteShadeTablePtr_l,a1
				add.l	#256*32,a1
				move.l	Draw_FloorTexturesPtr_l,a0
				adda.w	df_FloorTextureIndex_w,a0
				jsr		df_past_floor_bright

				movem.l	(a7)+,d0/d7/a2/a4/a5/a6
				sub.w	#1,df_DistToBottom_w
				move.w	draw_ScanlineStep_w(pc),d3
				adda.w	d3,a6
				move.w	draw_ToNextLine_w,d3
				add.w	d3,a4
				asr.w	#1,d3
				add.w	d3,d0
				subq	#1,d7
				bgt		df_do_floor_no_clip_gouraud
				bra		df_pre_dont_draw_floor_gouraud

draw_DoDraw_b:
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


tstwhich:				dc.w	0
df_FloorTextureIndex_w:	dc.w	0
leftedge:				dc.w	0
rightedge:				dc.w	0
draw_Distance_l:		dc.l	0

********************************************************************************
				; Draw one floor line
draw_FloorLine:
				move.l	Draw_FloorTexturesPtr_l,a0
				adda.w	df_FloorTextureIndex_w,a0
				move.w	df_LightType_w,d1
				move.l	d0,draw_Distance_l					; df_ViewToFloorDist_w*64 * 256 / firstline
				move.l	d0,d2					;
;				********************
;* Old version
				asr.l	#2,d2
				asr.l	#8,d2					; df_ViewToFloorDist_w / 1024
				add.w	#5,d1					; add 5 to df_LightType_w?!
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
				bra		df_past_floor_bright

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

draw_UseGouraudFlats_b:		dc.w	0

			; Floor drawing
df_past_floor_bright:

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

df_scale_prog:
				move.w	scaleval(pc),d3
				beq.s	.same_scale
				bgt.s	.scale_down
				; scale up
				neg.w	d3
				asr.l	d3,d1
				asr.l	d3,d2
				bra.s	.same_scale

.scale_down:
				asl.l	d3,d1					; cos * dist * scale	step size of line through texture at distance 'dist'
				asl.l	d3,d2					; -sin * dist * scale


				; view vector R * (-ViewDist*.75 , ViewDist)^T
				; I think the 0.75 related to the field of view
				; It is supposed to produce left left start coordinate
				; of the line in floor texture coordinates
.same_scale:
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

				bra.s	.df_done_all_mult

.nob:			;		smallscreen				left edge insetting
				moveq	#0,d6
				move.w	leftedge(pc),d6
				beq.s	.df_no_mult_left				; skip if at left screen edge already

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

.df_no_mult_left:		;		final					start coordinate in floor texture space
				move.w	d4,startsmoothx
				move.w	d5,startsmoothz
				asr.l	#8,d4					;  s / 256
				asl.l	#8,d5					;  t * 256
				move.w	d4,d5					; move s into lower half of t
				asr.l	#7,d1					; ds/dx / 128 = ds/dx << 8
				asr.l	#7,d2					; dt/dx / 128 = dt/dx << 8

.df_done_all_mult:
				move.w	d1,a4					; save ds/dx and dt/dx
				move.w	d2,a5

				asl.l	#8,d2					;  dt/dx << 16
				asr.l	#8,d1					;  ds/dx
				move.w	d1,d2					;  move ds/dx into lower half of dt/dx

				move.l	#$3fff3fff,d1
				and.l	d1,d5

				;tst.b	Vid_DoubleWidth_b
				;beq.s	.not_double_width
				bra.s	.not_double_width

; Unreachable without double width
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
				bra		df_gouraud_floor_double

.not_double_width:
				move.w	d6,a2					; left start X
				moveq	#0,d0
				move.w	rightedge(pc),d3
				lea		(a3,a2.w),a3			; start adress in screen
				move.w	d3,d7
				sub.w	a2,d7					; end X - start X : line width

				move.w	startsmoothx,d3

				tst.b	draw_UseWater_b
				bne		draw_WaterSurface
; tst.b draw_UseGouraudFlats_b					; FIXME: this effectively disables bumpmapped floors...
												; opportunity to reenable and see what happens

				bra		draw_GoraudFloor

				; Ordinary
				moveq	#0,d0

				dbra	d7,.df_across_screen
				rts

.df_back_before: ; we branch backwards to get here.
				and.w	d1,d5
				move.b	(a0,d5.w*4),d0
				add.w	a4,d3
				addx.l	d6,d5
				move.w	(a1,d0.w*2),(a3)
				addq	#4,a3
				dbcs	d7,.df_across_screen
				dbcc	d7,.df_back_before
				bra.s	.past1

.df_across_screen:
				and.w	d1,d5
				move.b	(a0,d5.w*4),d0
				add.w	a4,d3
				addx.l	d2,d5
				move.w	(a1,d0.w*2),(a3)
				addq	#4,a3
				dbcs	d7,.df_across_screen
				dbcc	d7,.df_back_before

.past1:
				bcc.s	.df_goto_across

				move.w	d4,d7
				bne.s	.not_done_yet
				rts

.not_done_yet:
				cmp.w	#32,d7
				ble.s	.no_too_wide

				move.w	#32,d7

.no_too_wide:
				sub.w	d7,d4
				addq	#4,a3

				dbra	d7,.df_back_before
				rts


.df_goto_across:
				move.w	d4,d7
				bne.s	.not_done_yet_2
				rts

.not_done_yet_2:
				cmp.w	#32,d7
				ble.s	.no_too_wide_2
				move.w	#32,d7

.no_too_wide_2:
				sub.w	d7,d4
				addq	#4,a3
 				dbra	d7,.df_across_screen
				rts

				align 4
df_LeftBright_w:		dc.l  0
df_BrightStep_w:		dc.l  0

				IFD OPT060
				include "modules/draw/draw_floor_060.s"
				ELSE
				include "modules/draw/draw_floor.s"
				ENDC

				align 4

df_gouraud_floor_double:
				move.w	df_LeftBright_w,d0
				move.l	d1,d4
				move.w	df_BrightStep_w,d1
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
				dbra	d7,.across_screen
				rts

				align 4
.across_screen:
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
				dbra	d7,.across_screen
				rts

				move.w	d4,d7
				bne.s	.not_done_yet

				move.l	d0,df_LeftBright_w ; All other accesses are word sized, is d0 scaled?
				rts

.not_done_yet:
				cmp.w	#32,d7
				ble.s	.no_too_wide

				move.w	#32,d7
.no_too_wide:
				sub.w	d7,d4
				addq	#4,a3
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
				blt.s	.oknotoffbototot

				move.w	df_DistToBottom_w,d0
				subq	#1,d0

.oknotoffbototot:
				tst.b	Vid_DoubleHeight_b
				beq.s	.not_double_height

				and.b	#$fe,d0

.not_double_height:
				muls	#SCREEN_WIDTH,d0
				tst.b	df_FlatIsAbove_w
				beq.s	.not_above

				neg.l	d0

.not_above:
				move.l	d0,a6
				move.l	draw_WaterFramePtr_l,a0
				move.w	startsmoothx,d3
				dbra	d7,.across_screen
				rts

.back_before:
				and.w	d1,d5
				move.w	(a0,d5.w*4),d0
				add.w	d0,d0
				move.b	(a3,a6.w),d0
				move.b	(a1,d0.w),(a3)+
				add.w	a4,d3
				addx.l	d6,d5
				dbcs	d7,.across_screen
				dbcc	d7,.back_before
				rts

.across_screen:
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
				dbra	d7,.across_screen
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
				tst.b	Vid_DoubleHeight_b
				beq.s	.not_double_height

				and.b	#$fe,d0

.not_double_height:
				muls	#SCREEN_WIDTH,d0
				tst.b	df_FlatIsAbove_w
				beq.s	.not_above

				neg.l	d0

.not_above:
				move.l	d0,a6
				move.l	draw_WaterFramePtr_l,a0
				add.l	d2,d2
				move.w	startsmoothx,d3
				dbra	d7,.across_screen
				rts

.across_screen:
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
				dbra	d7,.across_screen
				rts


draw_UseWater_b:
				dc.w	0
				dc.w	0
startsmoothx:	dc.w	0
				dc.w	0
startsmoothz:	dc.w	0
