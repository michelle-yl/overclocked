
module sprite_renderer (
    input wire CLOCK_50,
    input wire resetn,

    // Current position of the chef, provided by Michelle's code
    input wire [8:0] player_x,
    input wire [7:0] player_y,

    // NEW: Item display - what the chef is holding (defs.vh H_ codes)
    // Drawn on top of the chef, in front of its body
    input wire [2:0] held,

    // NEW: Plate and stove
    // What is on the assembly plate ({lettuce, meat, bun}) and the stove state
    // Both are drawn here so the chef always ends up on top of them
    input wire [2:0] plate,
    input wire [1:0] stove_state,

    // Pixel information sent to the VGA adapter
    output wire [8:0] VGA_x, // x of individual pixel being updated
    output wire [7:0] VGA_y,
    output wire [5:0] VGA_color, // 6-bit color for that pixel
    output wire VGA_write, // enable if 1 write pixel if 0 dont

    // NEW: Milestone 2 - Tell order display when chef is busy
    output wire busy
);

    // The chef image is 32x32 pixels
    parameter SPRITE_SIZE = 32;

    // States for drawing and erasing the chef
    parameter IDLE = 3'd0;
    parameter ERASE = 3'd1;
    parameter DRAW = 3'd2;
    parameter CLEAR = 3'd3; // repaint the whole background after reset
    parameter PLATE = 3'd4; // NEW: repaint the plate tile, then redraw the chef
    parameter STOVE = 3'd5; // NEW: repaint the patty on the stove

    reg [2:0] state;

    // NEW: Plate and stove
    // Top-left corners on screen of the two 16x16 pictures
    parameter PLATE_X = 10'd160; // plate tile (10, 8), must match tools/convert_plate.py
    parameter PLATE_Y = 9'd128;
    parameter STOVE_X = 10'd217; // centred on the front-left burner, must match tools/convert_patty.py
    parameter STOVE_Y = 9'd31;

    // The chef sprite is 32x32 (2x2 tiles), but the game logic treats the
    // chef as one 16x16 tile whose top-left corner is (player_x, player_y).
    // Draw the sprite 8 px left and 16 px up so it is centred on that tile
    // with its feet on it. Smallest inputs are x 16, y 64, so never negative.
    wire [8:0] draw_x = player_x - 9'd8;
    wire [7:0] draw_y = player_y - 8'd16;

    // Tracks which pixel of the 32x32 image we are drawing
    // Out of 1024 pixels, 10 bits can keep track
    reg [9:0] pixel_count;

    // Stores the previous position of the chef
    reg [8:0] old_x;
    reg [7:0] old_y;

    // Stores the position we are currently drawing
    reg [8:0] target_x;
    reg [7:0] target_y;

    // NEW: Item display
    // Held item already on screen, and the one being drawn now.
    // target_held is copied once per draw, so a pickup in the
    // middle of a draw can't tear the item.
    reg [2:0] old_held;
    reg [2:0] target_held;

    // NEW: Plate and stove
    // Plate contents and stove state currently on screen.
    // Erasing and clearing use these, so they restore what is shown.
    reg [2:0] shown_plate;
    reg [1:0] shown_stove;

    // Tells us whether the chef has already been drawn
    reg sprite_drawn;

    // Screen position while clearing the whole background
    reg [8:0] clear_x;
    reg [7:0] clear_y;

    // Memories containing the chef image and transparency
    (* ram_init_file = "assets/chef_sprite.mif" *)
    reg [5:0] sprite_memory [0:1023];

    (* ram_init_file = "assets/chef_mask.mif" *)
    reg mask_memory [0:1023];

    // Copy of the kitchen image, used to erase the old sprite
    (* ram_init_file = "assets/kitchen_background.mif" *)
    reg [5:0] background_memory [0:76799];

    // NEW: Item display
    // Held item images, 8 slots of 16x16, one per held code.
    // Slot 0 (empty hands) and the unused slots 6-7 are fully transparent.
    (* ram_init_file = "assets/held_sprite.mif" *)
    reg [5:0] held_memory [0:2047];

    (* ram_init_file = "assets/held_mask.mif" *)
    reg held_mask_memory [0:2047];

    // NEW: Plate and stove
    // Plate images, 8 slots of 16x16, one per plate value.
    // Patty images, 4 slots of 16x16, one per stove state.
    // Each slot has the kitchen art behind it baked in, so no mask is needed
    // and slot 0 (empty) matches the kitchen background exactly.
    (* ram_init_file = "assets/plate_sprite.mif" *)
    reg [5:0] plate_memory [0:2047];

    (* ram_init_file = "assets/patty_sprite.mif" *)
    reg [5:0] patty_memory [0:1023];

    reg [5:0] sprite_pixel;
    reg mask_pixel; // whether pixel needs to be transparent or not
    reg [5:0] background_pixel;

    // NEW: Item display
    reg [5:0] held_pixel; // colour of the held item at this pixel
    reg held_mask_pixel; // 1 if the held item covers this pixel
    reg in_held_reg; // pixel is inside the held item's 16x16 box

    // NEW: Plate and stove
    reg [5:0] plate_pixel; // plate colour at this pixel
    reg [5:0] patty_pixel; // stove colour at this pixel
    reg in_plate_reg; // pixel is inside the plate tile
    reg in_stove_reg; // pixel is inside the patty picture

    // NEW: Item display
    // Position of the current pixel inside the 32x32 chef image
    wire [4:0] sprite_col = pixel_count[4:0];
    wire [4:0] sprite_row = pixel_count[9:5];

    // The 16x16 held item sits at offset (8, 15) inside the chef image:
    // centred left to right, held in front of the chef's body
    wire in_held = (sprite_col >= 5'd8)  && (sprite_col < 5'd24) &&
                   (sprite_row >= 5'd15) && (sprite_row < 5'd31);

    // Position inside the held item (only the low 4 bits are used)
    wire [4:0] held_col = sprite_col - 5'd8;
    wire [4:0] held_row = sprite_row - 5'd15;

    // Address = {held, row, col} = held * 256 + row * 16 + col,
    // same layout as tools/convert_held.py
    wire [10:0] held_address = {target_held, held_row[3:0], held_col[3:0]};

    // Choose whether to use the old position or new position
    wire [8:0] base_x;
    wire [7:0] base_y;

    // If erase then old is true, else use target position
    assign base_x = (state == ERASE) ? old_x : target_x;
    assign base_y = (state == ERASE) ? old_y : target_y;

    // Calculate the location of the current pixel on the screen
    wire [9:0] current_x;
    wire [8:0] current_y;

    // While clearing, sweep every pixel of the screen instead
    // NEW: Plate and stove - sweep the 16x16 picture
    // (pixel_count 0-255: low 4 bits = column, next 4 bits = row)
    assign current_x = (state == CLEAR) ? {1'b0, clear_x} :
                       (state == PLATE) ? PLATE_X + {6'b0, pixel_count[3:0]} :
                       (state == STOVE) ? STOVE_X + {6'b0, pixel_count[3:0]} :
                       {1'b0, base_x} + {5'b0, pixel_count[4:0]};

    assign current_y = (state == CLEAR) ? {1'b0, clear_y} :
                       (state == PLATE) ? PLATE_Y + {5'b0, pixel_count[7:4]} :
                       (state == STOVE) ? STOVE_Y + {5'b0, pixel_count[7:4]} :
                       {1'b0, base_y} + {4'b0, pixel_count[9:5]};

    // NEW: Plate and stove
    // Is the current pixel inside the plate tile or the patty picture?
    wire in_plate = (current_x >= PLATE_X) && (current_x < PLATE_X + 16) &&
                    (current_y >= PLATE_Y) && (current_y < PLATE_Y + 16);
    wire in_stove = (current_x >= STOVE_X) && (current_x < STOVE_X + 16) &&
                    (current_y >= STOVE_Y) && (current_y < STOVE_Y + 16);

    // Position inside each picture (only the low 4 bits are used)
    wire [9:0] plate_col = current_x - PLATE_X;
    wire [8:0] plate_row = current_y - PLATE_Y;
    wire [9:0] stove_col = current_x - STOVE_X;
    wire [8:0] stove_row = current_y - STOVE_Y;

    // Address = {value, row, col} = value * 256 + row * 16 + col,
    // same layout as tools/convert_plate.py and tools/convert_patty.py
    wire [10:0] plate_address = {shown_plate, plate_row[3:0], plate_col[3:0]};
    wire [9:0] patty_address = {shown_stove, stove_row[3:0], stove_col[3:0]};

    // Check that the pixel is inside the 320x240 screen
    wire pixel_on_screen;

    // Is pixel within bounds?
    assign pixel_on_screen = (current_x < 320) &&
                             (current_y < 240);

    // Convert the screen position into a background memory address
    wire [16:0] background_address;

    // To find memory address, current_y * 320 skips all previous rows
    // and moves to the correct column in the current row
    // If off screen, address = 0
    assign background_address = pixel_on_screen ?
                                (current_y * 320 + current_x) :
                                17'd0;

    // Read the colour and transparency values from memory
    // These memories return their data on the next clock cycle
    always @(posedge CLOCK_50) begin
        sprite_pixel <= sprite_memory[pixel_count]; // receives chef color for current pixel
        mask_pixel <= mask_memory[pixel_count]; // receives whether pixel is visible or not
        background_pixel <= background_memory[background_address]; // receives kitchen background at that pixel

        // NEW: Item display
        held_pixel <= held_memory[held_address]; // receives held item colour
        held_mask_pixel <= held_mask_memory[held_address]; // receives whether held item is visible
        in_held_reg <= in_held; // delayed one clock to line up with the memory data

        // NEW: Plate and stove
        plate_pixel <= plate_memory[plate_address]; // receives plate colour
        patty_pixel <= patty_memory[patty_address]; // receives stove colour
        in_plate_reg <= in_plate; // delayed one clock to line up with the memory data
        in_stove_reg <= in_stove;
    end

    // NEW: Plate and stove
    // What the screen looks like without the chef:
    // the plate or stove picture where they are, the kitchen everywhere else
    wire [5:0] scene_pixel = in_plate_reg ? plate_pixel :
                             in_stove_reg ? patty_pixel : background_pixel;

    // Pixel coordinates being sent to VGA adapter
    reg [8:0] pixel_x_reg;
    reg [7:0] pixel_y_reg;

    reg pixel_valid_reg; // onscreen?
    reg drawing_reg; // drawing or erase?

    always @(posedge CLOCK_50) begin
        if (!resetn) begin
            pixel_x_reg <= 0;
            pixel_y_reg <= 0;
            pixel_valid_reg <= 0;
            drawing_reg <= 0;
        end
        else begin
            pixel_x_reg <= current_x[8:0]; // stores current pixel coordinates
            pixel_y_reg <= current_y[7:0];

            // Only output pixels while drawing, erasing, clearing,
            // or repainting the plate or stove (every state except IDLE)
            pixel_valid_reg <= (state != IDLE) && pixel_on_screen;

            drawing_reg <= (state == DRAW);
        end
    end

    // Send the correct pixel data to the VGA adapter
    assign VGA_x = pixel_x_reg;
    assign VGA_y = pixel_y_reg;

    // NEW: Item display
    // The held item covers the chef wherever its mask is 1
    wire show_held = in_held_reg && held_mask_pixel;

    // When drawing, use the held item colour if it covers this pixel,
    // otherwise the chef colour
    // When erasing, clearing, or repainting, restore the scene colour
    // (kitchen, plate, or stove)
    assign VGA_color = !drawing_reg ? scene_pixel :
                       show_held ? held_pixel : sprite_pixel;

    // Transparent chef pixels should not overwrite the background
    // If the chef mask or the held item mask is 1, draw the pixel
    // In erase or clear mode, restore background pixels
    assign VGA_write = pixel_valid_reg &&
                       (!drawing_reg || mask_pixel || show_held);

    // NEW: Milestone 2
    // The order display must wait while the chef is drawing or erasing
    // Include pixel_valid_reg because the memory has a one-clock delay
    assign busy = (state != IDLE) || pixel_valid_reg;

    // Control when to draw and erase the chef
    always @(posedge CLOCK_50) begin
        if (!resetn) begin
            state <= CLEAR; // repaint the background first
            pixel_count <= 0;
            clear_x <= 0;
            clear_y <= 0;

            old_x <= 0;
            old_y <= 0;
            target_x <= 0;
            target_y <= 0;

            old_held <= 0;
            target_held <= 0;

            // Plate empty and stove empty after reset, same as the kitchen image
            shown_plate <= 0;
            shown_stove <= 0;

            sprite_drawn <= 0;
        end
        else begin

            if (state == IDLE) begin
                pixel_count <= 0; // which pixel we are drawing

                // First time: draw the chef at its starting position
                if (!sprite_drawn) begin // no sprites have been drawn yet
                    target_x <= draw_x; // chef coordinates into renderer
                    target_y <= draw_y;
                    target_held <= held;
                    state <= DRAW; // changes state
                end

                // NEW: Plate and stove
                // If the plate changes, repaint it. The chef may be standing
                // over it, so PLATE goes on to DRAW to put the chef back on top.
                else if (plate != shown_plate) begin
                    shown_plate <= plate;
                    state <= PLATE;
                end

                // If the stove changes, repaint the patty
                // The chef can't reach the stove picture, so no redraw needed
                else if (stove_state != shown_stove) begin
                    shown_stove <= stove_state;
                    state <= STOVE;
                end

                // If position or held item changes, erase the old chef first
                // Erasing also removes an item that was dropped
                else if (draw_x != old_x || draw_y != old_y ||
                         held != old_held) begin
                    // If x or y is different, chef has moved
                    // If held is different, chef picked up or put down an item
                    target_x <= draw_x;
                    target_y <= draw_y;
                    target_held <= held;
                    state <= ERASE; // change state
                end
            end

            else if (state == ERASE) begin
                if (pixel_count == 1023) begin
                    pixel_count <= 0; // counter resets and enters DRAW state
                    state <= DRAW;
                end
                else begin
                    pixel_count <= pixel_count + 1'b1;
                    // Adds to pixel counter to process all pixels
                end
            end

            else if (state == DRAW) begin
                if (pixel_count == 1023) begin
                    pixel_count <= 0; // reset counter

                    // Remember the chef's new position
                    old_x <= target_x;
                    old_y <= target_y;
                    old_held <= target_held; // remember the item now on screen
                    sprite_drawn <= 1; // record that a chef was drawn

                    state <= IDLE; // change state
                end
                else begin
                    pixel_count <= pixel_count + 1'b1;
                    // Add to counter
                end
            end

            // NEW: Plate and stove
            // Repaint the 16x16 plate tile, then redraw the chef in place
            // (target_x, target_y, and target_held still hold where it is)
            else if (state == PLATE) begin
                if (pixel_count == 255) begin
                    pixel_count <= 0;
                    state <= DRAW;
                end
                else begin
                    pixel_count <= pixel_count + 1'b1;
                end
            end

            // Repaint the 16x16 patty on the stove
            else if (state == STOVE) begin
                if (pixel_count == 255) begin
                    pixel_count <= 0;
                    state <= IDLE;
                end
                else begin
                    pixel_count <= pixel_count + 1'b1;
                end
            end

            // Repaint every pixel of the scene, row by row
            else if (state == CLEAR) begin
                if (clear_x == 9'd319) begin
                    clear_x <= 0;

                    if (clear_y == 8'd239)
                        state <= IDLE; // done; IDLE then draws the chef
                    else
                        clear_y <= clear_y + 1'b1;
                end
                else begin
                    clear_x <= clear_x + 1'b1;
                end
            end
        end
    end

endmodule
