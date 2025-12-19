import 'package:flutter/material.dart';

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // Background with gradient
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color.fromRGBO(33, 150, 243, 1), Color.fromARGB(255, 250, 250, 250)],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
          ),
          // Main content
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Card(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                elevation: 8,
                shadowColor: Colors.black26,
                child: Column(
                  children: [
                    // Sticky back button at top of card
                    Padding(
                      padding: const EdgeInsets.only(left: 10, top: 10),
                      child: Align(
                        alignment: Alignment.topLeft,
                        child: IconButton(
                          icon: const Icon(Icons.arrow_back,
                              color: Colors.black87, size: 28),
                          onPressed: () {
                            Navigator.of(context).pop();
                          },
                        ),
                      ),
                    ),
                    // Scrollable content
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(20.0).copyWith(top: 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            // Header Section
                            const Text(
                              'About Us',
                              style: TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.bold,
                                color: Colors.black87,
                              ),
                            ),
                            const SizedBox(height: 20),
                            // Logo
                            Image.asset(
                              'lib/assets/images/about.png',
                              width: 180,
                              height: 180,
                              fit: BoxFit.contain,
                            ),
                            const SizedBox(height: 30),
                            // Sections
                            _buildSection(
                              title:
                                  'Bridging Communication Through Technology',
                              content:
                                  'Our mobile application is designed to break communication barriers between the Deaf and hearing communities by translating Filipino Sign Language (FSL) into text. We believe in fostering inclusivity, accessibility, and empowerment through innovative technology.',
                            ),
                            const SizedBox(height: 20),
                            _buildSection(
                              title: 'Our Mission',
                              content:
                                  'We aim to create a world where Deaf individuals can communicate effortlessly with everyone, anytime. By leveraging powerful AI technologies and real-time translation, our app provides a seamless way to interpret FSL gestures into understandable speech or text.',
                            ),
                            const SizedBox(height: 20),
                            _buildSection(
                              title: 'Why We Built This App?',
                              content:
                                  'In the Philippines, Filipino Sign Language is not well made or documented for the community. However, many people are unfamiliar with it, creating a gap in understanding. Our team is dedicated to bridging this gap by providing an easy-to-use app that promotes awareness and inclusion.',
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSection({required String title, required String content}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          content,
          style: const TextStyle(
            fontSize: 14,
            color: Colors.black54,
            height: 1.5,
          ),
          textAlign: TextAlign.justify,
        ),
      ],
    );
  }
}
