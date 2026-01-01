.global _start
.align 4

.equ BOARD_SIZE, 3

.data
input_buffer:
    .space 8

player_markers:
    .ascii "OX"
player_turn_offset:
    .byte 0
empty_spot_marker:
    .ascii " "
next_line_marker:
    .ascii "\n"
separator: 
    .ascii " | "
board_top_bottom:
    .ascii "  -----------\n" 
.set board_top_bottom_len, . - board_top_bottom

board:
    .ascii "         "

// MESSAGES
input_command:
    .ascii "Please input 1-9 for position you want to play: "
.set input_command_len, . - input_command

clear_screen:
    .ascii "\033[2J\033[H"  // ANSI escape codes: clear screen + move cursor to home
.set clear_screen_len, . - clear_screen

win_message:
    .ascii " WON!\n"
.set win_message_len, . - win_message


validated_input:
    .byte 0 

.text
_start:
    bl _clear_screen
    bl _print_screen
    _gameloop:
    // Get user input
    bl _get_input

    bl _apply_input

    bl _check_win_condition

    bl _switch_turn

    bl _clear_screen
    bl _print_screen

    b _gameloop

    // exit
    mov     x0, #0  
    mov     x16, #1 
    svc     #0x80


_get_input:
    // print out the instructions
    mov     x0, #1
    adrp    x1, input_command@PAGE
    add     x1, x1, input_command@PAGEOFF
    mov     x2, input_command_len
    mov     x16, #4 
    svc     #0x80 

    // get input
    mov    x0, #0    
    adrp   x1, input_buffer@PAGE
    add    x1, x1, input_buffer@PAGEOFF
    mov    x2, #8     
    mov    x16, #3   
    svc    #0x80 

    // lets load the address back
    adrp   x1, input_buffer@PAGE
    add    x1, x1, input_buffer@PAGEOFF

    // validate input if not restart
    ldrb   w1, [x1]
    sub    w1, w1, #'0' // subtract the offset of 0, to get the exact 1-9 value

    // check valid number
    cmp     w1, #9
    b.gt    _get_input
    cmp     w1, #1
    b.lt    _get_input

    // make sure it is 0-indexed
    sub    w1, w1, #1

    // check spot is free
    adrp   x2, board@PAGE
    add    x2, x2, board@PAGEOFF
    add    x2, x2, x1
    ldrb    w3, [x2]

    cmp     w3, #' '
    b.ne   _get_input   

    // store at the address validation_input
    adrp   x0, validated_input@PAGE
    add    x0, x0, validated_input@PAGEOFF
    strb   w1, [x0]

    ret

_apply_input:
    adrp   x0, validated_input@PAGE
    add    x0, x0, validated_input@PAGEOFF
    ldrb   w1, [x0]

    adrp   x2, board@PAGE
    add    x2, x2, board@PAGEOFF
    add    x2, x2, x1

    adrp   x3, player_markers@PAGE
    add    x3, x3, player_markers@PAGEOFF

    adrp   x4, player_turn_offset@PAGE
    add    x4, x4, player_turn_offset@PAGEOFF
    ldrb   w5, [x4]

    add    x3, x3, x5  
    ldrb   w5, [x3]

    strb   w5, [x2]

    ret

_switch_turn:
    // x1 = address
    // x2 = loaded offset
    adrp   x1, player_turn_offset@PAGE
    add    x1, x1, player_turn_offset@PAGEOFF
    ldrb   w2, [x1]

    add    w2, w2, #1

    cmp w2, #1
    b.le finish_switching_turn
    // else we have surpassed 1, loop back to 0
    mov    w2, #0
    
    finish_switching_turn:
        strb   w2, [x1]
        ret

