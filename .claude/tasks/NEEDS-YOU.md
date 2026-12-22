# Needs you

Open steps only you can do. Agents add a brief here when one comes up and remove it once it's done and checked. The format is in [WORKFLOW.md](../specs/WORKFLOW.md#the-brief).

---

## 1. Release setup, once: signing key, GitHub environment, deploy identity

**Being built:** the release workflow (Tasks 15 and 16). **Why you:** signing keys, repo settings and the real Google Cloud project are yours.
**Waiting on it:** the `v0.2.0` release. **Carrying on with:** everything else.

**A. Release key** (local terminal). Pick a password of **letters and digits only**.

```bash
mkdir -p ~/keys
```

```bash
keytool -genkeypair -keystore ~/keys/fridge-upload.jks -storetype PKCS12 -keyalg RSA -keysize 4096 -validity 10000 -alias upload -dname "CN=Fridge Food Managing"
```

```bash
keytool -list -v -keystore ~/keys/fridge-upload.jks -alias upload | grep -E 'SHA1:|SHA256:'
```

You should see the SHA1 and SHA256 fingerprints. **Now save `~/keys/fridge-upload.jks` and its password in your password manager.** If both are lost, installed apps can never be updated.

**B. GitHub environment** (local terminal). Each prints JSON or a ✓.

```bash
echo '{"reviewers":[{"type":"User","id":111515316}],"prevent_self_review":false,"deployment_branch_policy":{"protected_branches":false,"custom_branch_policies":true}}' | gh api -X PUT repos/DanMau1410/fridge_food_managing/environments/production --input -
```

```bash
gh api -X POST repos/DanMau1410/fridge_food_managing/environments/production/deployment-branch-policies -f name='v*' -f type=tag
```

Release tags can't be moved or deleted afterwards:

```bash
echo '{"name":"release tags","target":"tag","enforcement":"active","conditions":{"ref_name":{"include":["refs/tags/v*"],"exclude":[]}},"rules":[{"type":"deletion"},{"type":"update"}]}' | gh api -X POST repos/DanMau1410/fridge_food_managing/rulesets --input -
```

```bash
base64 -w0 ~/keys/fridge-upload.jks | gh secret set ANDROID_KEYSTORE_BASE64 --env production --repo DanMau1410/fridge_food_managing
```

It asks for the password; type it at the prompt:

```bash
gh secret set ANDROID_KEYSTORE_PASSWORD --env production --repo DanMau1410/fridge_food_managing
```

```bash
gh variable set GCP_WIF_PROVIDER --env production --repo DanMau1410/fridge_food_managing --body projects/868015333907/locations/global/workloadIdentityPools/github/providers/github
```

```bash
gh variable set GCP_DEPLOY_SERVICE_ACCOUNT --env production --repo DanMau1410/fridge_food_managing --body firebase-deploy@fridge-food-managing.iam.gserviceaccount.com
```

**C. Google Cloud** (after B, never before), in [Cloud Shell](https://shell.cloud.google.com) (not your terminal). No billing needed.

```bash
gcloud config set project fridge-food-managing
```

```bash
gcloud services enable iam.googleapis.com cloudresourcemanager.googleapis.com iamcredentials.googleapis.com sts.googleapis.com serviceusage.googleapis.com
```

```bash
gcloud iam service-accounts create firebase-deploy --display-name="Firebase rules deploy"
```

Wait a minute before the next one. If it says the account doesn't exist, run it again.

```bash
for role in roles/firebaserules.admin roles/datastore.indexAdmin roles/serviceusage.serviceUsageConsumer; do gcloud projects add-iam-policy-binding fridge-food-managing --member=serviceAccount:firebase-deploy@fridge-food-managing.iam.gserviceaccount.com --role=$role --condition=None; done
```

```bash
gcloud iam workload-identity-pools create github --location=global --display-name="GitHub Actions"
```

```bash
gcloud iam workload-identity-pools providers create-oidc github --location=global --workload-identity-pool=github --issuer-uri=https://token.actions.githubusercontent.com --attribute-mapping="google.subject=assertion.sub,attribute.repository_id=assertion.repository_id,attribute.environment=assertion.environment" --attribute-condition="assertion.repository_id == '1407379470' && assertion.environment == 'production' && assertion.ref.startsWith('refs/tags/v')"
```

```bash
gcloud iam service-accounts add-iam-policy-binding firebase-deploy@fridge-food-managing.iam.gserviceaccount.com --role=roles/iam.workloadIdentityUser --member=principalSet://iam.googleapis.com/projects/868015333907/locations/global/workloadIdentityPools/github/attribute.repository_id/1407379470
```

**D. Firebase console** (project `fridge-food-managing`)

1. Authentication → Sign-in method: **Email/Password** and **Google** enabled, with a support email.
2. Authentication → Settings → User actions: **Email enumeration protection** on.
3. Project settings → the Android app → Add fingerprint: the release SHA1 and SHA256 from step A.

**E. Before the APK is public** (check; change only what's open)

- [Google Cloud → Credentials](https://console.cloud.google.com/apis/credentials?project=fridge-food-managing): the Android API key is restricted to package `com.danmau1410.fridge_food_managing` with both SHA-1s (release, and debug `09:44:DB:6C:B3:FD:5E:0E:F3:62:6E:97:8A:A3:A5:9D:CB:E5:E3:67`). The web key's referrers are these four only: `localhost`, `localhost/*`, `fridge-food-managing.firebaseapp.com`, `fridge-food-managing.firebaseapp.com/*`. If you change them, try a web sign-in afterwards.
- Authentication → Settings: authorized domains hold nothing you don't know; note the password policy.
- Nothing to do for App Check (off: anyone can script sign-ups until it's on) or budget alerts (no billing plan).

**Then reply:** `done`. I'll check the environment, the names and the fingerprints with read-only calls.

---

## Coming up (nothing to do yet)

- **Release `v0.2.0`:** merge the release PR into `main`, tag it, approve the run (twice), check the draft and publish (Checkpoint 4).
