import ctypes
import os
import struct
import subprocess
import sys
import threading
import tkinter as tk
import traceback

# Build:
# py -m nuitka --onefile --windows-uac-admin --assume-yes-for-downloads --enable-plugin=tk-inter --windows-console-mode=disable --include-windows-runtime-dlls=yes --output-filename=NoSave-PS-Xbox.exe "NoSave-PS-Xbox.py"


def ensure_admin():
    if ctypes.windll.shell32.IsUserAnAdmin():
        return
    params = subprocess.list2cmdline(sys.argv)
    ctypes.windll.shell32.ShellExecuteW(None, "runas", sys.executable, params, None, 1)
    sys.exit()


ensure_admin()

NOSAVE_REMOTE_IP = "192.81.241.171"
FILTER_STR = f"ip.DstAddr == {NOSAVE_REMOTE_IP}"


class WinDivertWrapper:
    """ctypes bindings for WinDivert.dll, plus a manual RST builder."""

    def __init__(self, filter_str, layer=0):
        self.filter_str = filter_str
        self.layer = layer
        self.handle = 0
        self.running = False
        self.dll = None

    def open(self):
        if getattr(sys, "frozen", False):
            script_dir = os.path.dirname(sys.executable)
        else:
            script_dir = os.path.dirname(os.path.abspath(__file__))

        try:
            os.add_dll_directory(script_dir)
        except (AttributeError, OSError):
            os.environ["PATH"] = script_dir + os.pathsep + os.environ.get("PATH", "")

        dll_paths = [
            os.path.join(script_dir, "WinDivert.dll"),
            os.path.join(script_dir, "WinDivert64.dll"),
            os.path.join(os.getcwd(), "WinDivert.dll"),
            os.path.join(os.getcwd(), "WinDivert64.dll"),
        ]
        dll_path = next((p for p in dll_paths if os.path.exists(p)), None)

        if not dll_path:
            try:
                self.dll = ctypes.WinDLL("WinDivert.dll")
            except Exception:  # noqa: BLE001
                raise FileNotFoundError(f"WinDivert.dll not found. Tried: {dll_paths}")
        else:
            try:
                self.dll = ctypes.WinDLL(dll_path)
            except Exception as e:  # noqa: BLE001
                raise FileNotFoundError(f"Failed to load {dll_path}: {e}")

        self.dll.WinDivertOpen.argtypes = [
            ctypes.c_char_p,
            ctypes.c_uint,
            ctypes.c_int,
            ctypes.c_ulonglong,
        ]
        self.dll.WinDivertOpen.restype = ctypes.c_void_p

        self.dll.WinDivertRecv.argtypes = [
            ctypes.c_void_p,
            ctypes.c_void_p,
            ctypes.c_uint,
            ctypes.POINTER(ctypes.c_uint),
            ctypes.c_void_p,
        ]
        self.dll.WinDivertRecv.restype = ctypes.c_bool

        self.dll.WinDivertSend.argtypes = [
            ctypes.c_void_p,
            ctypes.c_void_p,
            ctypes.c_uint,
            ctypes.POINTER(ctypes.c_uint),
            ctypes.c_void_p,
        ]
        self.dll.WinDivertSend.restype = ctypes.c_bool

        self.dll.WinDivertHelperCalcChecksums.argtypes = [
            ctypes.c_void_p,
            ctypes.c_uint,
            ctypes.c_void_p,
            ctypes.c_uint,
        ]
        self.dll.WinDivertHelperCalcChecksums.restype = ctypes.c_bool

        self.dll.WinDivertClose.argtypes = [ctypes.c_void_p]
        self.dll.WinDivertClose.restype = ctypes.c_bool

        self.handle = self.dll.WinDivertOpen(
            self.filter_str.encode("utf-8"), self.layer, 0, 0
        )
        if not self.handle:
            raise RuntimeError(
                f"Failed to open WinDivert handle for filter: {self.filter_str}"
            )

        self.running = True
        return self

    def recv(self):
        if not self.handle or not self.running:
            return None

        packet = ctypes.create_string_buffer(65535)
        packet_len = ctypes.c_uint(0)
        addr = ctypes.create_string_buffer(40)

        result = self.dll.WinDivertRecv(
            self.handle, packet, ctypes.sizeof(packet), ctypes.byref(packet_len), addr
        )
        if result and packet_len.value > 0:
            return (packet.raw[: packet_len.value], addr.raw)
        return None

    def send(self, packet_data, addr_data):
        if not self.handle or not self.running:
            return False
        packet_len = ctypes.c_uint(len(packet_data))
        addr = ctypes.create_string_buffer(addr_data)
        return self.dll.WinDivertSend(
            self.handle, packet_data, packet_len, ctypes.byref(packet_len), addr
        )

    def send_rst(self, packet_data, addr_data):
        """Spoof a TCP RST back to the sender so the connection dies immediately
        instead of the caller waiting out a timeout."""
        try:
            if len(packet_data) < 40:
                return False

            ip_header = packet_data[:20]
            if ip_header[9] != 6:  # not TCP
                return False

            ip_header_len = (ip_header[0] & 0x0F) * 4
            if len(packet_data) < ip_header_len + 20:
                return False

            src_ip = struct.unpack("!I", ip_header[12:16])[0]
            dst_ip = struct.unpack("!I", ip_header[16:20])[0]

            tcp_header = packet_data[ip_header_len : ip_header_len + 20]
            src_port = struct.unpack("!H", tcp_header[0:2])[0]
            dst_port = struct.unpack("!H", tcp_header[2:4])[0]
            seq_num = struct.unpack("!I", tcp_header[4:8])[0]
            ack_num = struct.unpack("!I", tcp_header[8:12])[0]

            rst_ip = bytearray(20)
            rst_ip[0] = 0x45
            struct.pack_into("!H", rst_ip, 2, 40)
            struct.pack_into("!H", rst_ip, 6, 0x4000)
            rst_ip[8] = 64
            rst_ip[9] = 6
            struct.pack_into("!I", rst_ip, 12, dst_ip)  # swapped: we're replying
            struct.pack_into("!I", rst_ip, 16, src_ip)

            rst_tcp = bytearray(20)
            struct.pack_into("!H", rst_tcp, 0, dst_port)
            struct.pack_into("!H", rst_tcp, 2, src_port)
            struct.pack_into("!I", rst_tcp, 4, ack_num)
            struct.pack_into("!I", rst_tcp, 8, seq_num + 1)
            rst_tcp[12] = 0x50
            rst_tcp[13] = 0x14  # RST + ACK

            rst_packet = rst_ip + rst_tcp
            self.dll.WinDivertHelperCalcChecksums(rst_packet, len(rst_packet), None, 0)

            addr = ctypes.create_string_buffer(addr_data)
            packet_len = ctypes.c_uint(len(rst_packet))
            result = self.dll.WinDivertSend(
                self.handle, rst_packet, packet_len, ctypes.byref(packet_len), addr
            )
            return bool(result)
        except Exception:  # noqa: BLE001
            return False

    def close(self):
        self.running = False
        if self.handle:
            self.dll.WinDivertClose(self.handle)
            self.handle = 0

    def __iter__(self):
        return self

    def __next__(self):
        result = self.recv()
        if result is None:
            raise StopIteration
        return result


