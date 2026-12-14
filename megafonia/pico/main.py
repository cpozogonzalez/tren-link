"""MicroPython, Pico 2 W. USB CDC -> legacy BLE advertisements."""
import bluetooth
import sys
import time
import select
import binascii

radio = bluetooth.BLE()
radio.active(True)
poll = select.poll()
poll.register(sys.stdin, select.POLLIN)
frames = []
position = 0
deadline = time.ticks_ms()
while True:
    if poll.poll(10):
        line = sys.stdin.readline().strip()
        if line == "TL?":
            print("TL2")
        elif line == "STOP":
            frames = []
            radio.gap_advertise(None)
            print("OK")
        elif line.startswith("PA "):
            try:
                payload = binascii.unhexlify(line[3:])
                if not 4 < len(payload) <= 1754:
                    raise ValueError()
                count = (len(payload) - 4 + 13) // 14
                frames = []
                for i in range(count):
                    part = payload[4+i*14:4+(i+1)*14]
                    body = b'\xff\xffTL\x02\x04' + payload[:4] + bytes((i,count)) + part
                    frames.append(b'\x02\x01\x06' + bytes((len(body)+1,255)) + body)
                position = 0
                deadline = time.ticks_add(time.ticks_ms(), 90000)
                print("OK")
            except ValueError:
                print("ERROR")
    if frames:
        if time.ticks_diff(deadline,time.ticks_ms()) <= 0:
            radio.gap_advertise(None)
            frames = []
        else:
            radio.gap_advertise(40000, adv_data=frames[position], connectable=False)
            position = (position+1) % len(frames)
            time.sleep_ms(120)
