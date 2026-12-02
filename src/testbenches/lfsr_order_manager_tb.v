
`timescale 1ns/1ps

module lfsr_order_manager_tb;

    reg CLOCK_50 = 0;
    reg resetn = 0;
    reg new_order = 0;

    wire [15:0] q;
    wire [1:0] order_id;
    wire [2:0] required_ingredients;

    reg [15:0] previous_q;
    reg [1:0] previous_order;
    reg [1:0] expected_order;

    integer errors = 0;
    integer i;

    // Generate a 50 MHz clock (20 ns period).
    always #10 CLOCK_50 = ~CLOCK_50;

    // 16-bit LFSR generates pseudorandom numbers.
    lfsr16b rng (
        .clk(CLOCK_50),
        .q(q)
    );

    // Order manager uses the lowest 2 LFSR bits.
    order_manager orders (
        .CLOCK_50(CLOCK_50),
        .resetn(resetn),
        .correct_order(new_order),
        .randorder(q[1:0]),
        .order_id(order_id),
        .required_ingredients(required_ingredients)
    );

    // Check that each order produces the correct recipe.
    task check_recipe;
        begin
            case (order_id)
                2'd0: if (required_ingredients !== 3'b111)
                    errors = errors + 1;

                2'd1: if (required_ingredients !== 3'b101)
                    errors = errors + 1;

                2'd2: if (required_ingredients !== 3'b011)
                    errors = errors + 1;

                2'd3: if (required_ingredients !== 3'b110)
                    errors = errors + 1;

                default: errors = errors + 1;
            endcase
        end
    endtask

    initial begin

        // TEST 1: Verify initial LFSR value.
        #1;
        if (q !== 16'hABCD)
            errors = errors + 1;

        // TEST 2: Verify LFSR changes using XOR feedback.
        repeat (5) begin
            @(negedge CLOCK_50);
            previous_q = q;

            @(posedge CLOCK_50);
            #1;

            if (q !== {previous_q[14:0],
                       previous_q[15] ^ previous_q[13] ^
                       previous_q[12] ^ previous_q[10]})
                errors = errors + 1;
        end

        // TEST 3: Reset and check initial recipe.
        @(posedge CLOCK_50);
        #1;
        check_recipe();

        @(negedge CLOCK_50);
        resetn = 1;
        previous_order = order_id;

        // TEST 4: Order should not change without a request.
        repeat (8) begin
            @(posedge CLOCK_50);
            #1;

            if (order_id !== previous_order)
                errors = errors + 1;
        end

        $display("Order stays constant: %b", order_id);

        // TEST 5: Generate four new orders.
        for (i = 0; i < 4; i = i + 1) begin

            @(negedge CLOCK_50);
            expected_order = q[1:0];
            new_order = 1;

            @(posedge CLOCK_50);
            #1;

            // Check the new order was captured.
            if (order_id !== expected_order)
                errors = errors + 1;

            // Check the correct ingredients were selected.
            check_recipe();

            $display("Order %0d: ID=%b Ingredients=%b",
                     i+1, order_id, required_ingredients);

            @(negedge CLOCK_50);
            new_order = 0;
            previous_order = order_id;

            // Verify the selected recipe remains stored.
            repeat (5) begin
                @(posedge CLOCK_50);
                #1;

                if (order_id !== previous_order)
                    errors = errors + 1;
            end
        end

        // Final test results.
        if (errors == 0)
            $display("PASS: All tests passed!");
        else
            $display("FAIL: %0d checks failed", errors);

        $stop;
    end

endmodule
