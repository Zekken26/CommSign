# api/views.py
import os
from rest_framework.views import APIView
from rest_framework.parsers import MultiPartParser, FormParser
from rest_framework.response import Response
from rest_framework import status
from django.conf import settings
from pathlib import Path
from .utils import process_video_to_sequence, TFLiteSignModel

# set paths
BASE_DIR = Path(settings.BASE_DIR)
TFLITE_MODEL_PATH = BASE_DIR / "translator" / "tflite_model" / "10model40.tflite"
LABELS_PATH = BASE_DIR / "translator" / "tflite_model" / "labels2.txt"
MEDIA_ROOT = Path(settings.MEDIA_ROOT)

# lazy-load model once
SIGN_MODEL = TFLiteSignModel(TFLITE_MODEL_PATH, labels_path=LABELS_PATH)

class PredictVideoAPIView(APIView):
    parser_classes = (MultiPartParser, FormParser)

    def post(self, request, format=None):
        """
        Expects form-data with 'video' file.
        Returns JSON:
        {
          "predictions": [{"label":"hello","prob":0.87}, ...],
          "top": {"label":"hello","prob":0.87}
        }
        """
        uploaded = request.FILES.get('video', None)
        if uploaded is None:
            return Response({"error": "No 'video' file provided."}, status=status.HTTP_400_BAD_REQUEST)

        # save uploaded file
        save_dir = MEDIA_ROOT / "uploads"
        save_dir.mkdir(parents=True, exist_ok=True)
        save_path = save_dir / uploaded.name
        with open(save_path, 'wb') as f:
            for chunk in uploaded.chunks():
                f.write(chunk)

        try:
            seq = process_video_to_sequence(str(save_path))
            preds = SIGN_MODEL.predict(seq)
            preds_json = [{"label": l, "prob": p} for l, p in preds]
            top = preds_json[0] if preds_json else None
            return Response({"predictions": preds_json, "top": top})
        except Exception as e:
            return Response({"error": str(e)}, status=status.HTTP_500_INTERNAL_SERVER_ERROR)
