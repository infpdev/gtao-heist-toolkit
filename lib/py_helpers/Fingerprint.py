import os

import cv2
import numpy as np
from helpers import prepare_image, resolve_dump_dir

tofind = (950, 155, 1335, 685)

parts = [
    [(482, 279, 482 + 102, 279 + 102), (0, 0)],
    [(627, 279, 627 + 102, 279 + 102), (1, 0)],
    [(482, 423, 482 + 102, 423 + 102), (0, 1)],
    [(627, 423, 627 + 102, 423 + 102), (1, 1)],
    [(482, 566, 482 + 102, 566 + 102), (0, 2)],
    [(627, 566, 627 + 102, 566 + 102), (1, 2)],
    [(482, 711, 482 + 102, 711 + 102), (0, 3)],
    [(627, 711, 627 + 102, 711 + 102), (1, 3)],
]


def dump_debug_scan_image(
    image, found_slots, searched_slots, brightness_map, scale=0.5
):
    """Helper debug renderer for slot detection results.

    Saves an annotated scan image that highlights searched slots and matched slots,
    including brightness value for each slot.
    """
    output_path = os.path.join(resolve_dump_dir(), "fingerprint_debug.png")

    # Create a copy of the image (already a NumPy array)
    debug_image = np.copy(image)
    found_set = set(found_slots)
    searched_set = set(searched_slots)

    for idx, part in enumerate(parts, start=1):
        if idx not in searched_set:
            continue

        box = part[0]
        box_scaled = tuple(int(v * scale) for v in box)
        x1, y1, x2, y2 = box_scaled

        # Choose color: lime green (0, 255, 0) for found, red (0, 0, 255) for not found
        # OpenCV uses BGR, so:
        # Green = (0, 255, 0) in BGR
        # Red = (0, 0, 255) in BGR
        color = (0, 255, 0) if idx in found_set else (0, 0, 255)

        # Draw rectangle
        cv2.rectangle(debug_image, (x1, y1), (x2, y2), color, 2)

        # Draw label text
        label_x = x1
        label_y = y1 - 15
        brightness = brightness_map.get(idx, 0)
        label_text = f"{idx} ({brightness:.0f})"

        # White text with black outline for better visibility
        cv2.putText(
            debug_image,
            label_text,
            (label_x, label_y),
            cv2.FONT_HERSHEY_SIMPLEX,
            0.5,
            (0, 0, 0),
            3,
        )  # Black outline
        cv2.putText(
            debug_image,
            label_text,
            (label_x, label_y),
            cv2.FONT_HERSHEY_SIMPLEX,
            0.5,
            color,
            2,
        )  # Colored text

    # Save using OpenCV (expects BGR)
    # Convert RGB → BGR for OpenCV save
    debug_image_bgr = cv2.cvtColor(debug_image, cv2.COLOR_RGB2BGR)
    cv2.imwrite(output_path, debug_image_bgr)


def is_in(img, subimg, threshold=0.65):
    """Return True when template match score is above threshold."""
    subimg_gray = cv2.cvtColor(np.array(subimg), cv2.COLOR_BGR2GRAY)
    res = cv2.matchTemplate(img, subimg_gray, cv2.TM_CCOEFF_NORMED)

    # Use minMaxLoc for faster single-match detection
    _, max_val, _, _ = cv2.minMaxLoc(res)
    return max_val >= threshold


def get_fingerprints(
    img=None, threshold=0.65, debug=False, should_capture_window=False
):
    """Detect candidate fingerprint slots from the prepared game frame.

    Returns:
        str: Comma-separated slot indices (for example, "1,3,4") when accepted matches exist.
        int: 100 when matches exist but all are already selected.
        int: 0 when no slot matches are found.
    """
    scale = 0.5
    img = prepare_image(
        image=img, scale=scale, should_capture_window=should_capture_window
    )
    if img is None:
        return 0

    # Scale fingerprint search region
    tofind_scaled = tuple(int(v * scale) for v in tofind)

    # Crop the search region using OpenCV
    sub0 = img[tofind_scaled[1] : tofind_scaled[3], tofind_scaled[0] : tofind_scaled[2]]

    # Resize using OpenCV
    new_w = round(sub0.shape[1] * 0.77)
    new_h = round(sub0.shape[0] * 0.77)
    sub0 = cv2.resize(sub0, (new_w, new_h))

    # Convert to grayscale
    sub0_gray = cv2.cvtColor(sub0, cv2.COLOR_RGB2GRAY)

    found_slots = []
    brightness_map = {}
    templates = []
    has_matches = False

    # first pass → collect brightness
    for idx, part in enumerate(parts, start=1):
        rect = part[0]
        rect_scaled = tuple(int(v * scale) for v in rect)

        # Crop template using OpenCV
        template = img[rect_scaled[1] : rect_scaled[3], rect_scaled[0] : rect_scaled[2]]

        gray_template = cv2.cvtColor(template, cv2.COLOR_RGB2GRAY)
        brightness = float(np.mean(gray_template))

        brightness_map[idx] = brightness
        templates.append((idx, template, brightness))

    # calculate dynamic baseline
    all_brightness = list(brightness_map.values())
    avg_brightness = np.mean(all_brightness)

    # brightest tiles are usually the selected ones
    brightness_cutoff = avg_brightness * 1.22

    for idx, template, brightness in templates:
        matched = is_in(sub0_gray, template, threshold=threshold)

        if matched:
            has_matches = True

        # reject unusually bright matched tiles
        if brightness > brightness_cutoff:
            continue

        if matched:
            found_slots.append(idx)

    if debug:
        dump_debug_scan_image(
            img, found_slots, range(1, len(parts) + 1), brightness_map, scale=scale
        )

    if has_matches and not found_slots:
        return 100  # special code for "matches found but all were too bright"

    if not found_slots:
        return 0

    ordered = sorted(found_slots)
    return ",".join(str(slot) for slot in ordered)


def main(debug=False):
    """Run fingerprint scan against live capture and return solver payload."""
    result = get_fingerprints(None, debug=debug, should_capture_window=True)
    return result


if __name__ == "__main__":
    img = None
    base_dir = os.path.dirname(__file__)
    # img_path = os.path.join(base_dir, "zCasinoTest.png")

    # img = cv2.imread(img_path)
    # BGR -> RGB
    # img = cv2.cvtColor(img, cv2.COLOR_BGR2RGB)

    # processed = prepare_image(scale=0.5, image=None, should_capture_window=True)
    # if processed is None:
    #     print("Failed to capture window for fingerprint scan.")

    res = get_fingerprints(img, debug=True, should_capture_window=True)
    print(f"Fingerprint scan result: {res}")
