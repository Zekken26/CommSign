# translator/frame_extractor.py
import io
import base64
import numpy as np
from PIL import Image
import mediapipe as mp
from .keypoint_visualizer import draw_keypoints_on_image

# Mediapipe Holistic config
_MP = mp.solutions.holistic

NUM_POSE = 33
NUM_FACE = 468
NUM_HAND = 21
DIM = 3
EXPECTED_FEATURE_DIM = (NUM_POSE + NUM_FACE + NUM_HAND * 2) * DIM  # 1629

def _make_holistic():
    # CRITICAL: Must match training configuration exactly!
    return _MP.Holistic(
    static_image_mode=False,
    model_complexity=1,  # Match training (was 0 - caused misalignment!)
    enable_segmentation=False,
    refine_face_landmarks=True,  # Match training (was False - caused misalignment!)
    # Removed smooth_landmarks - not used in training
    # Removed min_detection/tracking_confidence - use defaults to match training
)


def _landmarklist_to_flat(results):
    """
    Build 1629-length flat vector (normalized x,y,z in [0..1]) for pose, face, left, right.
    Use 0.0 for missing landmarks.
    """
    vec = []

    # pose
    if results.pose_landmarks:
        for lm in results.pose_landmarks.landmark:
            vec.extend([lm.x, lm.y, lm.z])
    else:
        vec.extend([0.0] * NUM_POSE * DIM)

    # face
    if results.face_landmarks:
        for lm in results.face_landmarks.landmark:
            vec.extend([lm.x, lm.y, lm.z])
    else:
        vec.extend([0.0] * NUM_FACE * DIM)

    # left hand
    if results.left_hand_landmarks:
        for lm in results.left_hand_landmarks.landmark:
            vec.extend([lm.x, lm.y, lm.z])
    else:
        vec.extend([0.0] * NUM_HAND * DIM)

    # right hand
    if results.right_hand_landmarks:
        for lm in results.right_hand_landmarks.landmark:
            vec.extend([lm.x, lm.y, lm.z])
    else:
        vec.extend([0.0] * NUM_HAND * DIM)

    arr = np.array(vec, dtype=np.float32)
    if arr.shape[0] != EXPECTED_FEATURE_DIM:
        corrected = np.zeros(EXPECTED_FEATURE_DIM, dtype=np.float32)
        valid = min(arr.shape[0], EXPECTED_FEATURE_DIM)
        corrected[:valid] = arr[:valid]
        arr = corrected
    return arr

def _landmarklist_to_pixel_arrays(results, img_w, img_h):
    """Return numpy arrays for visualization (pixel coords)."""
    pose_arr = None
    left_arr = None
    right_arr = None
    face_arr = None

    try:
        if results.pose_landmarks:
            pts = []
            for lm in results.pose_landmarks.landmark:
                vis = getattr(lm, 'visibility', 1.0)
                pts.append([lm.x * img_w, lm.y * img_h, vis])
            pose_arr = np.array(pts, dtype=np.float32)

        if results.left_hand_landmarks:
            pts = []
            for lm in results.left_hand_landmarks.landmark:
                pts.append([lm.x * img_w, lm.y * img_h, 1.0])
            left_arr = np.array(pts, dtype=np.float32)

        if results.right_hand_landmarks:
            pts = []
            for lm in results.right_hand_landmarks.landmark:
                pts.append([lm.x * img_w, lm.y * img_h, 1.0])
            right_arr = np.array(pts, dtype=np.float32)

        if results.face_landmarks:
            pts = []
            for lm in results.face_landmarks.landmark:
                # treat z as depth (not visibility)
                z = getattr(lm, 'z', 0.0)
                pts.append([lm.x * img_w, lm.y * img_h, z])
            face_arr = np.array(pts, dtype=np.float32)
    except Exception:
        # If anything goes wrong, return None arrays (visualizer will handle)
        pose_arr = pose_arr or None
        left_arr = left_arr or None
        right_arr = right_arr or None
        face_arr = face_arr or None

    return pose_arr, left_arr, right_arr, face_arr

def extract_keypoints_from_jpeg_base64(b64_img):
    """
    Input: base64 JPEG string
    Output: (1629-length np.float32 vector, PIL.Image annotated)
    """
    try:
        img_bytes = base64.b64decode(b64_img)
        img = Image.open(io.BytesIO(img_bytes)).convert("RGB")
        width, height = img.size
        
        # Optimization: resize for faster processing
        if width > 640 or height > 480:
            img = img.resize((640, 480), Image.BILINEAR)
        
        img_np = np.array(img)

        with _make_holistic() as holistic:
            results = holistic.process(img_np)

        flat = _landmarklist_to_flat(results)

        return flat.astype(np.float32), None

    except Exception as e:
        print(f"⚠️ Keypoint extraction error: {e}")
        return np.zeros(EXPECTED_FEATURE_DIM, dtype=np.float32), None
