library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity logo_top is
  generic (CLK_HZ : positive := 100_000_000);
  port (clk, btn_reset, btn_enroll : in std_logic;
        sw : in std_logic_vector(1 downto 0);          -- slot to enroll
        cam_pclk, cam_vsync, cam_href : in std_logic;
        cam_d : in std_logic_vector(7 downto 0);
        cam_xclk, cam_sioc, cam_reset, cam_pwdn : out std_logic;
        cam_siod : out std_logic;
        led : out std_logic_vector(15 downto 0);
        seg : out std_logic_vector(6 downto 0);
        an : out std_logic_vector(3 downto 0);
        vga_hs, vga_vs : out std_logic;
        vga_r, vga_g, vga_b : out std_logic_vector(3 downto 0));
end entity;

architecture rtl of logo_top is
  signal xdiv : unsigned(1 downto 0) := "00";
  signal valid, frame_done, match, cfg_done, siod, enroll : std_logic;
  signal x : unsigned(8 downto 0);
  signal y : unsigned(7 downto 0);
  signal rgb : std_logic_vector(15 downto 0);
  signal slot : unsigned(1 downto 0);
  signal enrolled : std_logic_vector(3 downto 0);
  signal bsync : std_logic_vector(1 downto 0) := "00";
  signal stable, prev : std_logic := '0';
  signal deb : natural range 0 to CLK_HZ / 100 := 0;
  signal refresh : unsigned(16 downto 0) := (others => '0');
begin
  process (clk) begin
    if rising_edge(clk) then
      xdiv <= xdiv + 1;
      refresh <= refresh + 1;
      bsync <= bsync(0) & btn_enroll;               -- 10 ms debounce
      if bsync(1) = stable then deb <= 0;
      elsif deb = CLK_HZ / 100 then stable <= bsync(1); deb <= 0;
      else deb <= deb + 1; end if;
      prev <= stable;
    end if;
  end process;
  enroll <= stable and not prev;

  cam_xclk <= xdiv(1);                              -- 25 MHz
  cam_reset <= not btn_reset;
  cam_pwdn <= '0';
  cam_siod <= '0' when siod = '0' else 'Z';

  init : entity work.sccb_init generic map (CLK_HZ => CLK_HZ)
    port map (clk => clk, rst => btn_reset, sioc => cam_sioc, siod => siod, done => cfg_done);
  cap : entity work.ov7670_capture
    port map (clk, cam_pclk, cam_vsync, cam_href, cam_d, valid, frame_done, x, y, rgb);
  rec : entity work.recognizer
    port map (clk => clk, rst => btn_reset, valid => valid, frame_done => frame_done,
              x => x, y => y, rgb => rgb, enroll => enroll, slot => unsigned(sw),
              enrolled => enrolled, match => match, match_slot => slot);
  view : entity work.vga_preview
    port map (clk, valid, match, x, y, rgb, vga_hs, vga_vs, vga_r, vga_g, vga_b);

  led <= cfg_done & "00000000000" & enrolled;

  -- "L1".."L4" when recognised, "----" otherwise (seg = gfedcba, active low)
  process (refresh, match, slot)
  begin
    an <= "1111"; seg <= "1111111";
    case refresh(16 downto 15) is
      when "00" => an <= "1110";
        if match = '0' then seg <= "0111111";
        else
          case slot is
            when "00" => seg <= "1111001";
            when "01" => seg <= "0100100";
            when "10" => seg <= "0110000";
            when others => seg <= "0011001";
          end case;
        end if;
      when "01" => an <= "1101";
        if match = '0' then seg <= "0111111"; else seg <= "1000111"; end if;
      when "10" => an <= "1011"; if match = '0' then seg <= "0111111"; end if;
      when others => an <= "0111"; if match = '0' then seg <= "0111111"; end if;
    end case;
  end process;
end architecture;
