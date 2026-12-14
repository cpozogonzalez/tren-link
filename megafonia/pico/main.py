"""MicroPython, Pico 2 W. USB CDC -> resilient legacy BLE advertisements (PA v2 + Train Status v2)."""
import binascii
import bluetooth
import select
import sys
import time

ADV_INTERVAL_US = 25000
FRAME_DWELL_MS = 140
STATUS_DWELL_MS = 180
PASS_JITTER_MS = 35
PA_BROADCAST_MS = 120000
STATUS_BROADCAST_MS = 600000
STATUS_EVERY_N_PA_FRAMES = 4

radio = bluetooth.BLE()
radio.active(True)
poll = select.poll()
poll.register(sys.stdin, select.POLLIN)

frames = []
position = 0
pass_num = 0
pa_deadline = time.ticks_ms()

status_frame = None
status_deadline = time.ticks_ms()
tx_counter = 0

next_switch = time.ticks_ms()


def stop_pa():
    global frames, position, pass_num
    frames = []
    position = 0
    pass_num = 0
    if status_frame is None:
        try:
            radio.gap_advertise(None)
        except OSError:
            pass


def stop_status():
    global status_frame
    status_frame = None
    if not frames:
        try:
            radio.gap_advertise(None)
        except OSError:
            pass


def handle_line(line):
    global frames, position, pass_num, pa_deadline, status_frame, status_deadline, tx_counter, next_switch
    if not line:
        return
    if line == "TL?":
        print("TL2")
    elif line == "ST?":
        print("BUSY" if frames else "IDLE")
    elif line == "STOP":
        stop_pa()
        print("OK")
    elif line == "TSSTOP":
        stop_status()
        print("OK")
    elif line.startswith("TS "):
        try:
            body_raw = binascii.unhexlify(line[3:])
            if not 10 <= len(body_raw) <= 24 or body_raw[:4] != b"TL\x02\x05":
                raise ValueError()
            body = b"\xff\xff" + body_raw
            status_frame = b"\x02\x01\x06" + bytes((len(body) + 1, 255)) + body
            now = time.ticks_ms()
            status_deadline = time.ticks_add(now, STATUS_BROADCAST_MS)
            next_switch = now
            print("OK")
        except ValueError:
            print("ERROR")
    elif line.startswith("PA "):
        try:
            payload = binascii.unhexlify(line[3:])
            if not 4 < len(payload) <= 1754:
                raise ValueError()
            count = (len(payload) - 4 + 13) // 14
            new_frames = []
            for i in range(count):
                part = payload[4 + i * 14 : 4 + (i + 1) * 14]
                body = b"\xff\xffTL\x02\x04" + payload[:4] + bytes((i, count)) + part
                new_frames.append(b"\x02\x01\x06" + bytes((len(body) + 1, 255)) + body)
            frames = new_frames
            position = 0
            pass_num = 0
            tx_counter = 0
            now = time.ticks_ms()
            pa_deadline = time.ticks_add(now, PA_BROADCAST_MS)
            next_switch = now
            print("OK")
        except ValueError:
            print("ERROR")


while True:
    now = time.ticks_ms()
    if frames and time.ticks_diff(pa_deadline, now) <= 0:
        stop_pa()
    if status_frame is not None and time.ticks_diff(status_deadline, now) <= 0:
        stop_status()

    wait_ms = 20
    if frames or status_frame is not None:
        if time.ticks_diff(next_switch, now) <= 0:
            send_status_now = (status_frame is not None) and (
                (not frames) or (tx_counter % (STATUS_EVERY_N_PA_FRAMES + 1) == 0)
            )
            tx_counter += 1
            if send_status_now:
                try:
                    radio.gap_advertise(ADV_INTERVAL_US, adv_data=status_frame, connectable=False)
                except OSError:
                    pass
                dwell = STATUS_DWELL_MS
            else:
                count = len(frames)
                idx = position if (pass_num & 1) == 0 else (count - 1 - position)
                try:
                    radio.gap_advertise(ADV_INTERVAL_US, adv_data=frames[idx], connectable=False)
                except OSError:
                    pass
                position += 1
                dwell = FRAME_DWELL_MS
                if position >= count:
                    position = 0
                    pass_num += 1
                    dwell += PASS_JITTER_MS
            next_switch = time.ticks_add(now, dwell)
            wait_ms = dwell if dwell < 20 else 20
        else:
            rem = time.ticks_diff(next_switch, now)
            wait_ms = rem if rem < 20 else 20

    if poll.poll(wait_ms):
        handle_line(sys.stdin.readline().strip())
