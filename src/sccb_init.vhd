-- Writes the OV7670 register table over SCCB (I2C-like, write only) after power-up.
-- Result: QVGA 320x240, RGB565, PCLK slow enough to oversample at 100 MHz.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity sccb_init is
  generic (CLK_HZ : positive := 100_000_000);
  port (clk, rst : in std_logic;
        sioc : out std_logic;
        siod : out std_logic;     -- top level drives '0' or releases
        done : out std_logic);
end entity;

architecture rtl of sccb_init is
  type rom_t is array (natural range <>) of std_logic_vector(15 downto 0);
  constant ROM : rom_t := (
    x"1280",                                        -- soft reset
    x"1101", x"1214", x"40D0", x"0C04", x"3E19",    -- clock, QVGA RGB565, scaling
    x"703A", x"7135", x"7211", x"73F1", x"A202",
    x"1716", x"1804", x"3280", x"1902", x"1A7A", x"030A",  -- window
    x"8C00", x"3A04", x"13E7", x"6F9F", x"B084",    -- AGC/AWB/AEC on
    x"4FB3", x"50B3", x"5100", x"523D", x"53A7", x"54E4", x"589E", x"3DC0"); -- colour matrix
  constant QUARTER : positive := CLK_HZ / 400_000;  -- SCCB at 100 kHz
  constant PAUSE   : positive := CLK_HZ / 100;      -- 10 ms after reset/power-up
  type state_t is (WAITING, START1, START2, BITS, STOP1, STOP2, NEXT_REG, FINISHED);
  signal state : state_t := WAITING;
  signal tick  : natural range 0 to PAUSE := 0;
  signal phase : natural range 0 to 3 := 0;
  signal n     : natural range 0 to 26 := 0;
  signal reg   : natural range 0 to ROM'length - 1 := 0;
  signal frame : std_logic_vector(26 downto 0) := (others => '1');
begin
  done <= '1' when state = FINISHED else '0';

  process (clk) begin
    if rising_edge(clk) then
      if rst = '1' then
        state <= WAITING; tick <= 0; reg <= 0; sioc <= '1'; siod <= '1';
      elsif state = WAITING then
        if tick = PAUSE - 1 then tick <= 0; phase <= 0; state <= START1;
        else tick <= tick + 1; end if;
      elsif tick /= QUARTER - 1 then
        tick <= tick + 1;
      else
        tick <= 0;
        case state is
          when START1 =>                       -- SIOD falls while SIOC high
            sioc <= '1'; siod <= '0';
            -- three 9-bit phases: id, register, value (9th bit released)
            frame <= x"42" & '1' & ROM(reg)(15 downto 8) & '1' & ROM(reg)(7 downto 0) & '1';
            state <= START2;
          when START2 => sioc <= '0'; n <= 0; phase <= 0; state <= BITS;
          when BITS =>
            case phase is
              when 0 => siod <= frame(26);
              when 1 => sioc <= '1';
              when 2 => null;
              when 3 =>
                sioc <= '0'; frame <= frame(25 downto 0) & '1';
                if n = 26 then state <= STOP1; else n <= n + 1; end if;
            end case;
            if phase = 3 then phase <= 0; else phase <= phase + 1; end if;
          when STOP1 => siod <= '0'; sioc <= '1'; state <= STOP2;
          when STOP2 => siod <= '1'; state <= NEXT_REG;
          when NEXT_REG =>
            if reg = ROM'length - 1 then state <= FINISHED;
            else
              reg <= reg + 1;
              if reg = 0 then state <= WAITING; else state <= START1; end if;
            end if;
          when others => null;
        end case;
      end if;
    end if;
  end process;
end architecture;
