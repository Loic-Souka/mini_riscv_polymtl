library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
library work;
use work.riscv_pkg.all;

entity riscv_core is
    port (
        i_rstn       : in std_logic;
        i_clk        : in std_logic;
        o_imem_en    : out std_logic;
        o_imem_addr  : out std_logic_vector(8 downto 0);
        i_imem_read  : in std_logic_vector(31 downto 0);
        o_dmem_en    : out std_logic;
        o_dmem_we    : out std_logic;
        o_dmem_addr  : out std_logic_vector(8 downto 0);
        i_dmem_read  : in std_logic_vector(31 downto 0);
        o_dmem_write : out std_logic_vector(31 downto 0);
        -- DFT
        i_scan_en    : in std_logic;
        i_test_mode  : in std_logic;
        i_tdi        : in std_logic;
        o_tdo        : out std_logic
    );
end entity riscv_core;

architecture beh of riscv_core is

 ---------------------------------------------------------------------------
 -- OPCODE CONSTANTS
 ---------------------------------------------------------------------------
    constant C_OP_LUI  : std_logic_vector(6 downto 0) := "0110111";
    constant C_OP_JAL  : std_logic_vector(6 downto 0) := "1101111";
    constant C_OP_JALR : std_logic_vector(6 downto 0) := "1100111";
    constant C_OP_BR   : std_logic_vector(6 downto 0) := "1100011";
    constant C_OP_LW   : std_logic_vector(6 downto 0) := "0000011";
    constant C_OP_SW   : std_logic_vector(6 downto 0) := "0100011";
    constant C_OP_IMM  : std_logic_vector(6 downto 0) := "0010011";
    constant C_OP_R    : std_logic_vector(6 downto 0) := "0110011";
    constant C_OP_ESWP : std_logic_vector(6 downto 0) := "1010101";

 ---------------------------------------------------------------------------
 -- GLOBAL CONTROLS
 ---------------------------------------------------------------------------
    signal w_transfert : std_logic;
    signal w_target    : std_logic_vector(XLEN-1 downto 0);
    signal w_stall     : std_logic;

 ---------------------------------------------------------------------------
 -- INSTRUCTION FETCH (IF)
 ---------------------------------------------------------------------------
    signal w_pc : std_logic_vector(XLEN-1 downto 0);

    -- dpm.vhd already registers the instruction read; we register pc and a
    -- 1-bit flush flag, and mux i_imem_read in ID.
    type if_id_reg_type is record
        pc    : std_logic_vector(XLEN-1 downto 0);
        flush : std_logic;
    end record;

    constant NOP_INSTR   : std_logic_vector(XLEN-1 downto 0) := x"00000013";
    constant IF_ID_RESET : if_id_reg_type := (pc => (others => '0'), flush => '1');

    signal r_if_id      : if_id_reg_type;
    signal w_if_id_next : if_id_reg_type;

 ---------------------------------------------------------------------------
 -- INSTRUCTION DECODE (ID)
 ---------------------------------------------------------------------------
    signal w_id_instr   : std_logic_vector(XLEN-1 downto 0);

    signal w_wb_wb      : std_logic;
    signal w_wb_rd_addr : std_logic_vector(4 downto 0);
    signal w_wb_rd_data : std_logic_vector(XLEN-1 downto 0);

    -- Register file outputs: the read is registered inside riscv_rf, so these
    -- are already aligned with the instruction that is in EX.
    signal w_rs1_data, w_rs2_data : std_logic_vector(XLEN-1 downto 0);

    signal rs1_addr, rs2_addr : std_logic_vector(4 downto 0);
    signal rd_addr            : std_logic_vector(4 downto 0);
    signal funct3             : std_logic_vector(2 downto 0);
    signal funct7             : std_logic_vector(6 downto 0);
    signal opcode             : std_logic_vector(6 downto 0);

    signal w_branch, w_jump, w_rw, w_wb, w_src_imm, w_sign, w_arith : std_logic;
    signal w_alu_op : std_logic_vector(ALUOP_WIDTH-1 downto 0);
    signal w_imm    : std_logic_vector(XLEN-1 downto 0);

    signal w_uses_rs1, w_uses_rs2 : std_logic;

    type id_ex_reg_type is record
        pc       : std_logic_vector(XLEN-1 downto 0);
        rs1_addr : std_logic_vector(4 downto 0);
        rs2_addr : std_logic_vector(4 downto 0);
        rd_addr  : std_logic_vector(4 downto 0);
        funct3   : std_logic_vector(2 downto 0);
        branch   : std_logic;
        jump     : std_logic;
        jalr     : std_logic;
        lui      : std_logic;
        eswp     : std_logic;
        rw       : std_logic;
        alu_op   : std_logic_vector(ALUOP_WIDTH-1 downto 0);
        imm      : std_logic_vector(XLEN-1 downto 0);
        wb       : std_logic;
        src_imm  : std_logic;
        sign     : std_logic;
        arith    : std_logic;
    end record;

    constant ID_EX_RESET : id_ex_reg_type := (
        pc       => (others => '0'),
        rs1_addr => (others => '0'),
        rs2_addr => (others => '0'),
        rd_addr  => (others => '0'),
        funct3   => (others => '0'),
        branch   => '0',
        jump     => '0',
        jalr     => '0',
        lui      => '0',
        eswp     => '0',
        rw       => '0',
        wb       => '0',
        arith    => '0',
        sign     => '0',
        imm      => (others => '0'),
        src_imm  => '0',
        alu_op   => (others => '0')
    );

    signal r_id_ex      : id_ex_reg_type;
    signal w_id_ex_next : id_ex_reg_type;

 ---------------------------------------------------------------------------
 -- EXECUTE (EX)
 ---------------------------------------------------------------------------
    signal w_ex_rs1_fwd, w_ex_rs2_fwd : std_logic_vector(XLEN-1 downto 0);
    signal w_ex_alu_src2 : std_logic_vector(XLEN-1 downto 0);
    signal w_ex_alu_res  : std_logic_vector(XLEN-1 downto 0);
    signal w_ex_eswp_res : std_logic_vector(XLEN-1 downto 0);
    signal w_ex_arith    : std_logic;
    signal w_zero        : std_logic;

    signal w_ex_i_shamt : std_logic_vector(SHAMT_WIDTH-1 downto 0);
    signal w_ex_i_src1  : std_logic_vector(XLEN-1 downto 0);

    type ex_mem_reg_type is record
        alu_res    : std_logic_vector(XLEN-1 downto 0);
        store_data : std_logic_vector(XLEN-1 downto 0);
        rd_addr    : std_logic_vector(4 downto 0);
        rw         : std_logic;
        wb         : std_logic;
    end record;

    constant EX_MEM_RESET : ex_mem_reg_type := (
        alu_res    => (others => '0'),
        store_data => (others => '0'),
        rd_addr    => (others => '0'),
        rw         => '0',
        wb         => '0'
    );

    signal r_ex_mem      : ex_mem_reg_type;
    signal w_ex_mem_next : ex_mem_reg_type;

 ---------------------------------------------------------------------------
 -- MEMORY ACCESS (ME)
 ---------------------------------------------------------------------------
    type mem_wb_reg_type is record
        alu_res : std_logic_vector(XLEN-1 downto 0);
        rd_addr : std_logic_vector(4 downto 0);
        rw      : std_logic;
        wb      : std_logic;
    end record;

    constant MEM_WB_RESET : mem_wb_reg_type := (
        alu_res => (others => '0'),
        rd_addr => (others => '0'),
        rw      => '0',
        wb      => '0'
    );

    signal r_mem_wb      : mem_wb_reg_type;
    signal w_mem_wb_next : mem_wb_reg_type;

