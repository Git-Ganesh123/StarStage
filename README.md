# StarStage

An iPhone app that names the stars and planets you point at, and shows you which way to turn to find others. The sky works offline. When it's cloudy, it looks for clear sky nearby. Favourites sync through the person's own iCloud. There are no accounts and no tracking.

- `App/` – the iPhone app: camera, compass and location
- `StarStageKit/SkyCore` – star data and sky calculations, tested against NASA JPL Horizons
- `StarStageKit/SkyUI` – the screens
- `UITests/` – a walk through every screen in the simulator
- `Tools/build_sky.py` – rebuilds the star data

Run the sky tests with `swift test --package-path StarStageKit`. Draw the screens to pictures on a Mac with `swift run --package-path StarStageKit RenderPreviews <folder>`.

Cloud forecasts come from [Open-Meteo](https://open-meteo.com/) (CC BY 4.0, free for non-commercial use up to 10,000 calls a day).

Star positions, names and constellation lines come from [d3-celestial](https://github.com/ofrohn/d3-celestial) by Olaf Frohn, under the [BSD licence](Tools/d3-celestial/LICENSE).
