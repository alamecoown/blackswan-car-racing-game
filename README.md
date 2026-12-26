# Blackswan Car Racing (Android APK & Google Play AAB)

> **The game sponsored and developed by Blackswan Team**
> Website: **www.blackswanofficial.xyz**

A high-octane Gen Z neon-cyberpunk street racing game built for Android (API 24–35, Google Play compliant) with 100 unique world tracks, 55 road-pickup weapons, police chases, helicopter bomb raids, 10-player online multiplayer, and a Web3 crypto virtual coin store.

## Key Features
- **100 Unique Levels & World Locations**: Every level features a distinct city/biome, neon palette, weather, hurdle density, and 3–4 minute race duration.
- **55 Road-Pickup Weapons (20s Duration)**: Includes Rocket Launcher (with live forward aiming reticle/crosshair), Phantom Invisibility, Sky Wings, Hyper Jump (jumps directly to 2nd place if trailing), Auto-Align Pilot, Speed Drain Slow-Mo, Cyber Net Trap, plus 48 additional tactical weapons.
- **Car Garage & Modification Gating**: 10 car models, 10 neon colors, 5 upgradeable parts (Speed, Engine, Transmission, Body/Armor, Color/Paint), and 4 visual stat bars (Torque, Top Speed, Average Speed, Booster) with realistic physics caps so all 4 stats can never hit 100% simultaneously. Road weapons only attach if your car's Modification Tier meets the level requirement.
- **Police Chases (Levels 11–100) & Police Helicopters (Levels 81–100)**: 10 distinct police vehicle classes changing every 10 levels, plus overhead bomb-dropping police helicopters in the final 20 levels.
- **Start/Finish Race Models & Winner Photo**: Illustrated female race models at the starting grid and finish line, plus an official post-race Winner Photo celebration frame.
- **On-Screen Touch Controls & Web Audio**: Dedicated Steering, 3X Power Booster (10s max tank), and Action buttons + full procedural racing soundscape with Sound ON/OFF toggle.
- **Profile, Economy, Ranks, Stars & 10-Player Multiplayer**: Gmail sign-up with $20,000 starter balance, doubling level win rewards starting at $500, Rank + Star every 10 levels (10-Star Congratulations Email Reward at Level 100), Friends & Referral links (+$2,000 per join), and 10-player WebSocket multiplayer with instant AI backfill.
- **Web3 Crypto Virtual Coin Store (Unlocks after Level 10)**: Supports Trust Wallet, MetaMask, and Phantom across BNB Chain, Solana, Tron, and Ethereum at **$2 = 4,000 Virtual Dollars** with on-chain transaction verification.

## Building Locally
```bash
export JAVA_HOME=/path/to/jdk-21
export ANDROID_HOME=/path/to/android-sdk
./gradlew assembleDebug
./gradlew assembleRelease bundleRelease
```

## Google Play Console Signing Setup
To sign your release AAB for Google Play Console upload:
1. Generate your upload keystore (keep it private, never commit it to GitHub):
   ```bash
   mkdir -p keystore
   keytool -genkey -v -keystore keystore/blackswan-upload.jks -alias blackswan -keyalg RSA -keysize 2048 -validity 10000
   ```
2. Create `keystore.properties` in the project root:
   ```properties
   storeFile=keystore/blackswan-upload.jks
   storePassword=YOUR_STORE_PASSWORD
   keyAlias=blackswan
   keyPassword=YOUR_KEY_PASSWORD
   ```
3. Run `./gradlew bundleRelease` and upload `app/build/outputs/bundle/release/app-release.aab` to Google Play Console.

## Optional 10-Player Multiplayer Server
```bash
cd server
npm install
npm start
```
Host `server/` on Render, Railway, Fly.io, or any VPS with WSS, then enter the `wss://...` URL in the in-game Multiplayer screen.