begin

 ---------------------------------------------------------------------------
 -- DFT Bypass
 ---------------------------------------------------------------------------
    o_tdo <= i_tdi;

 ---------------------------------------------------------------------------
 -- INSTRUCTION FETCH (IF)
 ---------------------------------------------------------------------------
    o_imem_en   <= not w_stall;
    o_imem_addr <= w_pc(10 downto 2);

    u_pc: entity work.riscv_pc
        port map (
            i_clk       => i_clk,
            i_rstn      => i_rstn,
            i_stall     => w_stall,
            i_transfert => w_transfert,
            i_target    => w_target,
            o_pc        => w_pc
        );

    w_if_id_next.pc    <= w_pc;
    w_if_id_next.flush <= '0';

    process(i_clk, i_rstn)
    begin
        if i_rstn = '0' then
            r_if_id <= IF_ID_RESET;
        elsif rising_edge(i_clk) then
            if w_transfert = '1' then
                r_if_id.flush <= '1'; -- Flush fetched instruction on branch/jump
            elsif w_stall = '1' then
                r_if_id <= r_if_id;   -- Hold current PC and flush state during stall
            else
                r_if_id <= w_if_id_next;
            end if;
        end if;
    end process;

 ---------------------------------------------------------------------------
 -- INSTRUCTION DECODE (ID)
 ---------------------------------------------------------------------------
    -- NOP if flushed (or during reset), otherwise the synchronous dpm output
    w_id_instr <= NOP_INSTR when r_if_id.flush = '1' else i_imem_read;

    rs1_addr <= w_id_instr(19 downto 15);
    rs2_addr <= w_id_instr(24 downto 20);
    rd_addr  <= w_id_instr(11 downto 7);
    funct3   <= w_id_instr(14 downto 12);
    funct7   <= w_id_instr(31 downto 25);
    opcode   <= w_id_instr(6 downto 0);

    u_decoder: entity work.riscv_decoder
        port map (
            i_funct3  => funct3,
            i_funct7  => funct7,
            i_opcode  => opcode,
            o_branch  => w_branch,
            o_jump    => w_jump,
            o_rw      => w_rw,
            o_wb      => w_wb,
            o_src_imm => w_src_imm,
            o_sign    => w_sign,
            o_arith   => w_arith,
            o_alu_op  => w_alu_op
        );

    -- Immediate generation (I, S, B, U, J formats; eswp uses the I format)
    process(w_id_instr, opcode)
    begin
        case opcode is
            when C_OP_IMM | C_OP_LW | C_OP_JALR | C_OP_ESWP =>
                w_imm <= std_logic_vector(resize(signed(w_id_instr(31 downto 20)), XLEN));
            when C_OP_SW =>
                w_imm <= std_logic_vector(resize(signed(w_id_instr(31 downto 25) & w_id_instr(11 downto 7)), XLEN));
            when C_OP_BR =>
                w_imm <= std_logic_vector(resize(signed(w_id_instr(31) & w_id_instr(7) & w_id_instr(30 downto 25) & w_id_instr(11 downto 8) & '0'), XLEN));
            when C_OP_JAL =>
                w_imm <= std_logic_vector(resize(signed(w_id_instr(31) & w_id_instr(19 downto 12) & w_id_instr(20) & w_id_instr(30 downto 21) & '0'), XLEN));
            when C_OP_LUI =>
                w_imm <= w_id_instr(31 downto 12) & x"000";
            when others =>
                w_imm <= (others => '0');
        end case;
    end process;

    u_rf: entity work.riscv_rf
        port map (
            i_clk     => i_clk,
            i_rstn    => i_rstn,
            i_we      => w_wb_wb,
            i_addr_ra => rs1_addr,
            o_data_ra => w_rs1_data,
            i_addr_rb => rs2_addr,
            o_data_rb => w_rs2_data,
            i_addr_w  => w_wb_rd_addr,
            i_data_w  => w_wb_rd_data
        );

    -- Which source registers does the instruction in ID really use?
    -- (avoids false load-use stalls)
    w_uses_rs1 <= '0' when (opcode = C_OP_LUI or opcode = C_OP_JAL or
                            (opcode = C_OP_ESWP and funct3(2) = '1')) else '1';
    w_uses_rs2 <= '1' when (opcode = C_OP_R or opcode = C_OP_SW or opcode = C_OP_BR) else '0';

    -- Load-use hazard: LW in EX, dependent instruction in ID -> 1-cycle stall
    w_stall <= '1' when (r_id_ex.rw = '1' and r_id_ex.wb = '1' and r_id_ex.rd_addr /= "00000" and
                         ((w_uses_rs1 = '1' and r_id_ex.rd_addr = rs1_addr) or
                          (w_uses_rs2 = '1' and r_id_ex.rd_addr = rs2_addr))) else '0';

    -- Next ID/EX register
    w_id_ex_next.pc       <= r_if_id.pc;
    w_id_ex_next.rs1_addr <= rs1_addr;
    w_id_ex_next.rs2_addr <= rs2_addr;
    w_id_ex_next.rd_addr  <= rd_addr;
    w_id_ex_next.funct3   <= funct3;
    w_id_ex_next.branch   <= w_branch;
    w_id_ex_next.jump     <= w_jump;
    w_id_ex_next.jalr     <= '1' when opcode = C_OP_JALR else '0';
    w_id_ex_next.lui      <= '1' when opcode = C_OP_LUI  else '0';
    w_id_ex_next.eswp     <= '1' when opcode = C_OP_ESWP else '0';
    w_id_ex_next.rw       <= w_rw;
    w_id_ex_next.alu_op   <= w_alu_op;
    w_id_ex_next.imm      <= w_imm;
    -- The decoder does not know eswp: force write-back for it here
    w_id_ex_next.wb       <= '1' when opcode = C_OP_ESWP else w_wb;
    w_id_ex_next.src_imm  <= w_src_imm;
    w_id_ex_next.sign     <= w_sign;
    w_id_ex_next.arith    <= w_arith;

    process(i_clk, i_rstn)
    begin
        if i_rstn = '0' then
            r_id_ex <= ID_EX_RESET;
        elsif rising_edge(i_clk) then
            if w_transfert = '1' or w_stall = '1' then
                r_id_ex <= ID_EX_RESET; -- NOP bubble on branch/jump or load-use stall
            else
                r_id_ex <= w_id_ex_next;
            end if;
        end if;
    end process;

 ---------------------------------------------------------------------------
 -- EXECUTE (EX)
 ---------------------------------------------------------------------------
    -- The RF read is registered, so w_rs1_data / w_rs2_data already belong to
    -- the instruction in EX.

    -- 1. Forwarded rs1 (priority: ME stage > WB stage > register file)
    w_ex_rs1_fwd <= r_ex_mem.alu_res when (r_ex_mem.wb = '1' and r_ex_mem.rw = '0' and r_ex_mem.rd_addr /= "00000" and r_ex_mem.rd_addr = r_id_ex.rs1_addr) else
                    w_wb_rd_data     when (w_wb_wb = '1'     and w_wb_rd_addr /= "00000"     and w_wb_rd_addr = r_id_ex.rs1_addr)     else
                    w_rs1_data;

    -- 2. Forwarded rs2 (not filtered by src_imm so SW gets forwarded store data)
    w_ex_rs2_fwd <= r_ex_mem.alu_res when (r_ex_mem.wb = '1' and r_ex_mem.rw = '0' and r_ex_mem.rd_addr /= "00000" and r_ex_mem.rd_addr = r_id_ex.rs2_addr) else
                    w_wb_rd_data     when (w_wb_wb = '1'     and w_wb_rd_addr /= "00000"     and w_wb_rd_addr = r_id_ex.rs2_addr)     else
                    w_rs2_data;

    -- 3. ALU operand 2: forwarded rs2 or immediate
    w_ex_alu_src2 <= r_id_ex.imm when r_id_ex.src_imm = '1' else w_ex_rs2_fwd;

    -- 4. Shift amount: immediate (SLLI/SRLI/SRAI) or rs2 (SLL/SRL/SRA)
    w_ex_i_shamt <= r_id_ex.imm(SHAMT_WIDTH-1 downto 0) when r_id_ex.src_imm = '1' else
                    w_ex_rs2_fwd(SHAMT_WIDTH-1 downto 0);

    -- 5. LUI: operand 1 forced to 0 (result = 0 + imm)
    w_ex_i_src1 <= (others => '0') when r_id_ex.lui = '1' else w_ex_rs1_fwd;

    -- 6. SLT[I][U]: the adder must subtract (the decoder leaves arith at 0)
    w_ex_arith <= '1' when r_id_ex.alu_op = ALUOP_SLT else r_id_ex.arith;

    u_alu: entity work.riscv_alu
        port map (
            i_arith  => w_ex_arith,
            i_sign   => r_id_ex.sign,
            i_opcode => r_id_ex.alu_op,
            i_shamt  => w_ex_i_shamt,
            i_src1   => w_ex_i_src1,
            i_src2   => w_ex_alu_src2,
            o_res    => w_ex_alu_res
        );

    -- Specialised instruction: endian swap (rs1 or I-imm, selected by funct3(2))
    u_eswp: entity work.riscv_eswp
        port map (
            i_rs1_data => w_ex_rs1_fwd,
            i_imm      => r_id_ex.imm,
            i_funct3   => r_id_ex.funct3,
            o_res      => w_ex_eswp_res
        );

    -- Branch/Jump resolution
    w_zero      <= '1' when w_ex_alu_res = x"00000000" else '0';
    w_transfert <= r_id_ex.jump or (r_id_ex.branch and w_zero);

    -- JALR: (rs1 + imm) with bit 0 cleared. JAL and BEQ: pc + imm.
    w_target <= w_ex_alu_res(XLEN-1 downto 1) & '0' when r_id_ex.jalr = '1' else
                std_logic_vector(unsigned(r_id_ex.pc) + unsigned(r_id_ex.imm));

    -- Result: pc+4 for JAL/JALR, swap result for eswp, otherwise ALU result
    w_ex_mem_next.alu_res    <= std_logic_vector(unsigned(r_id_ex.pc) + 4) when r_id_ex.jump = '1' else
                                w_ex_eswp_res                              when r_id_ex.eswp = '1' else
                                w_ex_alu_res;
    w_ex_mem_next.store_data <= w_ex_rs2_fwd;
    w_ex_mem_next.rd_addr    <= r_id_ex.rd_addr;
    w_ex_mem_next.rw         <= r_id_ex.rw;
    w_ex_mem_next.wb         <= r_id_ex.wb;

    process(i_clk, i_rstn)
    begin
        if i_rstn = '0' then
            r_ex_mem <= EX_MEM_RESET;
        elsif rising_edge(i_clk) then
            r_ex_mem <= w_ex_mem_next;
        end if;
    end process;

 ---------------------------------------------------------------------------
 -- MEMORY ACCESS (ME)
 ---------------------------------------------------------------------------
    o_dmem_en    <= r_ex_mem.rw;
    o_dmem_we    <= r_ex_mem.rw and not r_ex_mem.wb;
    o_dmem_addr  <= r_ex_mem.alu_res(10 downto 2);
    o_dmem_write <= r_ex_mem.store_data;

    w_mem_wb_next.alu_res <= r_ex_mem.alu_res;
    w_mem_wb_next.rd_addr <= r_ex_mem.rd_addr;
    w_mem_wb_next.rw      <= r_ex_mem.rw;
    w_mem_wb_next.wb      <= r_ex_mem.wb;

    process(i_clk, i_rstn)
    begin
        if i_rstn = '0' then
            r_mem_wb <= MEM_WB_RESET;
        elsif rising_edge(i_clk) then
            r_mem_wb <= w_mem_wb_next;
        end if;
    end process;

 ---------------------------------------------------------------------------
 -- WRITE BACK (WB)
 ---------------------------------------------------------------------------
    -- dpm registers the data address at the ME -> WB edge, so i_dmem_read
    -- is valid during WB.
    w_wb_wb      <= r_mem_wb.wb;
    w_wb_rd_addr <= r_mem_wb.rd_addr;
    w_wb_rd_data <= i_dmem_read when r_mem_wb.rw = '1' else r_mem_wb.alu_res;

end architecture beh;