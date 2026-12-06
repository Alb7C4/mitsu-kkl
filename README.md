# mitsu-kkl

**MUT-II diagnostics for 1990s Mitsubishi engine ECUs over a cheap VAG "KKL" USB cable.**

*[Polski](README.pl.md) · full manual in Polish: [INSTRUKCJA.md](INSTRUKCJA.md)*

Many late-90s Mitsubishi cars only talk Mitsubishi's own MUT-II protocol: 5-baud init to
address 0x00, then 15625 baud, and only while OBD pin 1 is grounded. Most generic scan tools
never get an answer. This project talks to such an ECU from a PC through the simplest
USB-to-K-line cable, and adds a probe that tries many init methods, speeds and addresses
and logs every byte, for cars where nobody knows what works.

**Especially useful for 1998–1999 model years**, whose engine ECU most scan tools cannot talk to.
Developed and tested on a **Mitsubishi Eclipse 1998 2.0 16V 4G63 (EU)**, engine ECU ID `E4 3A`.

## What's inside

| tool | what it does |
|---|---|
| **`mut_gui`** | Live data viewer: any of the 190+ readable PIDs with your own names and conversions, change highlighting, min/max, CSV recording, fault code view, PID list profiles, automatic reconnect, automatic choice between the MUT-II (0x00) and OBD-II (0x33) init. |
| **`kkl_probe`** | Command-line probe: self-test of the cable, MUT-II / ISO 9141-2 / KWP2000 slow and fast init / DSM 1953 baud, address scans, a full test matrix, fault code reading. Every run is logged byte by byte with timestamps. |

