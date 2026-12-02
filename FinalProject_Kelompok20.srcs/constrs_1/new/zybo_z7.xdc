## 125 MHz PL system clock (Zybo Z7 Rev. B: K17)
set_property -dict { PACKAGE_PIN K17 IOSTANDARD LVCMOS33 } [get_ports { clk }]
create_clock -add -name sys_clk_pin -period 8.000 -waveform {0.000 4.000} [get_ports { clk }]

## On-board slide switches
set_property -dict { PACKAGE_PIN G15 IOSTANDARD LVCMOS33 } [get_ports { sw[0] }] ;# SW0 START
set_property -dict { PACKAGE_PIN P15 IOSTANDARD LVCMOS33 } [get_ports { sw[1] }] ;# SW1 HARD MODE
set_property -dict { PACKAGE_PIN W13 IOSTANDARD LVCMOS33 } [get_ports { sw[2] }] ;# SW2 RESTART
set_property -dict { PACKAGE_PIN T16 IOSTANDARD LVCMOS33 } [get_ports { sw[3] }] ;# SW3 RESET

## On-board push buttons
set_property -dict { PACKAGE_PIN K18 IOSTANDARD LVCMOS33 } [get_ports { btn[0] }] ;# BTN0 RED
set_property -dict { PACKAGE_PIN P16 IOSTANDARD LVCMOS33 } [get_ports { btn[1] }] ;# BTN1 BLUE
set_property -dict { PACKAGE_PIN K19 IOSTANDARD LVCMOS33 } [get_ports { btn[2] }] ;# BTN2 GREEN
set_property -dict { PACKAGE_PIN Y16 IOSTANDARD LVCMOS33 } [get_ports { btn[3] }] ;# BTN3 YELLOW

## Four external colored LEDs on Pmod JC (one series resistor per LED)
set_property -dict { PACKAGE_PIN V15 IOSTANDARD LVCMOS33 } [get_ports { led[0] }] ;# JC pin 1 - RED
set_property -dict { PACKAGE_PIN W15 IOSTANDARD LVCMOS33 } [get_ports { led[1] }] ;# JC pin 2 - BLUE
set_property -dict { PACKAGE_PIN T11 IOSTANDARD LVCMOS33 } [get_ports { led[2] }] ;# JC pin 3 - GREEN
set_property -dict { PACKAGE_PIN T10 IOSTANDARD LVCMOS33 } [get_ports { led[3] }] ;# JC pin 4 - YELLOW

## Seven-segment decoder uses seg(6)=A, seg(5)=B, ..., seg(0)=G.
set_property -dict { PACKAGE_PIN W14 IOSTANDARD LVCMOS33 } [get_ports { seg[6] }] ;# JC pin 7 - segment A
set_property -dict { PACKAGE_PIN Y14 IOSTANDARD LVCMOS33 } [get_ports { seg[5] }] ;# JC pin 8 - segment B
set_property -dict { PACKAGE_PIN T12 IOSTANDARD LVCMOS33 } [get_ports { seg[4] }] ;# JC pin 9 - segment C
set_property -dict { PACKAGE_PIN U12 IOSTANDARD LVCMOS33 } [get_ports { seg[3] }] ;# JC pin 10 - segment D
set_property -dict { PACKAGE_PIN T14 IOSTANDARD LVCMOS33 } [get_ports { seg[2] }] ;# JD pin 1 - segment E
set_property -dict { PACKAGE_PIN T15 IOSTANDARD LVCMOS33 } [get_ports { seg[1] }] ;# JD pin 2 - segment F
set_property -dict { PACKAGE_PIN P14 IOSTANDARD LVCMOS33 } [get_ports { seg[0] }] ;# JD pin 3 - segment G

## Four digit-select outputs on Pmod JD
set_property -dict { PACKAGE_PIN R14 IOSTANDARD LVCMOS33 } [get_ports { digit_select[0] }] ;# JD pin 4 - digit 0
set_property -dict { PACKAGE_PIN U14 IOSTANDARD LVCMOS33 } [get_ports { digit_select[1] }] ;# JD pin 7 - digit 1
set_property -dict { PACKAGE_PIN U15 IOSTANDARD LVCMOS33 } [get_ports { digit_select[2] }] ;# JD pin 8 - digit 2
set_property -dict { PACKAGE_PIN V17 IOSTANDARD LVCMOS33 } [get_ports { digit_select[3] }] ;# JD pin 9 - digit 3

## Buzzer driver input on Pmod JD pin 10
set_property -dict { PACKAGE_PIN V18 IOSTANDARD LVCMOS33 } [get_ports { buzzer }] ;# JD pin 10

## On-board status LEDs
set_property -dict { PACKAGE_PIN M14 IOSTANDARD LVCMOS33 } [get_ports { win_led }] ;# LD0 - WIN
set_property -dict { PACKAGE_PIN M15 IOSTANDARD LVCMOS33 } [get_ports { game_over_led }] ;# LD1 - GAME OVER
