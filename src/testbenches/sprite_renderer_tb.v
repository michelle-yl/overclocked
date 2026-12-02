`timescale 1ns / 1ps

// Testbench for sprite renderer (sprite_renderer.v)
// Tests the new held item, plate, and stove drawing only
// Timing (20 ns clock):
//   CLEAR  = 76800 clocks = 1.536 ms (whole screen)
//   ERASE / DRAW = 1024 clocks = 20.5 us each (32x32 chef)
//   PLATE / STOVE = 256 clocks = 5.1 us each (16x16 picture)
// State: IDLE 0, ERASE 1, DRAW 2, CLEAR 3, PLATE 4, STOVE 5
// Held:  EMPTY 0, BUN 1, LETTUCE 2, RAW 3, COOKED 4, BURNT 5
// Plate: {lettuce, meat, bun}
// Stove: EMPTY 0, COOKING 1, COOKED 2, BURNT 3
// Plate tile at (160, 128), stove picture at (217, 31), both 16x16
// Chef is drawn at (player_x - 8, player_y - 16), 32x32

module sprite_renderer_tb();

    parameter CLOCK_PERIOD = 20;

    // Inputs to the sprite renderer
    reg CLOCK_50;
    reg resetn;
    reg [8:0] player_x;
    reg [7:0] player_y;
    reg [2:0] held;
    reg [2:0] plate;
    reg [1:0] stove_state;

    // Outputs sent to the VGA adapter
    wire [8:0] VGA_x;
    wire [7:0] VGA_y;
    wire [5:0] VGA_color;
    wire VGA_write;
    wire busy;

    // Generate the 50 MHz clock
    initial begin
        CLOCK_50 = 1'b0;
    end

    always begin
        #(CLOCK_PERIOD / 2);
        CLOCK_50 = ~CLOCK_50;
    end

    initial begin

        // Reset with empty hands, empty plate, empty stove
        resetn = 1'b0;
        player_x = 9'd32;
        player_y = 8'd80;
        held = 3'd0;
        plate = 3'b000;
        stove_state = 2'd0;

        #100;
        resetn = 1'b1;

        // Clear the screen, then draw the chef at (24, 64)
        #1600000;
        // expect state 0 (IDLE), busy 0

        // TEST 1: Pick up a bun without moving
        // Held changed, so ERASE then DRAW at the same spot
        held = 3'd1;
        #50000;
        // expect ERASE (1024 writes of the kitchen) then DRAW
        // expect bun colours in the box x 32-47, y 79-94 (offset (8, 15))
        // expect busy high during ERASE/DRAW, low after

        // TEST 2: Swap to lettuce
        held = 3'd2;
        #50000;
        // expect lettuce drawn in the same box

        // TEST 3: Drop the item
        held = 3'd0;
        #50000;
        // expect ERASE removes the item, DRAW shows chef only

        // TEST 4: Move and pick up a raw patty in the same clock
        // Only one ERASE/DRAW pass
        player_x = 9'd64;
        held = 3'd3;
        #50000;
        // expect chef with raw patty at (56, 64)

        // TEST 5: Plate changes while chef is away from it
        // PLATE repaints x 160-175, y 128-143, then DRAW redraws the chef
        plate = 3'b001;
        #30000;
        // expect state 4 (PLATE) for 256 writes, then DRAW at (56, 64)
        // expect plate shows a bun

        // TEST 6: Stove starts cooking
        // STOVE repaints x 217-232, y 31-46, chef not redrawn
        stove_state = 2'd1;
        #10000;
        // expect state 5 (STOVE) for 256 writes, then straight to IDLE

        // TEST 7: Plate and stove change in the same clock
        // Plate first (PLATE then DRAW), then STOVE
        plate = 3'b011;
        stove_state = 2'd2;
        #40000;
        // expect PLATE, DRAW, STOVE, then IDLE
        // expect plate shows bun + meat, stove shows cooked patty

        // TEST 8: Chef stands on the plate
        // Chef box x 152-183, y 112-143 covers the plate tile
        player_x = 9'd160;
        player_y = 8'd128;
        held = 3'd2;
        #50000;
        // expect ERASE restores the old spot, DRAW at (152, 112) with lettuce
        // expect transparent chef pixels show nothing new (write low)

        // TEST 9: Plate changes under the chef
        plate = 3'b111;
        held = 3'd0;
        #80000;
        // expect PLATE paints the full burger under the chef
        // then DRAW puts the chef (still holding lettuce) back on top
        // then ERASE/DRAW again for the empty hands

        // TEST 10: Stove burns and is emptied
        stove_state = 2'd3;
        #10000;
        // expect burnt patty on the stove
        stove_state = 2'd0;
        #10000;
        // expect stove matches the kitchen background again

        // TEST 11: Reset with a full plate and something on the stove
        // CLEAR paints the empty plate/stove, chef drawn,
        // then PLATE and STOVE repaint them
        resetn = 1'b0;
        player_x = 9'd32;
        player_y = 8'd80;
        held = 3'd4;
        plate = 3'b111;
        stove_state = 2'd1;

        #100;
        resetn = 1'b1;

        #1700000;
        // expect CLEAR, DRAW (chef with cooked patty), PLATE, DRAW, STOVE, IDLE

        $stop;

    end

    // Instantiate our sprite renderer
    sprite_renderer U1 (
        .CLOCK_50(CLOCK_50),
        .resetn(resetn),
        .player_x(player_x),
        .player_y(player_y),
        .held(held),
        .plate(plate),
        .stove_state(stove_state),
        .VGA_x(VGA_x),
        .VGA_y(VGA_y),
        .VGA_color(VGA_color),
        .VGA_write(VGA_write),
        .busy(busy)
    );

endmodule
