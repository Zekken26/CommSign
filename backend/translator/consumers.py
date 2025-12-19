# translator/frame_consumer.py
import os, json, base64, numpy as np, asyncio, time
from datetime import datetime
from channels.generic.websocket import AsyncWebsocketConsumer
from translator.inference import predict_sign
from translator.frame_extractor import extract_keypoints_from_jpeg_base64

class FrameConsumer(AsyncWebsocketConsumer):

    async def connect(self):
        await self.accept()
        self.accepting_frames = False
        self.session_started = False
        self.frames = []
        self.start_time = None
        
        # Match training configuration exactly
        self.keypoint_buffer = []
        self.sequence_length = 40  # MAX_FRAMES from training
        self.frame_skip_counter = 0
        self.skip_frames = 1  # SAMPLE_RATE=2 from training (process every 2nd frame)

        print("🟢 WebSocket connected — system reset")
        await self.send(text_data=json.dumps({"status": "ready"}))

    async def disconnect(self, close_code):
        print(f"🔌 WebSocket disconnected ({close_code})")
        self.accepting_frames = False
        self.session_started = False
        self.frames.clear()
        self.keypoint_buffer.clear()

    async def receive(self, text_data=None, bytes_data=None):
        # Handle text commands
        if text_data is not None:
            try:
                content = json.loads(text_data)
            except Exception:
                print("⚠️ Invalid JSON received")
                return

            if "command" in content:
                cmd = content["command"]
                if cmd == "start":
                    print("▶️ START — begin collecting frames")
                    self.accepting_frames = True
                    self.session_started = True
                    self.frames = []
                    self.keypoint_buffer = []  # Reset keypoint buffer
                    self.frame_skip_counter = 0  # Reset skip counter
                    self.start_time = datetime.now()
                    await self.send(text_data=json.dumps({"status": "collecting"}))
                    return
                elif cmd == "stop":
                    if not self.session_started:
                        print("⚠️ STOP ignored — no active session")
                        return
                    print("⏹ STOP — process frames now")
                    self.accepting_frames = False
                    await self._process_frames()
                    await self.send(text_data=json.dumps({"status": "ready"}))
                    self.session_started = False
                    self.frames = []
                    return
            return

        # Handle binary frames (JPEG bytes)
        if bytes_data is not None:
            if not self.accepting_frames:
                return

            # Frame skipping optimization
            self.frame_skip_counter += 1
            if self.frame_skip_counter % (self.skip_frames + 1) != 0:
                return
            
            start_total = time.time()
            idx = len(self.frames) + 1

            self.frames.append(bytes_data)

            # Extract keypoints immediately
            try:
                start_kp = time.time()
                b64_frame = base64.b64encode(bytes_data).decode("utf-8")
                keypoints, _ = extract_keypoints_from_jpeg_base64(b64_frame)
                kp_time = time.time() - start_kp
                
                if keypoints is not None:
                    self.keypoint_buffer.append(keypoints)
                    
                    # Keep only last 40 frames (sliding window)
                    if len(self.keypoint_buffer) > self.sequence_length:
                        self.keypoint_buffer.pop(0)
                    
                    # Predict when buffer is full
                    if len(self.keypoint_buffer) == self.sequence_length:
                        start_inf = time.time()
                        seq = np.array(self.keypoint_buffer)
                        result = await asyncio.to_thread(predict_sign, seq)
                        inf_time = time.time() - start_inf
                        total_time = time.time() - start_total
                        
                        print(f"⏱️ KP: {kp_time:.3f}s | Inference: {inf_time:.3f}s | Total: {total_time:.3f}s")
                        
                        await self.send(text_data=json.dumps({
                            "type": "prediction",
                            "prediction": result.get("prediction"),
                            "confidence": result.get("confidence"),
                            "topk": result.get("topk"),
                            "timestamp": datetime.now().isoformat(),
                            "frames_used": len(self.keypoint_buffer)
                        }))
                    else:
                        # Send buffering progress
                        await self.send(text_data=json.dumps({
                            "type": "buffering",
                            "frames_collected": len(self.keypoint_buffer),
                            "frames_needed": self.sequence_length
                        }))
                        
            except Exception as e:
                print(f"⚠️ Frame processing error: {e}")

            # Batch mode: stop at 40 raw frames
            if len(self.frames) >= 40:
                print(f"🛑 Batch complete: 40 frames received")
                self.accepting_frames = False
                await self.send(text_data=json.dumps({"status": "batch_complete"}))

            return

    async def _process_frames(self):
        if not self.frames:
            print("⚠️ No frames to process")
            return

        start_total = time.time()
        print("🔍 Extracting keypoints from stored frames...")
        seq = []
        
        start_kp = time.time()
        for idx, frame_bytes in enumerate(self.frames):
            try:
                b64_frame = base64.b64encode(frame_bytes).decode("utf-8")
                keypoints, _ = extract_keypoints_from_jpeg_base64(b64_frame)
                seq.append(keypoints)

            except Exception as e:
                print(f"⚠️ Frame {idx} keypoint extraction failed: {e}")
                seq.append(np.zeros(1629, dtype=np.float32))

        kp_time = time.time() - start_kp
        print(f"⏱️ Keypoint extraction: {kp_time:.3f}s for {len(seq)} frames")

        # send to inference (do heavy CPU in thread)
        print("🧠 Running inference on sequence length:", len(seq))
        start_inf = time.time()
        result = await asyncio.to_thread(predict_sign, seq)
        inf_time = time.time() - start_inf
        
        total_time = time.time() - start_total
        print(f"⏱️ Total processing: {total_time:.3f}s")

        await self.send(text_data=json.dumps({
            "type": "prediction",
            "prediction": result.get("prediction"),
            "confidence": result.get("confidence"),
            "topk": result.get("topk"),
            "timestamp": datetime.now().isoformat(),
        }))

        print(f"✅ Prediction sent: {result.get('prediction')} ({result.get('confidence')*100:.2f}%)")