_check_win_condition:
    // 
    adrp   x0, board@PAGE
    add    x0, x0, board@PAGEOFF

    mov x4, x0 // copy the address

    // rows
    // w1, w2, w3
    _row_check:
        ldrb w1, [x4]
        ldrb w2, [x4, #1]
        ldrb w3, [x4, #2]

        cmp w1, w2
        b.ne _not_win

        cmp w1, w3
        b.ne _not_win

        cmp w1, #' '
        b.eq _not_win

        // WIN!
        bl _win

        _not_win:
        add x4, x4, #3
        sub x5, x4, x0
        cmp x5, #9
        b.lt _row_check

    // columns
    // w1, w2, w3
    mov x4, x0 // copy the address
    _column_check:
        ldrb w1, [x4]
        ldrb w2, [x4, #3]
        ldrb w3, [x4, #6]

        cmp w1, w2
        b.ne _not_win_col

        cmp w1, w3
        b.ne _not_win_col

        cmp w1, #' '
        b.eq _not_win_col

        // WIN!
        bl _win

        _not_win_col:
        add x4, x4, #1
        sub x5, x4, x0
        cmp x5, #3
        b.lt _column_check

    // X conditions diagonal 1
    // top left to right
    mov x4, x0 // copy the address
    ldrb w1, [x4]
    ldrb w2, [x4, #4]
    ldrb w3, [x4, #8]

    cmp w1, w2
    b.ne _not_win_x1

    cmp w1, w3
    b.ne _not_win_x1

    cmp w1, #' '
    b.eq _not_win_x1

    bl _win
    
    _not_win_x1:


    // X conditions diagonal 
    // top right to left
    mov x4, x0 // reset the address
    ldrb w1, [x4, #2]
    ldrb w2, [x4, #4]
    ldrb w3, [x4, #6]

    cmp w1, w2
    b.ne _not_win_x2

    cmp w1, w3
    b.ne _not_win_x2

    cmp w1, #' '
    b.eq _not_win_x2

    bl _win

    _not_win_x2:
    ret
    

_clear_screen:
    // Clear screen with ASCII clear screen
    mov    x0, #1
    adrp   x1, clear_screen@PAGE
    add    x1, x1, clear_screen@PAGEOFF
    mov    x2, clear_screen_len 
    mov    x16, #4
    svc    #0x80
    ret


// print the screen of current state
_print_screen:
    // x9 = row
    // x10 = column
    // x11 and x12 for computing offset
    mov x10, #0

    // print the bottom and top
    mov     x0, #1
    adrp    x1, board_top_bottom@PAGE
    add     x1, x1, board_top_bottom@PAGEOFF
    mov     x2, board_top_bottom_len
    mov     x16, #4 
    svc     #0x80 

    _column_loop:
    // print all rows
    cmp x10, #BOARD_SIZE
    b.ge _finish_printing

    mov x9, #0

    mov     x0, #1
    adrp    x1, separator@PAGE
    add     x1, x1, separator@PAGEOFF
    mov     x2, #3
    mov     x16, #4 
    svc     #0x80 

    _row_loop:
        // we want to find the offset of the board value
        mov     x12, #3     // lets store #3 in register x12 for use in multiple
        mul     x11, x12, x10
        add     x11, x11, x9
        // print the symbol
        mov     x0, #1
        adrp    x1, board@PAGE
        add     x1, x1, board@PAGEOFF
        add     x1, x1, x11
        mov     x2, #1
        mov     x16, #4 
        svc     #0x80 

        // print the symbol 
        mov     x0, #1
        adrp    x1, separator@PAGE
        add     x1, x1, separator@PAGEOFF
        mov     x2, #3
        mov     x16, #4 
        svc     #0x80 

        // lets increment row
        add x9, x9, #1
        // check if we done with rows, if not keep going
        cmp x9, #BOARD_SIZE    
        b.lt _row_loop

    // print end of column, new line
    mov     x0, #1
    adrp    x1, next_line_marker@PAGE
    add     x1, x1, next_line_marker@PAGEOFF
    mov     x2, #1
    mov     x16, #4 
    svc     #0x80 

    // increment column
    add x10, x10, #1

    b _column_loop

    _finish_printing:
    // print the bottom and top
    mov     x0, #1
    adrp    x1, board_top_bottom@PAGE
    add     x1, x1, board_top_bottom@PAGEOFF
    mov     x2, board_top_bottom_len
    mov     x16, #4 
    svc     #0x80 

    ret


// WIN condition
_win:
    adrp   x0, player_turn_offset@PAGE
    add    x0, x0, player_turn_offset@PAGEOFF
    ldrb   w9, [x0]


    mov     x0, #1
    adrp    x1, player_markers@PAGE
    add     x1, x1, player_markers@PAGEOFF
    add     x1, x1, x9

    mov     x2, #1
    mov     x16, #4 
    svc     #0x80 


    // log you won
    mov     x0, #1
    adrp    x1, win_message@PAGE
    add     x1, x1, win_message@PAGEOFF
    mov     x2, win_message_len
    mov     x16, #4 
    svc     #0x80 

    // exit
    mov     x0, #0  
    mov     x16, #1 
    svc     #0x80