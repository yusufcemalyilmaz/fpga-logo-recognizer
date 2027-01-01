-- Full logo_top against a behavioural camera: synthetic two/three-colour badges,
-- shifted, noisy and dimmed versions, plus a badge that was never enrolled.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use ieee.math_real.all;

entity tb_logo is end entity;

architecture sim of tb_logo is
  signal clk : std_logic := '0';
  signal rst, btn : std_logic := '0';
  signal sw : std_logic_vector(1 downto 0) := "00";
  signal pclk, vs, href : std_logic := '0';
  signal d : std_logic_vector(7 downto 0) := x"00";
  signal led : std_logic_vector(15 downto 0);
  signal seg : std_logic_vector(6 downto 0);
  signal an : std_logic_vector(3 downto 0);
  signal badge, shift : integer := 0;
  signal dim : real := 1.0;
  signal finished : boolean := false;
begin
  clk <= not clk after 5 ns when not finished else '0';

  dut : entity work.logo_top generic map (CLK_HZ => 1_000_000)  -- short debounce
    port map (clk => clk, btn_reset => rst, btn_enroll => btn, sw => sw,
              cam_pclk => pclk, cam_vsync => vs, cam_href => href, cam_d => d,
              cam_xclk => open, cam_sioc => open, cam_reset => open, cam_pwdn => open,
              cam_siod => open, led => led, seg => seg, an => an,
              vga_hs => open, vga_vs => open, vga_r => open, vga_g => open, vga_b => open);

  camera : process
    variable s1, s2 : positive := 7;
    variable noise : real;
    variable px : std_logic_vector(15 downto 0);
    variable dx, dy, r2, cr, cg, cb : integer;
    function lim(v, m : integer) return integer is
    begin if v < 0 then return 0; elsif v > m then return m; else return v; end if; end;
    procedure byte(v : std_logic_vector(7 downto 0)) is
    begin
      d <= v; pclk <= '0'; wait for 40 ns; pclk <= '1'; wait for 40 ns;
    end procedure;
  begin
    vs <= '1'; for i in 1 to 20 loop byte(x"00"); end loop; vs <= '0';
    for yy in 0 to 239 loop
      href <= '1';
      for xx in 0 to 319 loop
        dx := xx - 160 - shift; dy := yy - 120 - shift / 2; r2 := dx*dx + dy*dy;
        cr := 12; cg := 24; cb := 12;                          -- dull background
        if r2 < 60*60 then
          case badge is
            when 0 => if dx < 0 then cr := 28; cg := 6;  cb := 3;    -- red / yellow
                      else cr := 29; cg := 54; cb := 3; end if;
            when 1 => if (dx + 64) / 16 mod 2 = 0 then cr := 29; cg := 54; cb := 3;  -- yellow / navy
                      else cr := 3; cg := 8; cb := 20; end if;
            when 2 => if r2 < 38*38 then cr := 29; cg := 59; cb := 29;  -- white / black
                      else cr := 2; cg := 4; cb := 2; end if;
            when others => cr := 4; cg := 44; cb := 6;                -- green (unknown)
          end case;
        end if;
        uniform(s1, s2, noise);
        cr := lim(integer(real(cr) * dim + (noise - 0.5) * 3.0), 31);
        cg := lim(integer(real(cg) * dim + (noise - 0.5) * 6.0), 63);
        cb := lim(integer(real(cb) * dim + (noise - 0.5) * 3.0), 31);
        px := std_logic_vector(to_unsigned(cr, 5) & to_unsigned(cg, 6) & to_unsigned(cb, 5));
        byte(px(15 downto 8)); byte(px(7 downto 0));
      end loop;
      href <= '0'; byte(x"00"); byte(x"00");
    end loop;
    if finished then wait; end if;
  end process;

  stimulus : process
    procedure frames(n : positive) is
    begin for i in 1 to n loop wait until rising_edge(vs); end loop; end;
    procedure enroll(b : natural) is
    begin
      badge <= b; sw <= std_logic_vector(to_unsigned(b, 2)); frames(2);
      btn <= '1'; wait for 300 us; btn <= '0'; frames(2);
    end;
    procedure expect(b, sh : integer; light : real; slot : integer; name : string) is
      variable want : std_logic_vector(6 downto 0);
    begin
      badge <= b; shift <= sh; dim <= light; frames(6);
      case slot is                      -- digit shown on the right of the display
        when 0 => want := "1111001";    -- 1
        when 1 => want := "0100100";    -- 2
        when 2 => want := "0110000";    -- 3
        when others => want := "0111111";  -- dash: rejected
      end case;
      wait until an = "1110"; wait for 1 us;
      assert seg = want report name & ": wrong result" severity failure;
      report name & " ok";
    end;
  begin
    rst <= '1'; wait for 100 ns; rst <= '0';
    enroll(0); enroll(1); enroll(2);
    assert led(3 downto 0) = "0111" report "enroll failed" severity failure;
    expect(0, 0, 1.0, 0, "badge A");
    expect(1, 12, 1.0, 1, "badge B shifted");
    expect(2, -10, 0.85, 2, "badge C shifted and dimmer");
    expect(3, 0, 1.0, -1, "unknown badge");
    expect(0, 8, 0.85, 0, "badge A again");
    report "ALL TESTS PASSED";
    finished <= true; wait;
  end process;
end architecture;
