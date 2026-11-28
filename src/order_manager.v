
module order_manager(
    input wire CLOCK_50,
    input wire resetn,
    input wire correct_order,
    input wire [1:0] randorder,
    output reg [1:0] order_id,
    output reg [2:0] required_ingredients
);

    always @(posedge CLOCK_50) begin
        if (!resetn || correct_order)
            order_id <= randorder;
    end

    // Ingredient bits: [2] lettuce, [1] meat, [0] bun
    always @(*) begin
        case (order_id)
            2'd0: required_ingredients = 3'b111; // Full burger
            2'd1: required_ingredients = 3'b101; // Bun + lettuce
            2'd2: required_ingredients = 3'b011; // Bun + meat
            2'd3: required_ingredients = 3'b110; // Lettuce wrap
            default: required_ingredients = 3'b111;
        endcase
    end

endmodule
