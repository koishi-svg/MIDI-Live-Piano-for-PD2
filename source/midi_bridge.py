import mido
import os
import time

BASE_DIR = os.path.dirname(os.path.abspath(__file__))
EVENT_FILE = os.path.join(BASE_DIR, "midi_events.txt")

ports = mido.get_input_names()

print("MIDI Live Piano - 实时输入桥接")
print("--------------------------------")

if not ports:
    print("没有检测到 MIDI 设备！")
    input("按回车退出...")
    raise SystemExit

for i, name in enumerate(ports):
    print(f"[{i}] {name}")

try:
    choice = int(input("\n选择 MIDI 设备编号："))
    if choice < 0 or choice >= len(ports):
        raise ValueError
except ValueError:
    print("设备编号无效！")
    raise SystemExit

print(f"\n已连接：{ports[choice]}")

# 启动时清空旧事件
with open(EVENT_FILE, "w", encoding="ascii"):
    pass

print("通信桥接已启动，可以开始演奏。")
print("按 Ctrl+C 退出。\n")

try:
    with mido.open_input(ports[choice]) as midi:
        while True:
            for msg in midi.iter_pending():

                if msg.type == "note_on" and msg.velocity > 0:
                    event = f"N,{msg.note},{msg.velocity}\n"

                elif msg.type == "note_off" or (
                    msg.type == "note_on" and msg.velocity == 0
                ):
                    event = f"F,{msg.note}\n"

                else:
                    continue

                with open(EVENT_FILE, "a", encoding="ascii") as f:
                    f.write(event)
                    f.flush()

                print(event.strip())

            time.sleep(0.001)

except KeyboardInterrupt:
    print("\nMIDI 桥接已停止。")

