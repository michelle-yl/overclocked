`timescale 1ns / 1ps

// Testbench for game FSM (game_fsm.v, module gamefsm)
// State: START 0, PLAY 1, TIMEUP 2, MELTDOWN 3
// playing = 1 only in PLAY
// start   = 1 only in START while interact is high (one-clock pulse from top)
// TIMEUP and MELTDOWN are end screens: only reset leaves them

module game_fsm_tb();

    parameter CLOCK_PERIOD = 20;

    // Inputs to game FSM
    reg CLOCK_50;
    reg resetn;
    reg interact;
    reg timeup;
    reg meltdown;

    // Outputs from game FSM
    wire [1:0] state;
    wire playing;
    wire start;

    // Generate the 50 MHz FPGA clock
    initial begin
        CLOCK_50 = 1'b0;
    end

    always begin
        #(CLOCK_PERIOD / 2);
        CLOCK_50 = ~CLOCK_50;
    end

    // Press space once (one clock pulse)
    task press;
        begin
            @(posedge CLOCK_50) interact <= 1'b1;
            @(posedge CLOCK_50) interact <= 1'b0;
            @(posedge CLOCK_50);
        end
    endtask

    // Pulse timeup for one clock
    task end_time;
        begin
            @(posedge CLOCK_50) timeup <= 1'b1;
            @(posedge CLOCK_50) timeup <= 1'b0;
            @(posedge CLOCK_50);
        end
    endtask

    // Pulse meltdown for one clock
    task end_heat;
        begin
            @(posedge CLOCK_50) meltdown <= 1'b1;
            @(posedge CLOCK_50) meltdown <= 1'b0;
            @(posedge CLOCK_50);
        end
    endtask

    // Reset for one clock
    task reset;
        begin
            @(posedge CLOCK_50) resetn <= 1'b0;
            @(posedge CLOCK_50) resetn <= 1'b1;
            @(posedge CLOCK_50);
        end
    endtask

    initial begin

        // Reset
        resetn = 1'b0;
        interact = 1'b0;
        timeup = 1'b0;
        meltdown = 1'b0;
        #100;
        resetn = 1'b1;
        #100;
        // expect state 0 (START), playing 0, start 0

        // Timeup and meltdown on the title screen are ignored
        end_time;
        end_heat;
        // expect still state 0

        // Press space on the title screen
        press;
        // expect start high for the clock interact is high
        // expect state 1 (PLAY), playing 1

        // Space while playing does nothing to the FSM
        press;
        // expect still state 1, start stays 0

        // Time runs out
        end_time;
        // expect state 2 (TIMEUP), playing 0

        // Stuck on the time-up screen
        press;
        end_heat;
        // expect still state 2, start 0

        // Back to the title, play, then overheat
        reset;
        // expect state 0
        press;
        // expect state 1
        end_heat;
        // expect state 3 (MELTDOWN), playing 0

        // Stuck on the meltdown screen
        press;
        end_time;
        // expect still state 3

        // Timeup and meltdown in the same clock: timeup wins
        reset;
        press;
        @(posedge CLOCK_50) begin
            timeup <= 1'b1;
            meltdown <= 1'b1;
        end
        @(posedge CLOCK_50) begin
            timeup <= 1'b0;
            meltdown <= 1'b0;
        end
        @(posedge CLOCK_50);
        // expect state 2 (TIMEUP)

        // Reset while playing
        reset;
        press;
        // expect state 1
        reset;
        // expect state 0, playing 0

        #100;
        $stop;
    end

    gamefsm DUT (
        .clk(CLOCK_50),
        .resetn(resetn),
        .interact(interact),
        .timeup(timeup),
        .meltdown(meltdown),
        .state(state),
        .playing(playing),
        .start(start)
    );

endmodule
