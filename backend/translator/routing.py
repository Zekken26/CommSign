# routing.py (in your Django app folder or project/ as appropriate)
from django.urls import re_path
from .consumers import FrameConsumer

websocket_urlpatterns = [
    re_path(r'ws/frames/$', FrameConsumer.as_asgi()),
]
