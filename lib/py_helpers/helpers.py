import ctypes
import os
import sys
import traceback

import cv2
import mss
import numpy as np
import win32gui
import win32ui
from gta_helpers import get_gta, get_gta_monitor, write_crash_log

dpi_awareness_set = False


def log_exception(exc_type, exc_value, exc_tb):
    write_crash_log("".join(traceback.format_exception(exc_type, exc_value, exc_tb)))


try:
    ctypes.windll.user32.SetProcessDpiAwarenessContext(ctypes.c_void_p(-4))
    dpi_awareness_set = True
except Exception:  # noqa: BLE001
    write_crash_log(
        "Failed to enable Per-Monitor DPI Awareness v2.\n" + traceback.format_exc()
    )


def runtime_dir():
    if getattr(sys, "frozen", False):
        return os.path.dirname(sys.executable)
    return os.path.dirname(__file__)


def resolve_dump_dir():
    return os.path.abspath(os.path.join(runtime_dir(), "..", "dump"))


def prepare_detection_image(scale=1.0, img=None):
    if img is None:
        with mss.mss() as sct:
            # Capture the entire screen
            monitor = get_gta_monitor(sct) or sct.monitors[1]  # Primary monitor
            screenshot = sct.grab(monitor)
            img = np.array(screenshot)
            # mss returns BGRA, convert to RGB
            img = cv2.cvtColor(img, cv2.COLOR_BGRA2RGB)

    h, w = img.shape[:2]
    aspect = w / h

    # 16:9 aspect ratio
    target_aspect = 16 / 9
    target_w = int(h * target_aspect)

    # ultrawide (wider than 16:9) -> crop centered 16:9 region
    if aspect > target_aspect:
        # For 21:9, 32:9, etc. - crop the sides
        x1 = (w - target_w) // 2
        x2 = x1 + target_w
        img = img[:, x1:x2]

    # 16:10 / 5:4 (taller than 16:9) -> add black borders to the sides
    elif aspect < target_aspect:
        # Calculate how much width we need to add to reach 16:9
        new_w = int(h * target_aspect)
        pad_total = new_w - w

        if pad_total > 0:
            pad_left = pad_total // 2
            # pad_right = pad_total - pad_left

            # Create black canvas (16:9)
            canvas = np.zeros((h, new_w, img.shape[2]), dtype=img.dtype)

            # Place original image in the center
            canvas[:, pad_left : pad_left + w] = img

            img = canvas

    # If exactly 16:9, no changes needed

    # normalize to virtual 1920x1080
    img = cv2.resize(img, (int(1920 * scale), int(1080 * scale)))

    return img


def dump_debug_image(search_img: np.ndarray, debug_regions) -> None:
    if search_img is None:
        return

    output_path = os.path.join(resolve_dump_dir(), "anchorDebug.png")

    # Create a copy of the image to draw on
    if len(search_img.shape) == 2:
        # Grayscale -> convert to RGB (3 channels)
        canvas = cv2.cvtColor(search_img.astype(np.uint8), cv2.COLOR_GRAY2RGB)
    else:
        canvas = search_img.astype(np.uint8).copy()

    # Color mapping for string names to BGR (OpenCV format)
    color_map = {
        "red": (0, 0, 255),
        "green": (0, 255, 0),
        "blue": (255, 0, 0),
        "yellow": (0, 255, 255),
        "cyan": (255, 255, 0),
        "magenta": (255, 0, 255),
        "white": (255, 255, 255),
        "black": (0, 0, 0),
        "orange": (0, 165, 255),
        "purple": (128, 0, 128),
        "lime": (0, 255, 0),
    }

    for label, region, color in debug_regions:
        x1, y1, x2, y2 = [int(v) for v in region]

        # Get BGR color (default to white if color name not found)
        bgr_color = color_map.get(color.lower(), (255, 255, 255))

        # Draw rectangle
        cv2.rectangle(canvas, (x1, y1), (x2, y2), bgr_color, 2)

        # Draw label text with black outline for visibility
        text_x = x1 + 4
        text_y = max(0, y1 - 12)

        # Black outline
        cv2.putText(
            canvas, label, (text_x, text_y), cv2.FONT_HERSHEY_SIMPLEX, 0.5, (0, 0, 0), 3
        )
        # Colored text
        cv2.putText(
            canvas, label, (text_x, text_y), cv2.FONT_HERSHEY_SIMPLEX, 0.5, bgr_color, 1
        )

    # Convert RGB to BGR for OpenCV save
    canvas_bgr = cv2.cvtColor(canvas, cv2.COLOR_RGB2BGR)
    cv2.imwrite(output_path, canvas_bgr)


