-- Camera byte stream -> RGB565 pixels with x/y, entirely in the 100 MHz domain
-- (PCLK is ~6 MHz, so it is oversampled instead of used as a second clock).
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity ov7670_capture is
  port (clk, pclk, vsync, href : in std_logic;
        data : in std_logic_vector(7 downto 0);
        valid, frame_done : out std_logic;
        x : out unsigned(8 downto 0) := (others => '0');
        y : out unsigned(7 downto 0) := (others => '0');
        rgb : out std_logic_vector(15 downto 0) := (others => '0'));
end entity;

architecture rtl of ov7670_capture is
  signal p, v, h : std_logic_vector(2 downto 0) := "000";
  signal d1, d2 : std_logic_vector(7 downto 0);
  signal hi : std_logic_vector(7 downto 0);
  signal second, in_line : std_logic := '0';
  signal cx : unsigned(8 downto 0) := (others => '0');
  signal cy : unsigned(7 downto 0) := (others => '0');
begin
  process (clk) begin
    if rising_edge(clk) then
      p <= p(1 downto 0) & pclk; v <= v(1 downto 0) & vsync; h <= h(1 downto 0) & href;
      d1 <= data; d2 <= d1;
      valid <= '0'; frame_done <= '0';
      if v(2 downto 1) = "01" then frame_done <= '1'; end if;
      if v(1) = '1' then
        cx <= (others => '0'); cy <= (others => '0'); second <= '0'; in_line <= '0';
      elsif p(2 downto 1) = "01" then            -- PCLK rising edge
        if h(1) = '1' then
          in_line <= '1';
          if second = '0' then hi <= d2; second <= '1';
          else
            second <= '0';
            if cx < 320 and cy < 240 then
              valid <= '1'; x <= cx; y <= cy; rgb <= hi & d2;
            end if;
            if cx /= 511 then cx <= cx + 1; end if;
          end if;
        elsif in_line = '1' then                 -- end of line
          in_line <= '0'; second <= '0'; cx <= (others => '0');
          if cy /= 255 then cy <= cy + 1; end if;
        end if;
      end if;
    end if;
  end process;
end architecture;
