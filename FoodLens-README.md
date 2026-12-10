# 🌿 FoodLens

**Scan. Understand. Choose.**

FoodLens is a native iOS application built with **SwiftUI** and **SwiftData** that helps users quickly inspect, understand, and compare the nutritional profile of food and beverage products by scanning their barcodes.

---

## ✨ Features

* **Instant Barcode Scanning:** Real-time camera barcode scanner powered by `AVFoundation` supporting **EAN-13**, **EAN-8**, **UPC-E**, and **Code 128** formats, with haptic feedback and manual barcode entry fallback (including Simulator support).
* **Open Food Facts Integration:** Fetches product names, brands, packaging sizes, product photos, nutrition facts, ingredient lists, allergens, origin/manufacturing details, and certifications directly from the [Open Food Facts API v2](https://world.openfoodfacts.org/).
* **Flexible Nutrition Scaling:** Toggle seamlessly between **Per 100 g / 100 ml**, **Per Portion** (customizable by the user), and **Per Package** to see exact calories, macronutrients (protein, carbs, fat), sugars, and salt.
* **Side-by-Side Product Comparison:** Pick any two scanned products to compare their nutritional values head-to-head per 100 g/ml, automatically highlighting better nutritional values (lower energy, fat, sugars, and salt; higher protein).
* **Manual Product Entry:** If a barcode isn't found in Open Food Facts, users can log the nutrition label manually so the product is saved locally on their device.
* **Offline History & Favorites:** Automatically caches up to 80 recently scanned products locally using **SwiftData** for offline access, with dedicated **Favorites** management and history pruning.

---

## 🛠 Tech Stack & Architecture

* **Language & UI:** Swift, SwiftUI
* **Persistence:** SwiftData (`Product` model with lightweight storage)
* **Camera & Scanning:** `AVFoundation` (`AVCaptureSession` + `AVCaptureMetadataOutput`)
* **Networking:** `URLSession` with `async/await` and custom `Codable` DTOs
* **Dependencies:** Zero third-party dependencies — built 100% with native Apple frameworks.

### Project Structure

```text
FoodLens/
├── FoodLensApp.swift              # App entry point & SwiftData ModelContainer setup
├── ContentView.swift              # Splash screen transition & main TabView navigation
├── Models/
│   └── Product.swift              # SwiftData @Model & Open Food Facts mapping
├── Services/
│   ├── OpenFoodFactsService.swift # REST API client, JSON parsing & local cache sync
│   └── L10n.swift                 # String formatting helper
├── Theme/
│   └── Theme.swift                # Brand color palette, typography & unit formatters
├── Views/
│   ├── SplashView.swift           # Branded launch screen
│   ├── HomeView.swift             # Scan trigger & recently scanned history
│   ├── ScanView.swift             # AVFoundation camera barcode scanner & manual input
│   ├── ProductDetailView.swift    # Nutrition breakdown, basis switcher & custom portions
│   ├── ProductInfoSections.swift  # Ingredients, allergens, origin & certifications
│   ├── CompareView.swift          # Side-by-side nutritional comparison tool
│   ├── FavoritesView.swift        # Saved favorite products list
│   ├── AddProductView.swift       # Manual product creation form
│   └── ProductRow.swift           # Reusable product list row & empty state views
└── Preview/
    └── PreviewData.swift          # In-memory SwiftData sample data for Xcode Previews
```

---

## 🚀 Getting Started

### Prerequisites
* **macOS** with **Xcode** installed
* **iOS Device** (recommended for live camera barcode scanning; manual barcode entry works on the iOS Simulator)

### Installation

1. **Clone the repository:**
   ```bash
   git clone https://github.com/Marbel7AppleFoundation/FoodLens.git
   cd FoodLens
   ```
2. **Open the project in Xcode:**
   ```bash
   open FoodLens.xcodeproj
   ```
3. **Select a target device or simulator** and press **Run** (`Cmd + R`).

> **Note:** Make sure `NSCameraUsageDescription` is configured in your target's **Info** settings so iOS can prompt for camera access when scanning barcodes on a physical iPhone.

---

## 🙏 Acknowledgments

* Product and nutritional data provided by the open-source [Open Food Facts](https://world.openfoodfacts.org/) database.
* Developed as part of the **Apple Foundation Program** (`Marbel7AppleFoundation`).