class Blocker:
    """Owns two WinDivert handles - one for this machine's own traffic, one
    for anything routed through it (hotspot clients) - and drops matching
    packets on both."""

    def __init__(self):
        self.divert_own = None
        self.divert_forward = None
        self.thread_own = None
        self.thread_forward = None
        self.running = False
        self.dropped = 0
        self.error = None
        self._lock = threading.Lock()

    def start(self):
        if self.running:
            return
        self.running = True
        self.dropped = 0
        self.error = None

        self.thread_own = threading.Thread(
            target=self._run, args=(0, "divert_own"), daemon=True
        )
        self.thread_forward = threading.Thread(
            target=self._run, args=(1, "divert_forward"), daemon=True
        )
        self.thread_own.start()
        self.thread_forward.start()

    def stop(self):
        if not self.running:
            return
        self.running = False

        for attr in ("divert_own", "divert_forward"):
            d = getattr(self, attr)
            if d is not None:
                try:
                    d.close()
                except Exception:  # noqa: BLE001, S110
                    pass

        if self.thread_own:
            self.thread_own.join(timeout=2)
        if self.thread_forward:
            self.thread_forward.join(timeout=2)

    def _run(self, layer, attr_name):
        try:
            divert = WinDivertWrapper(FILTER_STR, layer=layer)
            divert.open()
            setattr(self, attr_name, divert)
        except Exception as e:  # noqa: BLE001
            traceback.print_exc()
            self.error = f"{attr_name}: {e}"
            self.running = False
            setattr(self, attr_name, None)
            return

        try:
            for packet, addr in divert:
                with self._lock:
                    self.dropped += 1
                divert.send_rst(packet, addr)
        except Exception:  # noqa: BLE001, S110
            pass  # expected when stop() closes the handle mid-recv
        finally:
            try:
                divert.close()
            except Exception:  # noqa: BLE001, S110
                pass
            setattr(self, attr_name, None)

    def dropped_count(self):
        with self._lock:
            return self.dropped


