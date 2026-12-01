Nicholas Soliz - Project 1
ECE4375/5375 Microprocessor Architecture - Vending Machine Controller

FILES
  coinCounter.v   counts inserted nickels/dimes/quarters (cents)
  bevDispenser.v  dispenses a beverage if enough money; computes change
  chgDispenser.v  returns change one coin at a time (quarters, dimes, nickels)
  main.v          top module "main"; instantiates the three modules, adds
                  cancel, input gating, busy and coinReject
  main_tb.v       self-checking testbench (module main_tb)
  Makefile        make / make sim / make wave / make clean
  run.sh          compile + run on Linux/macOS   (sh run.sh)
  run.bat         compile + run on Windows       (run.bat)

RUN (Icarus Verilog, from inside this folder; tested with Icarus Verilog 12.0)
  iverilog -o project1.vvp main_tb.v
  vvp project1.vvp
main_tb.v includes main.v, which includes the three submodules, so only
main_tb.v needs to be named. Compiling every file at once also works
(include guards prevent duplicate modules):
  iverilog -o project1.vvp main_tb.v main.v coinCounter.v bevDispenser.v chgDispenser.v
From a different folder, add -grelative-include so the `include lines resolve:
  iverilog -grelative-include -o project1.vvp nicholasSoliz-Project1/main_tb.v
Waveforms are written to project1.vcd (open with GTKWave: gtkwave project1.vcd).

EXPECTED OUTPUT
  Clock period = 20 units (required 20)
  T1  outputs idle after reset
      got:      bev 0/0/0  change Q=0 D=0 N=0 (0 c)  rejected 0  done 0  balance 0
      PASS
  ...                                   (21 tests, each ends in PASS)
  PASS: all 21 vending machine tests passed

PRICES
  bev1 = 50 cents, bev2 = 75 cents, bev3 = 110 cents

CLOCK ASSUMPTION
  The design must be clocked with a 20-unit period (timescale 1ns/1ns, so
  20 ns). Every input pulse (20 units) is then seen on exactly one rising
  clock edge, and every output pulse (beverage, coin, coinReject) is one
  clock = 20 units wide. The testbench measures the clock period and the
  width of every output pulse and fails if either is not 20 units.

DESIGN NOTES
  - coinCounter has a clk port in addition to the suggested ports so the
    whole design uses one clock and is synthesizable.
  - A beverage selection without enough money is ignored and the money is
    kept. Cancel returns everything inserted. After a beverage, the change is
    returned largest coin first, one coin at a time, and the transaction ends
    (money total cleared). One beverage per transaction.
  - main accepts coins, selections and cancel only while it is idle AND no
    beverage pulse is on an output (accept = idle & ~sold). The beverage pulse
    is registered, so without the ~sold term a second selection in the clock
    right after a sale would get a second beverage.
  - main has two outputs beyond the suggested list, placed after them so the
    suggested port order is unchanged:
      busy        high while inputs are not accepted (sale, payout, clear)
      coinReject  20-unit pulse telling the coin hardware to return the coin
                  that was just inserted, instead of silently keeping it
    A coin is rejected while the machine is busy, when a beverage selection is
    accepted in the same clock (the sale's change is based on the balance
    before that coin), and when the balance is above 998 cents (no room for
    another quarter in the 10-bit counter, max 1023).
  - If cancel and a selection arrive in the same clock, cancel wins. If cancel
    and a coin arrive in the same clock, the coin is counted and refunded.
  - chgDispenser has a start input (one-clock pulse loads the amount on
    change) and a done output (one-clock pulse after the last coin). Reset is
    used only for initialization.
  - All edge-detect registers (previous coin/selection/cancel values) are
    cleared by reset.

TESTBENCH
  Each test checks beverages released, coins returned (count and
  largest-first order), coins rejected, done pulses, the balance left in the
  machine, and money conservation:
    start balance + inserted = beverage prices + change returned
                               + coins rejected + balance left
                               + balance cleared by reset
  Required cases: cancel after inserting money (T2, T5, T12), no beverage
  without enough money (T4, T9, T11), change dispensed in sequence (T7-T10),
  beverages dispensed with enough money (T6-T10, T13).
  Timing cases: second selection right after a sale (T14), coin right after a
  sale (T15), coin during payout (T16), selection + cancel in the same clock
  (T17), selection + coin in the same clock (T18), cancel + coin in the same
  clock (T19), reset in the middle of a transaction (T20), counter full (T21).

LIMITATIONS
  - Change is paid from an unlimited supply of quarters, dimes and nickels.
  - Prices must be multiples of 5 cents (all coins are multiples of 5).
