# EOG Server + Flutter Integration

The live integration uses this flow:

```text
ESP32 --WiFi POST /ingest--> Python FastAPI server --GET /latest/{device_id}--> Flutter app
```

The ESP32 sends raw 1000 Hz EOG samples to `server.py`. The server filters the signal, extracts the seven features, runs the model every 10 seconds, and keeps the latest predictions in memory. Flutter polls the latest result every five seconds and displays it in the existing Fatigue Results page.

## 1. Start the Python server

From the EOG project directory:

```bash
python -m venv .venv
source .venv/bin/activate                 # Windows: .venv\\Scripts\\activate
pip install -r requirements-server.txt

export EOG_API_KEY="choose-a-secret"
export EOG_AMP_GAIN="6953"
export EOG_INVERT="1"
export EOG_MODEL="eog_model_baseline.joblib"

uvicorn server:app --host 0.0.0.0 --port 8000
```

For Flutter Web, optionally restrict browser origins:

```bash
export EOG_CORS_ORIGINS="http://localhost:5000,https://your-app.example"
```

Native Android/iOS builds do not use browser CORS.

Check the server:

```bash
curl http://SERVER_IP:8000/health -H "X-API-Key: choose-a-secret"
```

## 2. Configure the ESP32

In `esp32/eog_stream/eog_stream.ino`, set:

```cpp
const char *SERVER_URL = "http://SERVER_IP:8000/ingest";
const char *API_KEY = "choose-a-secret";
const char *DEVICE_ID = "esp32-01";
```

The ESP32 and the server must be reachable on the same network. The sketch sends one-second binary batches; the server produces one prediction approximately every ten seconds of continuous data.

## 3. Run Flutter with the live EOG server

Android emulator, when the server runs on the host computer:

```bash
flutter run \
  --dart-define=EOG_SERVER_URL=http://10.0.2.2:8000 \
  --dart-define=EOG_API_KEY=choose-a-secret \
  --dart-define=EOG_DEVICE_ID=esp32-01
```

Physical phone on the same WiFi network:

```bash
flutter run \
  --dart-define=EOG_SERVER_URL=http://SERVER_IP:8000 \
  --dart-define=EOG_API_KEY=choose-a-secret \
  --dart-define=EOG_DEVICE_ID=esp32-01
```

The app now reads:

```http
GET /latest/esp32-01?limit=1
X-API-Key: choose-a-secret
```

The prediction provider starts polling automatically. The **Run analysis** button becomes a manual refresh button for the latest server result. The existing direct `/v1/predict` prototype remains available when `EOG_SERVER_URL` is empty.

## 4. Per-user ownership (`X-User-Id`)

Resources on the EOG server are keyed by **(device, user)** instead of the
device alone, so one account never inherits another account's baseline or
recordings.

- The Flutter app sends the signed-in Firebase uid as an `X-User-Id` header on
  every baseline and recording call (`/baseline/*`, `/record/*`). The ESP32
  sketch is unchanged — it only streams raw signal.
- Baselines are stored as `baselines/{device}_{uid}.json`; recordings as
  `recordings/{device}_{uid}_{label}_{timestamp}.csv`.
- **Single active user per device (last claim wins):** recording a baseline
  claims the device. The server tracks `active_uid` per device, live
  predictions use that user's baseline, and `GET /latest/{device}` returns
  `active_uid` with every response.
- The app validates `active_uid` against the signed-in user and **discards
  foreign results**, showing a banner instead:
  *"Device in use by another account — record a baseline to take over."*
  Nothing is deleted; the other account's data stays intact in Firestore
  (`users/{uid}/...`) and on the server.
- The `/view` web page sends `X-User-Id: web`.

Migration: a pre-existing device-wide `baselines/{device}.json` keeps working
as a fallback until the first person records a baseline with the new app;
after that it is ignored. Recording files without a uid in the name are old
format and unaffected.

**Both sides must be updated together:** deploy the new `server.py`, then
rebuild the APK (the old build does not send `X-User-Id`, so baseline/record
calls will be rejected with HTTP 400).

## Important prototype security note

`EOG_API_KEY` is compiled into the Flutter client and can be extracted from a released mobile application. This is acceptable only for a controlled prototype on a trusted network. For production, put an authenticated gateway in front of `server.py` and issue short-lived user tokens instead of shipping a shared server secret.

The model is experimental and is not a medical device or a diagnostic system.
