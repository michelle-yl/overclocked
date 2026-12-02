`timescale 1ns / 1ps

// Testbench for screen renderer (screen_renderer.v)
// One full screen sweep = 320 x 240 = 76800 clocks = 1.536 ms
// game_state is driven directly (no game_fsm), so any order can be tested
// State: START 0, PLAY 1, TIMEUP 2, MELTDOWN 3
// Score digit slots: y 148-169, x 192-207 (hundreds), 212-227 (tens), 232-247 (ones)
// Digit pixels are BROWN (010000) or CREAM (111110)

module screen_renderer_tb();

    parameter CLOCK_PERIOD = 20;

    // Inputs to the screen renderer
    reg CLOCK_50;
    reg resetn;
    reg [1:0] game_state;
    reg [11:0] score;

    // Outputs sent to the VGA adapter
    wire [8:0] VGA_x;
    wire [7:0] VGA_y;
    wire [5:0] VGA_color;
    wire VGA_write;

    // Generate the 50 MHz clock
    initial begin
        CLOCK_50 = 1'b0;
    end

    always begin
        #(CLOCK_PERIOD / 2);
        CLOCK_50 = ~CLOCK_50;
    end

    initial begin

        // Reset on the title screen
        resetn = 1'b0;
        game_state = 2'd0;
        score = 12'h000;

        #100;
        resetn = 1'b1;

        // TEST 1: Title screen
        // Sweeps the whole screen once from start_memory
        // expect VGA_write high, x 0-319 then y +1, until (319, 239)
        // expect no digits drawn (title has no score)
        #1600000;
        // expect VGA_write low (sweep done, nothing redrawn)

        // TEST 2: Game starts
        // Kitchen renderers own the screen
        game_state = 2'd1;
        #2000;
        // expect VGA_write stays low

        // TEST 3: Time up with score 123
        // Sweeps the whole screen from timeup_memory
        // expect digits 1, 2, 3 in the three slots on row 148-169
        score = 12'h123;
        game_state = 2'd2;
        #1600000;
        // expect VGA_write low after (319, 239)

        // TEST 4: Score changes on the same screen
        // Screen is already shown, so no redraw
        score = 12'h456;
        #2000;
        // expect VGA_write stays low

        // TEST 5: Meltdown in the middle of a sweep
        // Back to PLAY, then TIMEUP, then switch to MELTDOWN halfway
        game_state = 2'd1;
        #100;
        score = 12'h070;
        game_state = 2'd2;
        #700000;
        // expect sweep about halfway down (y ~ 110)
        game_state = 2'd3;
        // expect sweep restarts at (0, 0) from meltdown_memory
        // expect digits 0, 7, 0
        #1600000;
        // expect VGA_write low after (319, 239)

        // TEST 6: Game starts in the middle of a sweep
        // Writing must stop at once
        resetn = 1'b0;
        game_state = 2'd0;
        #100;
        resetn = 1'b1;
        #500000;
        // expect title sweep in progress
        game_state = 2'd1;
        #2000;
        // expect VGA_write low one clock after game_state = 1

        // TEST 7: Leaving PLAY redraws the same screen again
        // shown_valid was cleared during PLAY
        game_state = 2'd0;
        #1600000;
        // expect a full title sweep again

        $stop;
    end

    // Instantiate the screen renderer
    screen_renderer U1 (
        .CLOCK_50(CLOCK_50),
        .resetn(resetn),
        .game_state(game_state),
        .score(score),
        .VGA_x(VGA_x),
        .VGA_y(VGA_y),
        .VGA_color(VGA_color),
        .VGA_write(VGA_write)
    );

endmodule
