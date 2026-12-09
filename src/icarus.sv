module bench;
  localparam integer ROWS = 65536;
  logic [127:0] cases [0:ROWS-1];
  logic [281:0] revenu;
  logic signed [127:0] deduction, tax_year;
  logic [407:0] result;
  logic fatal;
  catala_CalculRevenuQuotiente dut (
    .in_revenu(revenu),
    .in_deduction(deduction),
    .in_annee_revenus(tax_year),
    .out_revenu_quotiente(result),
    .fatal(fatal)
  );

  integer file, limit, done_rows, request, nbytes, i;
  logic [127:0] row;
  logic [20:0] category;
  logic [62:0] hash;

  function automatic logic [62:0] mix(input logic [62:0] h, v);
    mix = h * 63'd65521 + v;
  endfunction

  initial begin
    limit = 10000000;
    if ($value$plusargs("rows=%d", limit)) begin end
    file = $fopen("../cases.bin", "rb");
    if (!file) $fatal(1, "could not open input");
    hash = 63'd17;
    done_rows = 0;
    while (done_rows < limit) begin
      request = limit - done_rows < ROWS ? limit - done_rows : ROWS;
      nbytes = $fread(cases, file, 0, request);
      if (nbytes != 16 * request)
        $fatal(1, "short dataset read: got %0d expected %0d", nbytes, 16 * request);
      for (i = 0; i < request; i = i + 1) begin
        row = cases[i];
        category = {row[11:8], 17'b0};
        if (row[15:8] == 1) category[6:5] = row[1:0];
        revenu = '0;
        revenu[31:0] = row[127:96];
        revenu[130] = row[24];
        revenu[260] = row[16];
        if (row[16]) revenu[147:132] = row[47:32];
        revenu[281:261] = category;
        deduction = {96'b0, row[95:64]};
        tax_year = {112'b0, row[63:48]};
        #1;
        if (fatal !== 1'b0) $fatal(1, "unexpected fatal at %0d", done_rows+i);
        hash = mix(mix(mix(mix(hash, result[62:0]), result[191:129]),
                       result[319:257]),{42'b0,result[407:387]});
      end
      done_rows = done_rows + request;
    end
    $fclose(file);
    $display("rows=%0d checksum=%016h", done_rows, hash);
    $finish;
  end
endmodule
