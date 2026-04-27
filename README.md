CommSign: Filipino Sign Language Translation System
An AI-powered platform that translates Filipino Sign Language gestures into text, enabling real-time and video-based communication between deaf or mute individuals and hearing users.

Project Overview
Lead Developer
Kian Carl A. Gutierrez
Architecture
AI-Powered Mobile System
Type
Mobile Application (Android)
Original AI/ML Foundation
Developed in collaboration with:

Jayson S. Pardilla

Mark Daniel C. Aberte

Christelle L. Agarao

Tech Stack
Flutter
Django
TensorFlow Lite
MediaPipe
OpenCV
Python
Dart
Firebase / Firestore
REST API
WebSocket (Django Channels)
Cloudinary
Key Features
Live Video Gesture Translation
Video Upload Translation Support
BiLSTM-Powered Gesture Recognition
Real-Time & Batch Processing Modes
Gesture-to-Text Output with Confidence Scores
FSL Learning & Dictionary Modules
Interactive Quiz
WebSocket-Based Real-Time Communication
Cloud Media & Data Management
ISO 25010 Quality-Compliant System
Accessible Design for Deaf & Mute Users
System Objectives
CommSign was designed to bridge communication gaps through an intelligent gesture-to-text ecosystem, built around three core objectives:

Accurate Gesture Recognition
Ensure reliable translation of Filipino Sign Language gestures into text using computer vision and a BiLSTM-based deep learning model.

Real-Time and Video Processing
Enable both live gesture translation and recorded video analysis to support flexible and accessible communication.

Accessibility and Usability
Provide a user-friendly mobile platform that promotes inclusivity, ease of use, and effective interaction between deaf or mute individuals and hearing users.

Landing Page
Landing 1
Landing 2
Landing 3
Mobile-First Experience: The interface is designed for phones first, ensuring smooth navigation for learners and interpreters across devices.
Fast App Entry: A focused loading flow and guided onboarding help users understand the translation workflow before using live features.
Clear Feature Discovery: The landing screen highlights real-time translation, video upload translation, and FSL learning tools in a clean visual hierarchy.
Inclusive Design Direction: Content and layout are crafted to support deaf and mute users with readable UI, clear actions, and reduced interaction friction.
Learning Hub: Learn, Quiz & Settings
Learning 1
Learning 2
Learning 3
Structured Learning Modules: The Learn page organizes Filipino Sign Language content into guided topics for step-by-step skill development.
Visual-First Lessons: Learners can review gesture examples with clear visual references to improve recognition and retention.
Interactive Quiz Mode: The quiz page reinforces comprehension through scenario-based checks and immediate answer feedback.
Progress Reinforcement: Repeated quiz interaction helps users track confidence and strengthen long-term recall of FSL gestures.
User-Controlled Settings: The settings page allows personalization of learning behavior and accessibility preferences.
Accessible Learning Experience: Combined Learn, Quiz, and Settings workflows create a more inclusive and adaptive training journey.
Translation Modes: Live & Upload
Translation Mode 1
Translation Mode 2
Translation Mode 3
Translation Mode 4
Live Camera Translation: Users can translate Filipino Sign Language gestures in real time through the mobile camera feed.
Upload-Based Processing: Recorded videos can be uploaded and analyzed frame-by-frame for flexible offline translation workflows.
Sign-to-Text Output: Detected gestures are converted into readable text to improve communication between deaf or mute users and hearing users.
Dual Translation Modes: The system supports both immediate live interpretation and video upload analysis based on user context.
Confidence Feedback: Prediction confidence indicators help users evaluate translation reliability during inference.
Mobile-First UX: Translation workflows are optimized for phone screens with clear controls and streamlined interaction flow.
Reliable Processing Pipeline: Input validation and structured processing reduce errors and keep translation results consistent.
Core Features Breakdown
Live Translation Engine
Real-time camera inference captures Filipino Sign Language gestures and converts them into readable text output with minimal delay.

End-to-End Inference Pipeline
Each translation request flows through a structured processing sequence:

Capture
Preprocess
Landmarks
Classify
Text Output
Feedback
Video Upload Translation
Users can submit pre-recorded clips for batch gesture analysis, enabling translation even when live camera interaction is not available.

BiLSTM Gesture Recognition
A BiLSTM-based model interprets temporal sign motion patterns to improve recognition accuracy for Filipino Sign Language sequences.

Accessibility-Centered UX
The interface prioritizes readable feedback, clear controls, and mobile-first flows to support inclusive communication for deaf and mute users.

Current Limitations & Future Development
Current Limitations
The developed Filipino Sign Language (FSL) Translation System has the following limitations:

Limited gesture vocabulary (supports only predefined simple gestures)
Restricted real-time translation (only a small number of gestures supported live)
Sensitivity to environmental conditions (lighting, motion blur, occlusion)
No support for continuous sentence-level or conversational translation
Dependent on video quality and camera performance
Planned Features
To enhance the system's functionality and scalability, the following features are proposed:

Expansion of gesture dataset for broader vocabulary coverage
Full real-time translation for multiple and complex gestures
Integration of speech-to-text and text-to-speech for two-way communication
Cross-platform deployment (iOS, web, and desktop support)
Cloud-based model retraining and continuous learning system
Project Impact
The developed Filipino Sign Language (FSL) Translation System enhances communication accessibility by digitizing gesture-based interaction into an intelligent, AI-driven platform. It replaces traditional reliance on human interpreters with an automated gesture-to-text translation system powered by computer vision and deep learning. The integration of real-time and video-based processing improves communication efficiency, while the mobile-responsive interface ensures usability across diverse environments.

Through the implementation of a BiLSTM-based recognition model and structured data processing pipelines, the system achieves high accuracy and reliable performance. Additionally, adherence to ISO/IEC 25010 standards ensures system quality in terms of usability, security, and functionality. Overall, the platform promotes inclusivity, supports independent communication for deaf and mute individuals, and contributes to the advancement of assistive technology solutions.
