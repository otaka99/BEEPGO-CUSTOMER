# BEEPGO Customer

**BEEPGO Customer** is the Android passenger mobile application for the BeepGo smart transportation platform. It enables riders to discover bus and shuttle routes, book one-way and round-trip tickets, manage recurring ride subscriptions, request private car transport, and track vehicles in real time.

## Features

- **Trip Discovery & Booking**: Search routes and stops on an interactive map, schedule one-way or round-trip rides, select seats, and generate QR/barcode digital boarding tickets.
- **Subscription Passes**: Browse and purchase recurring route subscriptions, book pass rides, and monitor remaining trip allowances.
- **Live Vehicle Tracking**: Track assigned buses in real time on Google Maps with live WebSocket location updates and arrival estimates.
- **Private Car & Contract Requests**: Submit on-demand private trip bookings and long-term car contract requests.
- **Wallet, Payments & Refunds**: Manage in-app wallet balance, pay via integrated payment gateways, view transaction history, and submit or track refund requests.
- **Customer Support & Ratings**: Open and follow up on support tickets and rate completed trips.
- **Authentication & Security**: Sign in with email/password, phone OTP verification, Google, or X, and manage active logged-in devices.
- **Notifications & Localization**: Receive push and local alerts for booking updates, schedule changes, support replies, and refunds, with multi-language support (English, Arabic with full RTL layout, French, German, and Spanish).

## Technology Stack

- **Framework**: Flutter (Dart SDK `^3.9.2`)
- **State Management & DI**: `provider` (`ChangeNotifier`), `get_it`
- **Maps & Geolocation**: `google_maps_flutter`, `geolocator`, `geocoding`, Google Places API
- **Networking & Real-Time**: REST (`http`), `socket_io_client`, `laravel_echo`
- **Firebase & Messaging**: `firebase_core`, `firebase_auth`, `firebase_messaging`, `flutter_local_notifications`
- **Payments**: PayTabs, Stripe, Razorpay, Flutterwave, Braintree, Paystack
- **UI & Localization**: Material Design, `flutter_screenutil`, `flutter_localizations` (`l10n` ARB files), `qr_flutter`, `barcode_widget`

## Project Structure

```text
lib/
├── connection/     # REST API clients, round-trip endpoints, and response models
├── gui/
│   ├── languages/  # Localization delegates and ARB translation resources
│   ├── screens/    # Passenger flows (booking, subscriptions, tracking, wallet, support)
│   └── widgets/    # Reusable UI components
├── model/          # Domain models (trips, routes, reservations, passes, tickets)
├── services/       # Service locator, fare calculation, and route matching services
├── utils/          # App configuration, theming, authentication helpers, and utilities
├── view_models/    # Application state management
└── main.dart       # Application entry point and notification initialization
```

## Setup Instructions

### Prerequisites

- Flutter SDK compatible with Dart `^3.9.2`
- Android Studio and Android SDK
- Configured Firebase Android project (`android/app/google-services.json` and `lib/firebase_options.dart`)
- Google Maps API key with Maps SDK for Android and Places API enabled

### Configuration

Review and configure environment values in `lib/utils/config.dart`:

- Backend API and WebSocket URLs (`webUrl`, `socketUrl`, `socketPort`)
- Google Maps API key (`googleApikey`) and Android manifest key (`android/app/src/main/AndroidManifest.xml`)
- Payment gateway credentials for the enabled providers

### Install & Run

1. Install dependencies and generate localization files:
   ```bash
   flutter pub get
   ```

2. Run the application on a connected device or emulator:
   ```bash
   flutter run
   ```

3. Run the test suite:
   ```bash
   flutter test
   ```

4. Build a release Android package:
   ```bash
   flutter build apk --release
   ```
