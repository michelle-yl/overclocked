
module order_display(
    input wire CLOCK_50,
    input wire resetn,
    input wire enable,
    input wire [1:0] order_id,
    input wire [2:0] required_ingredients,

    output reg [8:0] VGA_x, //position of pixel
    output reg [7:0] VGA_y,
    output reg [5:0] VGA_color, //color of pixel 6-bit
    output reg VGA_write //whether to write pixel into memory 
);

    // Three ingredient boxes, each 16x16 pixels
    // Total pixels = 3 * 256 = 768 for three boxes 
    reg [9:0] pixel_count; // counts 0 to 767 pixels, bits are divided into three sections Box, row, column

    // Remember which order was last displayed
    reg [1:0] displayed_order;

    // Indicates whether the order is currently being drawn
    reg drawing;

    // NEW: Remember whether drawing was previously allowed
    // This helps detect when the chef finishes drawing
    reg previous_enable;

    // Identify the ingredient box and pixel position
    wire [1:0] ingredient;
    wire [3:0] column;
    wire [3:0] row;

    assign ingredient = pixel_count[9:8];
    assign row = pixel_count[7:4];
    assign column = pixel_count[3:0];

    // Control when the order display needs to be drawn
    always @(posedge CLOCK_50) begin
        if (!resetn) begin
            pixel_count <= 0;
            displayed_order <= 0;
            drawing <= 1;
            previous_enable <= 0;
        end
        else begin
            // Remember whether drawing is currently allowed
            previous_enable <= enable;

            // Redraw when a new burger order appears
            if (order_id != displayed_order) begin //if order changes the module restarts drawing at pixel 0 to display new recipe
                displayed_order <= order_id;
                pixel_count <= 0;
                drawing <= 1;
            end

            // Redraw after the chef finishes using VGA //for when chef renderer is restoring background pizels which could erase order graphics
            else if (enable && !previous_enable) begin //detects when VGA drawing is avaiable again and redraws boxes 
                pixel_count <= 0; //starts at pixel 0 
                drawing <= 1; //draws 
            end

            // Draw the order one pixel at a time
            else if (drawing && enable) begin //module is allowed to draw 
                if (pixel_count == 10'd767) begin //counter increases till all pixels are processed 
                    pixel_count <= 0;
                    drawing <= 0;
                end
                else begin
                    pixel_count <= pixel_count + 1'b1; //increase pixels
                end
            end
        end
    end

    // NEW: Order icons
    // Icon pictures, 16x16 each, made by tools/convert_order.py.
    // Address = {not_needed, ingredient, row, col}:
    // the first half is the full-colour icons, the second half is grey
    // icons for ingredients the order doesn't need.
    // The wall behind each icon is baked in, so no mask is needed.
    (* ram_init_file = "assets/order_sprite.mif" *)
    reg [5:0] order_memory [0:2047];

    // Is the ingredient in the current box part of the order?
    // (ingredient 3 never happens, pixel_count stops at 767)
    wire needed = (ingredient == 2'd0) ? required_ingredients[0] : //bun
                  (ingredient == 2'd1) ? required_ingredients[1] : //meat
                  (ingredient == 2'd2) ? required_ingredients[2] : //lettuce
                  1'b0;

    // pixel_count is already {ingredient, row, column}
    wire [10:0] order_address = {~needed, pixel_count};

    // Calculate the position of each pixel
    // Boxes sit on the wall between the fridge and the stove, 24 pixels apart:
    // bun at x = 128, meat at x = 152, lettuce at x = 176, all at y = 10
    wire [8:0] next_x = (ingredient == 2'd0) ? 9'd128 + {5'b00000, column} :
                        (ingredient == 2'd1) ? 9'd152 + {5'b00000, column} :
                                               9'd176 + {5'b00000, column};
    wire [7:0] next_y = 8'd10 + {4'b0000, row}; //y = 10 + current row number

    // Only send pixels when the chef isn't using VGA
    // Also wait until the displayed order matches the current order
    wire next_write = drawing && enable && resetn &&
                      (order_id == displayed_order);

    // The icon memory returns its colour on the next clock cycle.
    // Colour, x, y, and write all line up.
    always @(posedge CLOCK_50) begin
        VGA_color <= order_memory[order_address]; // receives icon colour
        VGA_x <= next_x;
        VGA_y <= next_y;
        VGA_write <= next_write && resetn;
    end

endmodule

/*

- order currently shows on start screen, changes when play, should be fixed
- start and end screens

*/