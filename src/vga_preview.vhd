-- 320x240 frame buffer shown at 640x480, with the ROI outlined (green = recognised).
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.logo_pkg.all;

entity vga_preview is
  port (clk, we, match : in std_logic;
        wx : in unsigned(8 downto 0);
        wy : in unsigned(7 downto 0);
        wrgb : in std_logic_vector(15 downto 0);
        hsync, vsync : out std_logic;
        r, g, b : out std_logic_vector(3 downto 0));
end entity;

architecture rtl of vga_preview is
  type ram_t is array (0 to 320 * 240 - 1) of std_logic_vector(11 downto 0);
  signal ram : ram_t;
  signal q : std_logic_vector(11 downto 0);
  signal div : unsigned(1 downto 0) := "00";
  signal h : natural range 0 to 799 := 0;
  signal v : natural range 0 to 524 := 0;
begin
  process (clk)
    variable px, py : natural;
  begin
    if rising_edge(clk) then
      if we = '1' then
        ram(to_integer(wy) * 320 + to_integer(wx)) <=
          wrgb(15 downto 12) & wrgb(10 downto 7) & wrgb(4 downto 1);
      end if;
      div <= div + 1;
      if div = "11" then                      -- 25 MHz pixel rate
        if h = 799 then
          h <= 0;
          if v = 524 then v <= 0; else v <= v + 1; end if;
        else h <= h + 1; end if;
      end if;
      if h < 640 and v < 480 then
        q <= ram((v / 2) * 320 + h / 2);
      end if;
      if h >= 656 and h < 752 then hsync <= '0'; else hsync <= '1'; end if;
      if v >= 490 and v < 492 then vsync <= '0'; else vsync <= '1'; end if;
      px := h / 2; py := v / 2;
      if h >= 640 or v >= 480 then
        r <= x"0"; g <= x"0"; b <= x"0";
      elsif px >= ROI_X0 - 1 and px <= ROI_X0 + ROI_SIZE and py >= ROI_Y0 - 1 and py <= ROI_Y0 + ROI_SIZE
        and (px = ROI_X0 - 1 or px = ROI_X0 + ROI_SIZE or py = ROI_Y0 - 1 or py = ROI_Y0 + ROI_SIZE) then
        if match = '1' then r <= x"0"; g <= x"F"; b <= x"0";
        else r <= x"F"; g <= x"0"; b <= x"0"; end if;
      else
        r <= q(11 downto 8); g <= q(7 downto 4); b <= q(3 downto 0);
      end if;
    end if;
  end process;
end architecture;
