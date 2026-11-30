
// Title and game-over screens


module screen_renderer (
    input wire CLOCK_50,
    input wire resetn,

    input wire [1:0] game_state,   // game_fsm: START, PLAY, TIMEUP, MELTDOWN
    input wire [11:0] score,       // BCD {hundreds, tens, ones}

    output wire [8:0] VGA_x,
    output wire [7:0] VGA_y,
    output wire [5:0] VGA_color,
    output wire VGA_write
);

    // Same codes as game_fsm.v
    parameter START = 2'd0, PLAY = 2'd1, TIMEUP = 2'd2, MELTDOWN = 2'd3;

    // Score digit slots. matching tools/build_screens.py 
    parameter SLOT_Y  = 8'd148;    // top row of all three slots
    parameter SLOT0_X = 9'd192;    // hundreds
    parameter SLOT1_X = 9'd212;    // tens
    parameter SLOT2_X = 9'd232;    // ones
    parameter DIGIT_W = 5'd16;
    parameter DIGIT_H = 5'd22;

    // Colours (6-bit RRGGBB)
    parameter CREAM = 6'b111110;   // background
    parameter BROWN = 6'b010000;   // "SCORE:" text colour (dark brown)

    // ---------------- Memories ----------------

    (* ram_init_file = "assets/screen_start.mif" *)
    reg [5:0] start_memory [0:76799];

    (* ram_init_file = "assets/screen_timeup.mif" *)
    reg [5:0] timeup_memory [0:76799];

    (* ram_init_file = "assets/screen_meltdown.mif" *)
    reg [5:0] meltdown_memory [0:76799];

    (* ram_init_file = "assets/score_digits.mif" *)
    reg digit_memory [0:5119];

    // ---------------- which screen ----------------

    reg [1:0] shown;       // screen in video memory 
    reg shown_valid;       // 0 after reset and during play: draw on next screen state
    reg sweeping;          // sweeping the screen now

    // Sweep position
    reg [8:0] sx;
    reg [7:0] sy;

    always @(posedge CLOCK_50) begin
        if (!resetn) begin
            shown <= START;
            shown_valid <= 0;
            sweeping <= 0;
            sx <= 0;
            sy <= 0;
        end
        else if (game_state == PLAY) begin
            // Kitchen renderers own the screen
            sweeping <= 0;
            shown_valid <= 0;
        end
        else if (!shown_valid || shown != game_state) begin
            // New screen, start from the top-left
            shown <= game_state;
            shown_valid <= 1;
            sweeping <= 1;
            sx <= 0;
            sy <= 0;
        end
        else if (sweeping) begin
            if (sx == 9'd319) begin
                sx <= 0;
                if (sy == 8'd239)
                    sweeping <= 0;      // whole screen done
                else
                    sy <= sy + 1'b1;
            end
            else begin
                sx <= sx + 1'b1;
            end
        end
    end

    // ---------------- Addresses ----------------

    // y*320 + x, with 320 = 256 + 64
    wire [16:0] screen_address = {sy, 8'b0} + {2'b0, sy, 6'b0} + {8'b0, sx};

    // Which digit slot is this pixel in, and where inside it
    wire in_rows = (sy >= SLOT_Y) && (sy < SLOT_Y + DIGIT_H);
    wire in_slot0 = in_rows && (sx >= SLOT0_X) && (sx < SLOT0_X + DIGIT_W);
    wire in_slot1 = in_rows && (sx >= SLOT1_X) && (sx < SLOT1_X + DIGIT_W);
    wire in_slot2 = in_rows && (sx >= SLOT2_X) && (sx < SLOT2_X + DIGIT_W);

    wire [8:0] slot_x = in_slot0 ? SLOT0_X : in_slot1 ? SLOT1_X : SLOT2_X;
    wire [8:0] digit_col = sx - slot_x;           // 0-15 inside a slot
    wire [7:0] digit_row = sy - SLOT_Y;           // 0-21 inside a slot

    wire [3:0] digit = in_slot0 ? score[11:8] :
                       in_slot1 ? score[7:4] : score[3:0];

    wire [12:0] digit_address = {digit, digit_row[4:0], digit_col[3:0]};

    // Digits only on the game-over screens
    wire in_digit = (shown != START) && (in_slot0 || in_slot1 || in_slot2);

    // ---------------- Read memories (1 clock delay) ----------------

    reg [5:0] start_pixel, timeup_pixel, meltdown_pixel;
    reg digit_pixel;

    always @(posedge CLOCK_50) begin
        start_pixel <= start_memory[screen_address];
        timeup_pixel <= timeup_memory[screen_address];
        meltdown_pixel <= meltdown_memory[screen_address];
        digit_pixel <= digit_memory[digit_address];
    end

    // Position, screen, and slot info delayed one clock to line up with the data
    reg [8:0] x_reg;
    reg [7:0] y_reg;
    reg [1:0] shown_reg;
    reg in_digit_reg;
    reg write_reg;

    always @(posedge CLOCK_50) begin
        if (!resetn) begin
            x_reg <= 0;
            y_reg <= 0;
            shown_reg <= START;
            in_digit_reg <= 0;
            write_reg <= 0;
        end
        else begin
            x_reg <= sx;
            y_reg <= sy;
            shown_reg <= shown;
            in_digit_reg <= in_digit;
            // stop at once if the game starts mid-sweep
            write_reg <= sweeping && (game_state != PLAY);
        end
    end

    // ---------------- Output ----------------

    wire [5:0] screen_pixel = (shown_reg == TIMEUP)   ? timeup_pixel :
                              (shown_reg == MELTDOWN) ? meltdown_pixel :
                                                        start_pixel;

    assign VGA_x = x_reg;
    assign VGA_y = y_reg;
    assign VGA_color = in_digit_reg ? (digit_pixel ? BROWN : CREAM) : screen_pixel;
    assign VGA_write = write_reg;

endmodule
