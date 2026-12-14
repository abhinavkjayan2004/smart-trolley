# Smart Shopping Trolley & Companion Flutter App

An automated smart shopping trolley system combining **ESP32 / ESP32-CAM** hardware control, **MQTT** messaging, **Firebase** authentication and Firestore billing, and a **Flutter** mobile application that streams video from the trolley camera and decodes **EAN-13 barcodes** from captured snapshots on the client side.

---

## System Architecture & Workflow
1. **Video Streaming:** The ESP32-CAM / ESP32-S3-CAM streams live video over the local network/hotspot to the mobile app.
2. **Client-Side Barcode Decoding:** Rather than overloading the microcontroller with heavy vision processing, the Flutter app captures a snapshot when a barcode appears and decodes the **EAN-13 barcode** on the app side.
3. **Billing & Cloud Sync:** Product lookup, cart billing, and user authentication are handled through **Firebase** (Authentication & Cloud Firestore).
4. **Trolley Actuation & Messaging:** **MQTT** coordinates commands and status updates with the **ESP32** controller driving the motors (via **L298N**) and door mechanism (**S3003G servo**).

---

## Hardware & Software Stack
* **Microcontrollers & Camera:** ESP32, ESP32-CAM / ESP32-S3-CAM
* **Actuators & Drivers:** L298N motor driver, S3003G servo motor
* **Mobile App:** Flutter (Dart)
* **Messaging & Backend:** MQTT, Firebase Authentication, Cloud Firestore

---

## Repository Contents
* `firmware/esp32_trolley_controller/` — ESP32 firmware for motor/servo actuation and MQTT communication.
* `firmware/esp32_cam_streamer/` — Camera streaming firmware for ESP32-CAM / ESP32-S3-CAM.
* `mobile_app/` — Flutter application (`SHOP CART`) handling video viewing, barcode snapshot decoding, and billing flow.
* `docs/` — Architecture diagrams, wiring notes, and prototype photos/screenshots.

---

## Key Design Choice
* **Offloading Barcode Decoding to the App:** Streaming video from the camera module to the Flutter app and decoding EAN-13 barcodes from snapshots in the app keeps the microcontroller responsive and avoids memory/frame-rate bottlenecks on embedded hardware.

---

## Author
**Abhinav K Jayan** — B.Tech Electronics & Communication Engineering, Government Engineering College Kozhikode  
[GitHub](https://github.com/abhinavkjayan2004)
