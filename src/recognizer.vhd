-- Colour histogram of the ROI -> nearest enrolled signature (sum of absolute differences).
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.logo_pkg.all;

entity recognizer is
  generic (THRESHOLD : natural := 90;   -- largest SAD still accepted
           STABLE_N : positive := 3);   -- frames that must agree
  port (clk, rst, valid, frame_done : in std_logic;
        x : in unsigned(8 downto 0);
        y : in unsigned(7 downto 0);
        rgb : in std_logic_vector(15 downto 0);
        enroll : in std_logic;          -- one-cycle pulse
        slot : in unsigned(1 downto 0);
        enrolled : out std_logic_vector(3 downto 0);
        match : out std_logic;
        match_slot : out unsigned(1 downto 0));
end entity;

architecture rtl of recognizer is
  type count_t is array (0 to 5) of natural range 0 to 16384;
  type bank_t is array (0 to 3) of signature_t;
  signal count : count_t := (others => 0);
  signal hist  : signature_t := (others => (others => '0'));
  signal bank  : bank_t;
  signal used  : std_logic_vector(3 downto 0) := "0000";
  signal pending : std_logic := '0';
  signal pending_slot : unsigned(1 downto 0);
  signal busy, decide : std_logic := '0';
  signal s : natural range 0 to 3;
  signal c : natural range 0 to 5;
  signal sum, best : natural range 0 to 2047;
  signal best_s, last_s : natural range 0 to 3 := 0;
  signal found, last_found : std_logic := '0';
  signal streak : natural range 0 to STABLE_N := 0;
begin
  enrolled <= used;

  process (clk)
    variable k, diff, total : natural;
  begin
    if rising_edge(clk) then
      if rst = '1' then
        used <= "0000"; match <= '0'; pending <= '0'; busy <= '0';
        streak <= 0; last_found <= '0'; count <= (others => 0);
      else
        decide <= '0';
        if enroll = '1' then pending <= '1'; pending_slot <= slot; end if;

        if valid = '1' and x >= ROI_X0 and x < ROI_X0 + ROI_SIZE
                       and y >= ROI_Y0 and y < ROI_Y0 + ROI_SIZE then
          k := classify(rgb);
          if k < 6 then count(k) <= count(k) + 1; end if;
        end if;

        if frame_done = '1' then
          for i in 0 to 5 loop                    -- 16384 pixels -> 0..255
            if count(i) >= 16320 then hist(i) <= x"FF";
            else hist(i) <= to_unsigned(count(i) / 64, 8); end if;
          end loop;
          count <= (others => 0);
          busy <= '1'; s <= 0; c <= 0; sum <= 0; best <= 2047; found <= '0';
        elsif busy = '1' then                     -- one difference per clock
          if pending = '1' then                   -- store this frame first
            bank(to_integer(pending_slot)) <= hist;
            used(to_integer(pending_slot)) <= '1';
            pending <= '0';
          else
            if hist(c) > bank(s)(c) then diff := to_integer(hist(c) - bank(s)(c));
            else diff := to_integer(bank(s)(c) - hist(c)); end if;
            total := sum + diff;
            if c < 5 then c <= c + 1; sum <= total;
            else
              c <= 0; sum <= 0;
              if used(s) = '1' and total < best and total <= THRESHOLD then
                best <= total; best_s <= s; found <= '1';
              end if;
              if s < 3 then s <= s + 1;
              else busy <= '0'; decide <= '1'; end if;
            end if;
          end if;
        end if;

        -- debounce the decision across frames, one cycle after the search
        if decide = '1' then
          if found = last_found and (found = '0' or best_s = last_s) then
            if streak < STABLE_N - 1 then streak <= streak + 1; end if;
            if streak >= STABLE_N - 2 then
              match <= found; match_slot <= to_unsigned(best_s, 2);
            end if;
          else streak <= 0; end if;
          last_found <= found; last_s <= best_s;
        end if;
      end if;
    end if;
  end process;
end architecture;
