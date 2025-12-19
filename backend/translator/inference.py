# translator/inference.py
import os
import json
import numpy as np
import threading
from datetime import datetime

try:
    from tensorflow.lite.python.interpreter import Interpreter
except ImportError:
    from tensorflow.lite import Interpreter

# ------------------------
# Paths
# ------------------------
_MODEL_PATH = os.path.join(os.path.dirname(__file__), "model", "2model.tflite")
_LABELS_PATH = os.path.join(os.path.dirname(__file__), "model", "labels.json")

_interpreter = None
_lock = threading.Lock()
_labels = None

# ------------------------
# Load labels
# ------------------------
def _load_labels():
    global _labels
    if _labels is None:
        if os.path.exists(_LABELS_PATH):
            with open(_LABELS_PATH, "r", encoding="utf-8") as f:
                _labels = json.load(f)
            print(f"🔤 Loaded {len(_labels)} labels from labels.json")
        else:
            print("⚠️ labels.json not found.")
            _labels = None
    return _labels

# ------------------------
# Load TFLite interpreter
# ------------------------
def _load_interpreter():
    global _interpreter
    if _interpreter is None:
        with _lock:
            if _interpreter is None:
                print(f"🧠 Loading TFLite model: {_MODEL_PATH}")
                _interpreter = Interpreter(model_path=_MODEL_PATH, num_threads=12)
                _interpreter.allocate_tensors()
                print("✅ Model loaded and tensors allocated.")
                print("✅ Multi-threading: 12 threads enabled (6 cores / 12 logical processors)")
                _load_labels()
    return _interpreter

# Preload model at module initialization for faster predictions
print("🚀 Preloading model...")
_load_interpreter()
print("✅ Model ready for inference")

# ------------------------
# Predict sign from sequence
# ------------------------
def predict_sign(sequence):
    try:
        interp = _load_interpreter()
        inp = interp.get_input_details()[0]
        outp = interp.get_output_details()[0]
        expected_shape = tuple(inp["shape"])  # (1, 40, feature_dim)

        # Convert to float32 and add batch axis if needed
        arr = np.array(sequence, dtype=np.float32)
        if arr.ndim == 2:
            arr = arr[np.newaxis, ...]  # (1, T, F)

        # 🔥 Normalize (0–1 range → -0.5 to +0.5)
        arr = arr - 0.5

        # Pad / trim to expected shape
        batch, t_in, feat_in = expected_shape

        # Time dimension
        if arr.shape[1] < t_in:
            last = arr[:, -1:, :].repeat(t_in - arr.shape[1], axis=1)
            arr = np.concatenate([arr, last], axis=1)
        else:
            arr = arr[:, :t_in, :]

        # Feature dimension
        if arr.shape[2] < feat_in:
            pad = np.zeros((1, t_in, feat_in - arr.shape[2]), dtype=np.float32)
            arr = np.concatenate([arr, pad], axis=2)
        else:
            arr = arr[:, :, :feat_in]

        # Set tensor and run inference
        interp.set_tensor(inp["index"], arr)
        interp.invoke()
        output_data = interp.get_tensor(outp["index"])[0]

        # Sort top predictions
        topk_idx = np.argsort(output_data)[::-1][:3]
        topk_probs = [float(output_data[i]) for i in topk_idx]

        labels = _load_labels() 
        if labels is None:
            labels = {str(i): f"class_{i}" for i in range(len(output_data))}

        # Map idx to label safely (labels.json is a dict)
        def idx_to_label(i):
            if isinstance(labels, dict):
                return labels.get(str(i), f"class_{i}")
            elif isinstance(labels, list):
                return labels[i] if i < len(labels) else f"class_{i}"
            return f"class_{i}"

        topk_labels = [idx_to_label(i) for i in topk_idx]

        result = {
            "prediction": idx_to_label(int(topk_idx[0])),
            "confidence": float(output_data[int(topk_idx[0])]),
            "topk": [{"idx": int(i), "label": topk_labels[j], "prob": topk_probs[j]} for j, i in enumerate(topk_idx)]
        }

        print(f"🎯 Prediction: {result['prediction']} ({result['confidence']*100:.1f}%)")
        return result

    except Exception as e:
        print(f"❌ Inference error: {e}")
        import traceback
        traceback.print_exc()
        return {"prediction": "error", "confidence": 0.0, "topk": []}
