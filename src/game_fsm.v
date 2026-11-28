module gamefsm(clk, resetn, interact, timeup, meltdown, state, playing, start);
input clk, resetn, interact, timeup, meltdown;
output reg [1:0] state;
output playing, start;

parameter START = 2'd0, PLAY = 2'd1, TIMEUP = 2'd2, MELTDOWN = 2'd3;


assign playing = (state == PLAY);
assign start = (state == START) & interact;

always @(posedge clk)
begin
    if (!resetn)
        state <= START;
    else
    begin
        case (state)
        START:  if (interact)       state <= PLAY;
        PLAY:   if (timeup)         state <= TIMEUP;
                else if (meltdown)  state <= MELTDOWN;
        endcase
    end
end
endmodule