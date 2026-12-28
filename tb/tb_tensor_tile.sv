`timescale 1ns/1ps
module tb_tensor_tile;
    parameter TILE=4, DATA_W=8, ACC_W=32, K_W=8;
    localparam IDX_W=(TILE > 1) ? $clog2(TILE):1;
    reg clk=0, rst_n=0;
    always #5 clk=~clk;
    reg cmd_valid=0, in_valid=0, out_ready=0;
    reg [K_W-1:0] cmd_k=0;
    reg [TILE*DATA_W-1:0] in_a=0,in_b=0;
    wire cmd_ready,in_ready,out_valid,out_last,done;
    wire [IDX_W-1:0] out_row,out_col;
    wire signed [ACC_W-1:0] out_data;
    wire [31:0] active_cycles,input_wait_cycles,output_wait_cycles;
    tensor_tile #(.TILE(TILE),.DATA_W(DATA_W),.ACC_W(ACC_W),.K_W(K_W)) dut(.*);

    integer fd, n_cases, cases, k, i,j,n,value,checked=0,accepted_beats=0;
    integer total_input_stalls=0,total_output_stalls=0;
    integer mon_cycles=0,mon_in_wait=0,mon_out_wait=0;
    reg mon_active=0, held=0;
    reg [2*IDX_W+ACC_W:0] held_payload;
    reg signed [ACC_W-1:0] expected [0:TILE*TILE-1];
    string vector_file, wave_file;
    reg [31:0] rng = 32'h13579bdf;
    function automatic integer gap_count(input integer modulus);
        begin
            rng = rng ^ (rng << 13);
            rng = rng ^ (rng >> 17);
            rng = rng ^ (rng << 5);
            gap_count = int'(rng % modulus);
        end
    endfunction

    // Protocol monitor independent of the input stimulus.
    always @(posedge clk) begin
        if (!rst_n) begin
            mon_active=0;
            held=0;
            mon_cycles=0;
            mon_in_wait=0;
            mon_out_wait=0;
        end else begin
            if (held && (!out_valid || {out_row,out_col,out_data,out_last} !== held_payload))
                $fatal(1,"Output payload changed under backpressure");
            held=out_valid && !out_ready;
            held_payload={out_row,out_col,out_data,out_last};
            if (cmd_valid && cmd_ready) begin
                if (mon_active) $fatal(1,"Command accepted during active tile");
                mon_active=1;
                mon_cycles=0; mon_in_wait=0; mon_out_wait=0;
            end else if (mon_active) begin
                mon_cycles=mon_cycles+1;
                if (in_ready && !in_valid) mon_in_wait=mon_in_wait+1;
                if (out_valid && !out_ready) mon_out_wait=mon_out_wait+1;
                if (out_valid && out_ready && out_last) mon_active=0;
            end
            if (in_valid && in_ready && !mon_active)
                $fatal(1,"Input accepted outside active tile");
            if (out_valid && !mon_active && !(out_ready && out_last))
                $fatal(1,"Unexpected output outside active tile");
        end
    end

    task automatic launch(input integer depth);
        begin
            cmd_valid=1; cmd_k=depth[K_W-1:0];
            @(posedge clk);
            if (!cmd_ready) $fatal(1,"Command not ready");
            @(negedge clk); cmd_valid=0;
        end
    endtask
    task automatic beat(input reg [TILE*DATA_W-1:0] a,b);
        begin
            in_valid=1; in_a=a; in_b=b;
            @(posedge clk);
            if (!in_ready) $fatal(1,"Input unexpectedly blocked");
            @(negedge clk); in_valid=0;
        end
    endtask
    task automatic reset_dut;
        begin
            rst_n=0; cmd_valid=0; in_valid=0; out_ready=0;
            repeat (2) @(negedge clk);
            rst_n=1;
            @(negedge clk);
            if (!cmd_ready || out_valid || in_ready || done)
                $fatal(1,"Reset failed to return to idle");
        end
    endtask
    task automatic check_output(input integer idx);
        begin
            out_ready=1;
            @(posedge clk);
            while (!out_valid) @(posedge clk);
            if (out_row !== IDX_W'(idx/TILE) || out_col !== IDX_W'(idx%TILE) ||
                out_data !== expected[idx] || out_last !== (idx==TILE*TILE-1))
                $fatal(1,"case=%0d K=%0d idx=%0d row=%0d col=%0d got=%0d expected=%0d last=%b",
                    cases,k,idx,out_row,out_col,out_data,expected[idx],out_last);
            checked=checked+1;
            @(negedge clk); out_ready=0;
        end
    endtask
    reg [TILE*DATA_W-1:0] pack_a,pack_b;
    initial begin
        if (!$value$plusargs("vectors=%s",vector_file)) $fatal(1,"Missing +vectors=<path>");
        if ($value$plusargs("wave=%s",wave_file)) begin
            $dumpfile(wave_file);
            $dumpvars(0,tb_tensor_tile);
        end
        fd=$fopen(vector_file,"r");
        if (!fd) $fatal(1,"Cannot open vectors");
        if ($fscanf(fd,"%d",n_cases)!=1) $fatal(1,"Bad case count");
        reset_dut();
        // Reset while product pipeline has a pending operation.
        launch(3);
        beat({(TILE*DATA_W){1'b1}},{(TILE*DATA_W){1'b1}});
        reset_dut();
        // Reset while a zero-K tile is stalled at its output.
        launch(0);
        repeat(3) @(negedge clk);
        if (!out_valid) $fatal(1,"Expected stalled zero tile");
        reset_dut();

        for(cases=0;cases<n_cases;cases=cases+1) begin
            if ($fscanf(fd,"%d",k)!=1) $fatal(1,"Bad K in case %0d",cases);
            launch(k);
            for(i=0;i<k;i=i+1) begin
                pack_a='0; pack_b='0;
                for(j=0;j<TILE;j=j+1) begin
                    if ($fscanf(fd,"%d",value)!=1) $fatal(1,"Bad A");
                    pack_a[j*DATA_W+:DATA_W]=DATA_W'(value);
                end
                for(j=0;j<TILE;j=j+1) begin
                    if ($fscanf(fd,"%d",value)!=1) $fatal(1,"Bad B");
                    pack_b[j*DATA_W+:DATA_W]=DATA_W'(value);
                end
                // Case 5 (max K) is the uninterrupted throughput benchmark.
                if(cases!=5) repeat(gap_count(4)) @(negedge clk);
                beat(pack_a,pack_b);
                accepted_beats=accepted_beats+1;
            end
            for(n=0;n<TILE*TILE;n=n+1) begin
                if ($fscanf(fd,"%d",value)!=1) $fatal(1,"Bad expected value");
                expected[n]=ACC_W'(value);
            end
            for(n=0;n<TILE*TILE;n=n+1) begin
                if(cases!=5) repeat(gap_count(5)) @(negedge clk);
                check_output(n);
                if(n<TILE*TILE-1 && done) $fatal(1,"Early done");
            end
            if(!done || !cmd_ready || out_valid) $fatal(1,"Invalid completion");
            if(active_cycles != mon_cycles || input_wait_cycles != mon_in_wait ||
                output_wait_cycles != mon_out_wait)
                $fatal(1,"Performance counter mismatch");
            if(active_cycles != k + (k!=0) + TILE*TILE + input_wait_cycles + output_wait_cycles)
                $fatal(1,"Latency accounting mismatch");
            total_input_stalls=total_input_stalls+mon_in_wait;
            total_output_stalls=total_output_stalls+mon_out_wait;
            if(cases==5) begin
                if(input_wait_cycles!=0 || output_wait_cycles!=0)
                    $fatal(1,"Unexpected benchmark stall");
                $display("BENCHMARK tile=%0d data_w=%0d K=%0d MACs=%0d cycles=%0d",
                        TILE,DATA_W,k,TILE*TILE*k,active_cycles);
            end
        end
        if(total_input_stalls==0 || total_output_stalls==0)
            $fatal(1,"Stall coverage not exercised");
        $display("PASS: tiles=%0d output_elements=%0d accepted_beats=%0d input_stalls=%0d output_stalls=%0d reset_cases=2",
            n_cases,checked,accepted_beats,total_input_stalls,total_output_stalls);
        $fclose(fd);
        $finish;
    end
    initial begin
        #10000000;
        $fatal(1,"Watchdog timeout");
    end
endmodule
