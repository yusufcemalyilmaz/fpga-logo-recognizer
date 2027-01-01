# FPGA Logo Recognizer (OV7670 + BASYS3)

![test](https://github.com/yusufcemalyilmaz/fpga-logo-recognizer/actions/workflows/test.yml/badge.svg)

Hold a logo in front of the camera, press a button to teach it, and the FPGA recognises it from
then on. Up to four logos, live VGA preview, everything in VHDL with no processor and no vendor IP.

![camera setup](camera_setup.jpg)

*Camera setup from my EEE102 term project at Bilkent University.*

This is a **redesign** of that project's recognition approach and code. It is verified by a
full-system simulation in GHDL.

## How it works

```mermaid
flowchart LR
  CAM[OV7670<br/>QVGA RGB565] --> CAP[capture]
  I2C[SCCB setup] --> CAM
  CAP --> FB[frame buffer] --> VGA[VGA preview]
  CAP --> CL[colour class<br/>per pixel]
  CL --> H[6-bin histogram<br/>128x128 centre]
  H --> M[compare with<br/>4 stored signatures]
  M --> D[3-frame vote] --> OUT[L1..L4 on display<br/>green box]
```

Each pixel in the central square is sorted into red, yellow, green, blue, white or black. The share
of each colour is the logo's **signature**. A new frame's signature is compared with the stored ones
by sum of absolute differences; the closest one wins if it is close enough.

![signatures](signatures.png)

*Synthetic test badges and the signatures computed from them (rendered in Python with the same rule as the VHDL).*

**Why colour shares instead of edges or templates?** They barely change when the logo moves inside
the box, need only six counters and 24 bytes of signatures, and leave block RAM for the video preview.

## Files

| File | What it does |
|---|---|
| `src/sccb_init.vhd` | configures the camera registers at power-up |
| `src/ov7670_capture.vhd` | byte stream to pixels, single 100 MHz clock domain |
| `src/logo_pkg.vhd` | colour classification rule and region of interest |
| `src/recognizer.vhd` | histogram, enrolment, matching, frame vote |
| `src/vga_preview.vhd` | 320x240 frame buffer shown at 640x480 |
| `src/logo_top.vhd` | top level, buttons, display |
| `sim/tb_logo.vhd` | behavioural camera and test scenarios |

## Using it

1. Fill the on-screen square with a logo.
2. Pick a slot with SW1–SW0 and press the centre button.
3. Repeat for up to four logos. The display shows `L1`…`L4`, or `----` for anything unknown.
4. The top button resets and forgets everything.

LED0–3 show which slots are taught, LED15 that the camera has been configured.

## Wiring

| Camera | BASYS3 | Camera | BASYS3 |
|---|---|---|---|
| D0–D3 | JB2, JB8, JB3, JB9 | XCLK | JC2 |
| D4–D7 | JB4, JB10, JC1, JC7 | PCLK | JC8 |
| PWDN / RESET | JB1 / JB7 | HREF / VSYNC | JC3 / JC9 |
| SIOC | JC10 | SIOD | JC4 |

Power the module from 3.3 V. SIOD uses the FPGA pull-up; add an external 4.7 kΩ if setup fails.

## Run

```bash
ghdl -a --std=08 src/logo_pkg.vhd src/sccb_init.vhd src/ov7670_capture.vhd \
  src/recognizer.vhd src/vga_preview.vhd src/logo_top.vhd sim/tb_logo.vhd
ghdl -e --std=08 tb_logo && ghdl -r --std=08 tb_logo     # a few minutes
```

For the board: add `src/` and `basys3.xdc` to a Vivado project (part `xc7a35tcpg236-1`), top `logo_top`.

## What the test covers

| Scenario | Expected |
|---|---|
| Teach three badges | slots 1–3 filled |
| Badge shown again | correct slot |
| Badge moved, noisy, 15 % dimmer | correct slot |
| Badge never taught | rejected |

## Limits

Two logos with the same colour proportions look identical to this method, a background filling part
of the square changes the signature, and strong lighting changes mean teaching again.
