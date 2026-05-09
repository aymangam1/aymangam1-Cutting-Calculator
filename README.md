# Cutting Calculator

A Flutter app that optimizes 1D cutting plans for bars/profiles (e.g. aluminum, steel, wood) to reduce waste and improve material usage.

## Features

- Calculates optimized cutting distribution using a Best Fit Decreasing strategy.
- Supports kerf (blade thickness) and optional extra length per piece (bar offset).
- Unit conversion support (`mm`, `cm`, `m`).
- Import cut list from Excel (`.xlsx` / `.xls`).
- Export results to Excel and PDF.
- Share generated files directly from the app.

## Tech Stack

- Flutter (Material 3)
- Dart

## Run Locally

1. Install Flutter SDK.
2. Get packages:

	```bash
	flutter pub get
	```

3. Run the app:

	```bash
	flutter run
	```

## Project Structure

- `lib/screens/` UI screens (input and result views)
- `lib/services/` optimization + Excel/PDF services
- `lib/models/` data models

## License

This project is available for personal and educational use.

## Link

https://drive.google.com/file/d/1rQMCTg4Oy6ZLD1zCwc4qJFzEZUm_89b5/view?usp=drive_link
