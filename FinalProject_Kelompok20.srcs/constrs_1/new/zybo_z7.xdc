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

## Four on-board LEDs for High Score (IDLE), Current Level (PLAYING), and Game Status
set_property -dict { PACKAGE_PIN M14 IOSTANDARD LVCMOS33 } [get_ports { board_led[0] }] ;# LD0 (LSB)
set_property -dict { PACKAGE_PIN M15 IOSTANDARD LVCMOS33 } [get_ports { board_led[1] }] ;# LD1
set_property -dict { PACKAGE_PIN G14 IOSTANDARD LVCMOS33 } [get_ports { board_led[2] }] ;# LD2
set_property -dict { PACKAGE_PIN D18 IOSTANDARD LVCMOS33 } [get_ports { board_led[3] }] ;# LD3 (MSB)

## Buzzer driver input on Pmod JD pin 10
set_property -dict { PACKAGE_PIN V18 IOSTANDARD LVCMOS33 } [get_ports { buzzer }] ;# JD pin 10