Both tools are **read-only by design** (see [Safety](#safety)).

## Hardware

- **The cheapest VAG KKL cable** (sold as "VAG KKL 409.1" / "VAG-COM 409.1 KKL"): just a USB-UART chip and a K-line transceiver, nothing else.
  Do **not** buy a "HEX" / "HEX-CAN" / VCDS clone, a K+CAN cable, or any interface with its own microcontroller or firmware:
  those talk their own protocol to the PC and cannot be driven bit by bit, so the MUT-II init at 15625 baud is impossible.
  - **FTDI FT232** works best (used through the FTDI D2XX driver; the only mode with bit-bang init and line error flags).
  - CH340, PL2303 or CP210x work through their COM port **if the chip can run 15625 baud and send a break**. Many old or fake PL2303 chips only do standard baud rates.
  - **ELM327 interfaces do not work**: they cannot do the MUT-II init at 15625 baud.
- **OBD pin 1 → ground (pin 4 or 5).** VAG cables don't wire pin 1, so add a wire, ideally with a switch.
  With pin 1 grounded and ignition on, the check-engine light starts blinking fault codes. That is normal: the ECU is in diagnostic mode.

OBD pins used: 7 = K-line, 16 = +12 V, 4/5 = ground, 1 = diagnostic mode.

## Download and run (Windows)

1. Get `mitsu-kkl-<version>-windows.zip` from **[Releases](../../releases)** and unzip it anywhere
   (on 32-bit Windows: `mitsu-kkl-<version>-windows-x86.zip`).
2. For an FTDI cable, install the FTDI driver (VCP + D2XX) from [ftdichip.com](https://ftdichip.com/drivers/). Windows often installs it by itself.
3. Plug the cable into the car, ground pin 1, switch the ignition on (engine may stay off).
4. Start **`mut_gui.exe`**, pick the cable in the *Interface* list (or leave *Automatic*), leave *ECU init* on *Auto*, press *Connect*.

The .exe files are not signed, so Windows SmartScreen may warn on first start ("More info" → "Run anyway").
Settings, PID definitions and logs are kept next to the .exe.

No car at hand? `mut_gui.exe --backend sim --sim mutlive --connect` runs a simulated ECU.

**Updates:** on start `mut_gui` asks GitHub in the background whether a newer release exists and, if so,
shows a bar with a link to the download page (download the zip and replace the files; your settings,
definitions and logs stay). The check runs on every start; nothing is shown when offline.
`kkl_probe info` prints the version and the same hint.

**Welcome window:** `mut_gui` shows a short plain-language introduction on every start (`welcome/en.md`,
`welcome/pl.md`), in Polish when Windows is set to Polish and in English otherwise (switchable in the window). "Don't show again" hides it until the next
version; the *About…* button opens it any time.

## ECU init: Auto, MUT-II 0x00, OBD-II 0x33

The *ECU init* list in `mut_gui` (and `--init auto|mut|obd` for `mut_gui` and `mut_web.py`) chooses how
the session with the engine ECU is opened:

| choice | what is sent | for |
|---|---|---|
| **Auto** (default) | 0x00 and 0x33 in turn until the ECU answers; after a dropped session it starts with the one that worked | any car |
| MUT-II 0x00 | 5-baud 0x00, the ECU answers `55 EF 85` at 15625 baud, no acknowledge | European 1990s cars, Evo 4–9; confirmed on the test car |
| OBD-II 0x33 | 5-baud 0x33 (ISO 9141-2), `55 KB1 KB2` at 10400 baud, `~KB2` acknowledge, then the same 1-byte MUT requests | US cars with OBD-II (e.g. 2G Eclipse / Talon, 3000GT); **not tested on a car** |

Why two: with a second cable and a Raspberry Pi Pico listening on the K-line we recorded what
**EvoScan** (3.1 and 2.6, OpenPort 1.3 mode with a KKL cable, ECU "EFI") sends. It always opens with the
OBD-II address **0x33** (its "DSM/3000GT/Eclipse MUTovrOBDII" option, which switches itself back on),
and the European 1998 ECU never answers it, while it answers 0x00 within 100 ms. That is why EvoScan
does not connect to this car and mitsu-kkl does. *Auto* covers both kinds of ECU. What EvoScan does
after a successful 0x33 init could not be seen, so the OBD-II path uses the standard ISO 9141-2
handshake at 10400 baud.

## Run from source

Tested with Python 3.14 on Windows 10.

```
pip install pyserial
pythonw mut_gui.py
python kkl_probe.py selftest
```

`build_exe.ps1` builds the two .exe files and the release zip with PyInstaller.
`build_exe32.ps1` does the same for 32-bit Windows (`...-windows-x86.zip`); it needs a 32-bit Python
(found via `py -0p`, or pass `-Python <path to python.exe>`).

## Web page (browser, phone)

`mut_web.py` shows the same live data as a web page, e.g. on a phone in the car:

```
python mut_web.py                                        # opens the browser at http://127.0.0.1:8080/
python mut_web.py --lan                                  # also reachable from a phone on the same Wi-Fi
python mut_web.py --backend sim --sim mutlive --connect  # demo without a car
python mut_web.py --init mut                             # only the MUT-II 0x00 init (default: auto)
```

PID list with names and conversions (the same definitions file as `mut_gui`), change highlighting,
min/max, fault codes, recording to a CSV file downloaded by the browser, Polish/English. With `--lan`
anyone on the same network can open the page: it can only read from the car, but it can rename PIDs.
The page (`web/`) talks to its server only through [web/API.md](web/API.md), so the
**Raspberry Pi Pico 2 W firmware** in [pico/](pico/README.md) serves the same page from its own
Wi-Fi network, with a K-line transceiver instead of a USB cable (MicroPython; tested on a PC with the
ECU simulator, not yet on the device). Schematic and parts list: [pico/hw](pico/hw/README.md).

**K-line sniffer:** `python tools/sniff_pico.py` turns a Raspberry Pi Pico (W) with MicroPython into a
listen-only K-line recorder ([pico/sniffer.py](pico/sniffer.py)): every edge of a K-line receiver output
with 1 µs resolution, decoded into 5-baud init frames (address, bit time) and bytes at 15625 / 10400 /
9600 / 1953 baud. `tools/sniff_ch340.py` does a simpler capture through a second KKL cable.

## kkl_probe quick reference

```
python kkl_probe.py info                     # cable chip, driver, all detected interfaces (sends nothing)
python kkl_probe.py selftest                 # is the cable powered from the OBD socket and hearing its own echo?
python kkl_probe.py scan [--full]            # try all init methods / speeds / addresses, ~2-5 min
python kkl_probe.py mut --addr 00 --repeat 100   # connect to the engine ECU and poll live values
python kkl_probe.py dtc                      # read fault code bytes
python kkl_probe.py report                   # summary of all attempts so far
```

Other commands: `listen`, `mutdump`, `iso`, `kwpfast`, `dsm`, `addrscan`, `clear`. Run `--help` on any command.
Results are ranked `NO_ECHO` < `SILENT` < `NOISE` < `SYNC` < `HANDSHAKE` < `DATA`; logs go to `logs/`.

## What was found on the test car

| 5-baud address | baud | sync bytes | ID (FE/FF) | pin 1 grounded | pin 1 open |
|---|---|---|---|---|---|
| **0x00 engine** | 15625 | `55 EF 85` | `E4 3A` | answers all 192 read requests 00–BF | silent |
| **0x04 unknown module** | 10400 | `55 73 85` | `B1 01` | answers | silent |
| 0x01–0x03, 0x05–0xFF | – | – | – | silent | – |
| ISO 9141-2 (0x33), KWP2000 fast init, DSM 1953 | – | – | – | silent | silent |

- No `~KB2` acknowledgement is needed after the sync bytes; each request is 1 byte, the answer is echo + 1 byte.
- Fault codes: PID `40/41` = active, `45/46` = stored, one bit per Mitsubishi code (bit 2 = 13, bit 3 = 14, bit 5 = 21, bit 9 = 25 confirmed).
- Erasing codes with MUT `0xCA` does **not** work on this ECU; disconnecting the battery does.
- The PID map built so far (coolant, intake air, timing, idle target, injector pulse, fuel trims, throttle flags…) is in [PID_znaczenia.md](PID_znaczenia.md) (Polish) and ships as names/conversions in the PID definitions file.
- Addresses 00–7F match the [EvoEcu MUT request list](https://evoecu.logic.net/wiki/MUT_Requests) (not shifted); fault code layout and 80–BF differ.
- EvoScan 3.1 and 2.6 open the session with 0x33, which this ECU ignores, so they cannot connect (see [ECU init](#ecu-init-auto-mut-ii-0x00-obd-ii-0x33)).

Other Mitsubishi models of the same era may use the same init; results and PID meanings will differ per ECU.

## Safety

Only read requests can be sent: MUT `0x00–0xBF` and `0xFD–0xFF`, OBD/KWP services 01, 02, 03, 07, 09
plus session control. MUT `0xC0–0xFC` is blocked in code before anything reaches the K-line: on MUT-II
ECUs `0xCA` erases fault codes and `0xF1–0xFC` fire actuators or cut injectors. The only exception is
`kkl_probe.py clear --yes`, which sends `0xCA` to the engine ECU with the engine stopped.

Use at your own risk. This project is not affiliated with Mitsubishi Motors.

## More documentation

- [README.pl.md](README.pl.md): this description in Polish
- [INSTRUKCJA.md](INSTRUKCJA.md): full manual in Polish (every GUI function, all commands, test procedure)
- [PID_znaczenia.md](PID_znaczenia.md): PID meanings found on the test car (Polish)
- [mut2-ftdi-kkl-handoff.md](mut2-ftdi-kkl-handoff.md): background notes on MUT-II and the FTDI cable

## Sources

Protocol details and PID names were collected from these projects and pages, then checked on the test car:

- [niallm90/libftdimut](https://github.com/niallm90/libftdimut) and [libftdimut-example](https://github.com/niallm90/libftdimut-example): MUT-II over an FTDI chip (break-based 5-baud init to 0x00, 15625 baud, request/response format)
- [EvoEcu wiki – MUT Protocol](https://evoecu.logic.net/wiki/MUT_Protocol): init sequence, sync bytes `55 EF 85`, ECU ID requests
- [EvoEcu wiki – MUT Requests](https://evoecu.logic.net/wiki/MUT_Requests): request ID list and conversions, the reference for the PID map
- [MMCd datalogger](https://mmcdlogger.sourceforge.net/): early DSM protocol at 1953 baud (used for the `dsm` probe)
- [FTDI D2XX Programmer's Guide](https://ftdichip.com/document/programming-guides/): break, bit-bang, latency timer and line status on FT232 chips
- ISO 9141-2 and ISO 14230 (KWP2000): slow and fast init, key bytes, OBD framing

## License

[MIT](LICENSE)
