library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

package logo_pkg is
  -- colour bins
  constant RED : natural := 0;  constant YELLOW : natural := 1;  constant GREEN : natural := 2;
  constant BLUE : natural := 3; constant WHITE : natural := 4;   constant BLACK : natural := 5;
  constant OTHER : natural := 6;
  -- region of interest: 128x128 in the middle of a 320x240 frame
  constant ROI_X0 : natural := 96;  constant ROI_Y0 : natural := 56;  constant ROI_SIZE : natural := 128;
  type signature_t is array (0 to 5) of unsigned(7 downto 0);   -- share of ROI per colour, 0..255
  function classify(rgb : std_logic_vector(15 downto 0)) return natural;
end package;

package body logo_pkg is
  function classify(rgb : std_logic_vector(15 downto 0)) return natural is
    variable r, g, b, hi, lo, chroma : natural range 0 to 31;
  begin
    r := to_integer(unsigned(rgb(15 downto 11)));
    g := to_integer(unsigned(rgb(10 downto 6)));
    b := to_integer(unsigned(rgb(4 downto 0)));
    hi := r; if g > hi then hi := g; end if; if b > hi then hi := b; end if;
    lo := r; if g < lo then lo := g; end if; if b < lo then lo := b; end if;
    chroma := hi - lo;
    if hi < 8 then return BLACK; end if;
    if chroma < 7 then
      if hi >= 20 then return WHITE; else return OTHER; end if;
    end if;
    if b = lo and r - b > chroma / 2 and g - b > (chroma * 5) / 8 then return YELLOW; end if;
    if r = hi then return RED; elsif g = hi then return GREEN; else return BLUE; end if;
  end function;
end package body;