def is_black_area_present_ledge_grab(
    search_img: np.ndarray = None, scale: float = 0.5
) -> bool:

    if search_img is None:
        search_img = prepare_detection_image(scale)

    h, w = search_img.shape[:2]

    x1 = int(w * 0.35)
    y1 = int(h * 0.35)
    x2 = int(w * 0.65)
    y2 = int(h * 0.65)

    roi = search_img[y1:y2, x1:x2]

    # Must be very dark
    if np.mean(roi) > 15:
        return False

    # Must be essentially a single color
    return np.max(roi) - np.min(roi) < 3


def capture_window():
    """Capture the GTA V client area by matching the process executable
    instead of the window title. Returns an RGB numpy array or None."""
    if not dpi_awareness_set:
        return None

    hwnd, _ = get_gta()

    if hwnd is None:
        # write_debug_log("GTA window not found for capture.")
        return None

    left, top, right, bottom = win32gui.GetClientRect(hwnd)
    left, top = win32gui.ClientToScreen(hwnd, (left, top))
    right, bottom = win32gui.ClientToScreen(hwnd, (right, bottom))
    width = right - left
    height = bottom - top

    if width <= 0 or height <= 0:
        return None

    hwnd_dc = win32gui.GetWindowDC(hwnd)
    mfc_dc = win32ui.CreateDCFromHandle(hwnd_dc)
    save_dc = mfc_dc.CreateCompatibleDC()

    save_bitmap = win32ui.CreateBitmap()
    save_bitmap.CreateCompatibleBitmap(mfc_dc, width, height)
    save_dc.SelectObject(save_bitmap)

    try:
        if not ctypes.windll.user32.PrintWindow(hwnd, save_dc.GetSafeHdc(), 2):
            return None

        bmp_info = save_bitmap.GetInfo()
        bmp = np.frombuffer(save_bitmap.GetBitmapBits(True), dtype=np.uint8)
        bmp.shape = (bmp_info["bmHeight"], bmp_info["bmWidth"], 4)
        # write_debug_log("Captured GTA window")
        return cv2.cvtColor(bmp, cv2.COLOR_BGRA2RGB)

    finally:
        win32gui.DeleteObject(save_bitmap.GetHandle())
        save_dc.DeleteDC()
        mfc_dc.DeleteDC()
        win32gui.ReleaseDC(hwnd, hwnd_dc)


def prepare_image(
    image=None, scale: float = 0.5, should_capture_window: bool = False
) -> np.ndarray:
    """Normalize input frame into RGB numpy array at requested scale.
    Captures the GTA window if GTA is focused, otherwise uses the full screen."""
    if image is None:
        # Capture only the target app window (tooltip-free) instead of the
        # full screen. Falls back to the old full-screen pipeline if the
        # window capture fails for any reason (window closed/minimized/etc).
        # write_debug_log(f"Should capture window: {should_capture_window}")
        if should_capture_window:
            image = capture_window()
        if image is None:
            image = prepare_detection_image(scale)
        else:
            image = prepare_detection_image(scale, image)
    else:
        if not isinstance(image, np.ndarray):
            image = np.array(image)

        if image is None or image.size == 0:
            return None

        if image.ndim == 3 and image.shape[2] == 4:
            image = image[:, :, :3]

        # normalize externally supplied images too
        image = prepare_detection_image(scale, image)

    if image is None or image.size == 0:
        return None

    if image.ndim == 3 and image.shape[2] == 4:
        image = image[:, :, :3]

    return image
