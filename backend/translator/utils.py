# api/utils.py
import os
import cv2
import numpy as np
from pathlib import Path
import mediapipe as mp
import tensorflow as tf

# --- copy constants from training ---
MAX_FRAMES = 40
SAMPLE_RATE = 2
NUM_POSE = 33
NUM_FACE = 468
NUM_HAND = 21
DIM = 3
EXPECTED_FEATURE_DIM = (NUM_POSE + NUM_FACE + NUM_HAND * 2) * DIM

mp_holistic = mp.solutions.holistic

def extract_landmarks_from_results(results):
    frame_vector = []
    # Pose
    if results.pose_landmarks:
        for lm in results.pose_landmarks.landmark:
            frame_vector.extend([lm.x, lm.y, lm.z])
    else:
        frame_vector.extend([0.0] * NUM_POSE * DIM)
    # Face
    if results.face_landmarks:
        for lm in results.face_landmarks.landmark:
            frame_vector.extend([lm.x, lm.y, lm.z])
    else:
        frame_vector.extend([0.0] * NUM_FACE * DIM)
    # Left hand
    if results.left_hand_landmarks:
        for lm in results.left_hand_landmarks.landmark:
            frame_vector.extend([lm.x, lm.y, lm.z])
    else:
        frame_vector.extend([0.0] * NUM_HAND * DIM)
    # Right hand
    if results.right_hand_landmarks:
        for lm in results.right_hand_landmarks.landmark:
            frame_vector.extend([lm.x, lm.y, lm.z])
    else:
        frame_vector.extend([0.0] * NUM_HAND * DIM)

    vec = np.array(frame_vector, dtype=np.float32)
    if vec.shape[0] != EXPECTED_FEATURE_DIM:
        corrected = np.zeros(EXPECTED_FEATURE_DIM, dtype=np.float32)
        valid_len = min(len(vec), EXPECTED_FEATURE_DIM)
        corrected[:valid_len] = vec[:valid_len]
        vec = corrected
    return vec

def process_video_to_sequence(video_path, max_frames=MAX_FRAMES, sample_rate=SAMPLE_RATE):
    cap = cv2.VideoCapture(str(video_path))
    if not cap.isOpened():
        raise RuntimeError("Cannot open video: " + str(video_path))

    seq = []
    with mp_holistic.Holistic(static_image_mode=False,
                              model_complexity=1,
                              enable_segmentation=False,
                              refine_face_landmarks=True) as holistic:
        frame_idx = 0
        sampled_idx = 0
        success, frame = cap.read()
        while success:
            if frame_idx % sample_rate == 0:
                try:
                    image = cv2.cvtColor(frame, cv2.COLOR_BGR2RGB)
                    image.flags.writeable = False
                    results = holistic.process(image)
                    vec = extract_landmarks_from_results(results)
                    seq.append(vec)
                    sampled_idx += 1
                    if sampled_idx >= max_frames:
                        break
                except Exception:
                    # skip frames with errors
                    pass
            frame_idx += 1
            success, frame = cap.read()
    cap.release()

    if len(seq) == 0:
        # return zeroed sequence (so model gets consistent input)
        seq = np.zeros((max_frames, EXPECTED_FEATURE_DIM), dtype=np.float32)
    else:
        seq = np.array(seq, dtype=np.float32)
        if seq.shape[0] < max_frames:
            pad_len = max_frames - seq.shape[0]
            pad = np.zeros((pad_len, seq.shape[1]), dtype=np.float32)
            seq = np.vstack([seq, pad])
        elif seq.shape[0] > max_frames:
            seq = seq[:max_frames]

    return seq.astype(np.float32)

# --- TFLite inference wrapper ---
class TFLiteSignModel:
    def __init__(self, tflite_path, labels_path=None):
        self.interpreter = tf.lite.Interpreter(model_path=str(tflite_path), num_threads=12)
        self.interpreter.allocate_tensors()
        self.input_details = self.interpreter.get_input_details()
        self.output_details = self.interpreter.get_output_details()
        # load labels
        self.labels = []
        if labels_path and Path(labels_path).exists():
            with open(labels_path, 'r', encoding='utf-8') as f:
                self.labels = [l.strip() for l in f.readlines() if l.strip()]

    def predict(self, seq):
        """
        seq: np array (MAX_FRAMES, EXPECTED_FEATURE_DIM) float32
        returns: list of (label, prob) sorted desc
        """
        # Normalize same as training: (x - 0.5)
        seq = (seq.astype(np.float32) - 0.5).reshape(1, MAX_FRAMES, EXPECTED_FEATURE_DIM)
        # prepare input
        inp_idx = self.input_details[0]['index']
        # If interpreter expects different dtype, cast:
        inp_dtype = self.input_details[0]['dtype']
        seq_input = seq.astype(inp_dtype)
        self.interpreter.set_tensor(inp_idx, seq_input)
        self.interpreter.invoke()
        out = self.interpreter.get_tensor(self.output_details[0]['index'])
        probs = out.reshape(-1)
        # build label → prob
        results = []
        for i, p in enumerate(probs):
            label = self.labels[i] if i < len(self.labels) else str(i)
            results.append((label, float(p)))
        results = sorted(results, key=lambda x: x[1], reverse=True)
        return results