class App:
    BG = "#292828"
    FG = "#e0e0e0"
    GREEN = "#4caf50"
    RED = "#f44336"
    ACCENT = "#4b4b4b"
    ACCENT_HOVER = "#5c5c5c"

    def __init__(self):
        self.blocker = Blocker()
        self.root = tk.Tk()
        self.root.title("NoSave Blocker")
        self.root.resizable(False, False)
        self.root.configure(bg=self.BG)

        frame = tk.Frame(self.root, padx=20, pady=20, bg=self.BG)
        frame.pack()

        tk.Label(
            frame,
            text=NOSAVE_REMOTE_IP,
            font=("Segoe UI", 10, "bold"),
            bg=self.BG,
            fg=self.FG,
        ).pack()

        self.toggle_btn = tk.Button(
            frame,
            text="Enable",
            width=16,
            command=self.toggle,
            bg=self.ACCENT,
            fg=self.FG,
            activebackground=self.ACCENT_HOVER,
            activeforeground=self.FG,
            relief="flat",
            bd=0,
            highlightthickness=0,
            cursor="hand2",
            pady=6,
        )
        self.toggle_btn.pack(pady=(10, 6))

        self.status_label = tk.Label(
            frame,
            text="● NoSave Disabled",
            font=("Segoe UI", 9, "bold"),
            bg=self.BG,
            fg=self.RED,
        )
        self.status_label.pack()

        self.count_label = tk.Label(
            frame, text="", font=("Segoe UI", 8), bg=self.BG, fg="#888888"
        )
        self.count_label.pack()

        self.root.protocol("WM_DELETE_WINDOW", self.on_close)
        self._tick()

    def toggle(self):
        if self.blocker.running:
            self.blocker.stop()
            self.toggle_btn.config(text="Enable")
        else:
            self.blocker.start()
            self.toggle_btn.config(text="Disable")

    def _tick(self):
        if self.blocker.running:
            self.status_label.config(text="● NoSave Enabled", fg=self.GREEN)
            self.count_label.config(
                text=f"{self.blocker.dropped_count()} packets dropped"
            )
        elif self.blocker.error:
            self.status_label.config(text="● Error", fg=self.RED)
            self.count_label.config(text=self.blocker.error)
            self.toggle_btn.config(text="Enable")
        else:
            self.status_label.config(text="● NoSave Disabled", fg=self.RED)
            self.count_label.config(text="")
        self.root.after(300, self._tick)

    def on_close(self):
        self.blocker.stop()
        self.root.destroy()

    def run(self):
        self.root.mainloop()


if __name__ == "__main__":
    try:
        App().run()
    except Exception:  # noqa: BLE001
        traceback.print_exc()
        input("\nCrashed - press Enter to exit...")
