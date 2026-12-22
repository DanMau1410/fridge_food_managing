# Needs you

Open steps only you can do. Agents add a brief here when one comes up and remove it once it's done and checked. The format is in [WORKFLOW.md](../specs/WORKFLOW.md#the-brief).

---

## 1. Try Google sign-in on your phone

**Being built:** Stage 2, `identity`. On Android, "Continue with Google" now opens the system account picker instead of a browser. The code and its tests are done.
**Why you:** it changes the real Firebase project, and the last tap signs in with your own Google account.
**Waiting on it:** the `v0.2.0` release into `main`. **Carrying on with:** everything else, so this isn't urgent.

**Steps**

1. Register this computer's debug key with Firebase (SHA-1, then SHA-256). These are public fingerprints, not secrets.

   ```bash
   cd ~/Projects/fridge_food_managing/firebase && npx firebase apps:android:sha:create 1:868015333907:android:240a5dcaa3c70bc49395e6 0944db6cb3fd5e0ef3626e978aa3a59dcbe5e367 --project prod
   ```

   ```bash
   cd ~/Projects/fridge_food_managing/firebase && npx firebase apps:android:sha:create 1:868015333907:android:240a5dcaa3c70bc49395e6 c69f83fbb00ce3a3b8d39073fc05319042218ead18c5faae6e7e2bf1fd3f1d33 --project prod
   ```

   You should see a green check after each.

2. Connect the phone over USB with USB debugging on, and reply `phone connected`. I'll start the emulators, install the app and open it.

3. When I say it's ready, tap **Continue with Google** and pick an account. You should land on **Choose a username** with your Google name filled in. The account goes only to the emulator on this computer.

**Then reply:** what you saw. If the picker closes and nothing happens, say so; I'll read the reason from the log.

---

## Coming up (nothing to do yet)

- **Release setup, once:** create the signing key, the GitHub `production` environment and the Google Cloud deploy identity. The brief comes with exact commands when the release workflow is merged (Tasks 15 and 16).
- **Release `v0.2.0`:** merge the release PR into `main`, tag it, approve the run, check the draft and publish (Checkpoint 4).
