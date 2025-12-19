# api/urls.py
from django.urls import path
from .views import PredictVideoAPIView

urlpatterns = [
    path('predict/', PredictVideoAPIView.as_view(), name='predict-video')
]
