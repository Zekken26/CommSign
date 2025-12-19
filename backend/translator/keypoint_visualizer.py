# translator/keypoint_visualizer.py
from PIL import Image, ImageDraw

POSE_CONN = [
    (11, 13), (13, 15), (12, 14), (14, 16),
    (11, 12), (23, 24), (23, 25), (24, 26)
]

HAND_CONN = [
    (0,1),(1,2),(2,3),(3,4),
    (0,5),(5,6),(6,7),(7,8),
    (0,9),(9,10),(10,11),(11,12),
    (0,13),(13,14),(14,15),(15,16),
    (0,17),(17,18),(18,19),(19,20)
]

FACE_CONN_SAMPLE = []  # optional: add face connections if needed


def _to_int(pt):
    # safe conversion for (x,y,vis) where pt may be numpy or list
    try:
        return (int(pt[0]), int(pt[1]))
    except Exception:
        return (0, 0)


def draw_keypoints_on_image(image: Image.Image, pose=None, left_hand=None, right_hand=None, face=None):
    """
    Draws pose + hands + optional face keypoints on a copy of PIL image.
    Inputs:
      - image: PIL.Image (RGB)
      - pose: (33,3) array-like or None  -> (x_px, y_px, visibility)
      - left_hand/right_hand: (21,3) array-like or None -> (x_px, y_px, vis)
      - face: (468,3) array-like or None -> (x_px, y_px, z)  (we treat z not visibility)
    Returns: new PIL.Image with overlays
    """
    img = image.copy()
    draw = ImageDraw.Draw(img)

    # Pose connections
    if pose is not None:
        try:
            for (i, j) in POSE_CONN:
                if pose[i][2] > 0.3 and pose[j][2] > 0.3:
                    draw.line([_to_int(pose[i]), _to_int(pose[j])], width=3)
        except Exception:
            pass

        # pose dots
        try:
            for x, y, vis in pose:
                if vis > 0.3:
                    xi, yi = int(x), int(y)
                    draw.ellipse((xi-5, yi-5, xi+5, yi+5))
        except Exception:
            pass

    # Hands
    def _draw_hand(kp):
        if kp is None:
            return
        try:
            for a, b in HAND_CONN:
                if kp[a][2] > 0.3 and kp[b][2] > 0.3:
                    draw.line([_to_int(kp[a]), _to_int(kp[b])], width=3)
            for x, y, vis in kp:
                if vis > 0.3:
                    xi, yi = int(x), int(y)
                    draw.ellipse((xi-4, yi-4, xi+4, yi+4))
        except Exception:
            pass

    _draw_hand(left_hand)
    _draw_hand(right_hand)

    # Face: draw small dots (face landmarks are many, skip connections by default)
    if face is not None:
        try:
            for x, y, z in face:
                # we don't have visibility for face; roughly plot
                xi, yi = int(x), int(y)
                draw.ellipse((xi-2, yi-2, xi+2, yi+2))
        except Exception:
            pass

    return img
